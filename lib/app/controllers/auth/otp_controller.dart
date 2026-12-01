import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../repositories/auth/auth_repository.dart';
import '../../helpers/api_error_helper.dart';
import '../../helpers/flutter_toast.dart';
import '../../helpers/shared_preferences.dart';
import '../../helpers/secure_store.dart';
import '../../models/auth/login_model.dart';
import '../../models/auth/otp_model.dart';
import '../../routes/app_routes.dart';
import '../../services/fcm_registration.dart';
import '../../services/socket_service.dart';

class OtpController extends GetxController {
  final AuthRepository repository = AuthRepository();

  RxString otp = "".obs;
  final RxBool isLoading = false.obs;

  /// Mirrors the 6 boxes so a resend can clear them.
  final TextEditingController otpCtrl = TextEditingController();

  late String customerId;
  String? phone; // ✅ phone instead of email
  int otpLength = 6;

  /// true while the verify request is running
  final isVerifying = false.obs;

  /// true while a new code is being requested
  final isResending = false.obs;

  /// "Resend OTP" unlocks when this reaches 0 (server cooldown, 60 s default).
  final resendSeconds = 0.obs;

  /// OTP validity countdown (5 min default). At 0 the code is dead.
  final expirySeconds = 0.obs;

  Timer? _resendTimer;
  Timer? _expiryTimer;

  bool get canResend => resendSeconds.value == 0 && !isResending.value;

  bool get isExpired => expirySeconds.value == 0;

  String get resendCountdown => _formatSeconds(resendSeconds.value);

  String get expiryCountdown => _formatSeconds(expirySeconds.value);

  @override
  void onInit() {
    super.onInit();

    final args = Get.arguments is Map ? Get.arguments as Map : const {};

    customerId = (args["customerId"] ?? "").toString();
    phone = args["phone"]?.toString();
    otpLength = _asInt(args["otpLength"], 6);

    if (customerId.isEmpty) {
      errorToast("invalid_customer_id".tr);
      Get.back();
      return;
    }

    // The countdowns come from the server response, so the SMS validity and the
    // resend cooldown can be changed in .env without touching the app.
    _startTimers(
      resendAfter: _asInt(args["resendAfterSeconds"], 60),
      expiresIn: _asInt(args["expiresInSeconds"], 300),
    );

    print("CustomerId: $customerId");
    print("Phone: $phone");
  }

  void setOtp(String value) {
    otp.value = value;
  }

  // ================= TIMERS =================

  void _startTimers({required int resendAfter, required int expiresIn}) {
    _resendTimer?.cancel();
    _expiryTimer?.cancel();

    resendSeconds.value = resendAfter < 0 ? 0 : resendAfter;
    expirySeconds.value = expiresIn < 0 ? 0 : expiresIn;

    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (resendSeconds.value <= 1) {
        resendSeconds.value = 0;
        timer.cancel();
      } else {
        resendSeconds.value--;
      }
    });

    _expiryTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (expirySeconds.value <= 1) {
        expirySeconds.value = 0;
        timer.cancel();
      } else {
        expirySeconds.value--;
      }
    });
  }

  String _formatSeconds(int totalSeconds) {
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  static int _asInt(dynamic value, int fallback) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  Future<void> verifyOtp() async {
    if (isVerifying.value) return;

    if (isExpired) {
      errorToast("otp_expired_request_new".tr);
      return;
    }

    if (otp.value.length != otpLength) {
      errorToast("enter_valid_otp".tr);
      return;
    }

    if (customerId.isEmpty) {
      errorToast("invalid_customer_id".tr);
      return;
    }

    // isVerifying.value = true;
    // loadingPopUp(true);
    isVerifying.value = true;
    isLoading.value = true;
    try {
      final resp = await repository.postVerifyOtpPhone({
        "id": customerId,
        "otp": otp.value,
      });

      final data = Otpmodel.fromJson(resp.data);

      if (!data.success || !data.verified) {
        loadingPopUp(false);
        errorToast(data.message);
        return;
      }

      final customer = data.customer;
      final token = data.token;

      /// SAVE TOKEN
      await FlutterSecureStore().storeSingleValue(
        SharedPrefsHelper.accessToken,
        token ?? "",
      );

      /// SAVE CUSTOMER DATA

      await SharedPrefsHelper.setString("customerUuid", customer?.id ?? "");

      // The socket may already be connected from an earlier session, in which
      // case it joined no room (the uuid did not exist yet). Re-join now so
      // booking updates (accepted / arrived / started / completed) arrive
      // immediately instead of waiting for a refresh.
      try {
        if (Get.isRegistered<SocketService>()) {
          await Get.find<SocketService>().joinCustomerRoom();
        }
      } catch (_) {
        // A socket problem must never block the login.
      }

      // The FCM token was resolved at app start, i.e. BEFORE this login — the
      // PUT that stores it failed with 401 back then. Register it now, once an
      // auth token exists, otherwise this account has no token at all and the
      // backend can never deliver a booking notification to it.
      unawaited(registerDeviceFcmToken());

      await SharedPrefsHelper.setString(
        "customerName",
        "${customer?.firstName ?? ""} "
                "${customer?.lastName ?? ""}"
            .trim(),
      );

      await SharedPrefsHelper.setString("customerEmail", customer?.email ?? "");

      await SharedPrefsHelper.setString(
        "customerPhone",
        customer?.mobile ?? "",
      );

      // FCM (token registration + `all_users` topic subscription) is NOT done
      // here on purpose. `setupFCM()` in main.dart already resolves the token in
      // the background, retries while APNs is not ready, re-sends it on refresh
      // and (re-)subscribes to the broadcast topic — all non-blocking.
      //
      // Doing it again in this method meant awaiting a native Firebase round
      // trip inside the login path: when `subscribeToTopic()` never completed
      // (no APNs registration yet, no route to FCM) the Future never finished,
      // so `loadingPopUp(false)` and `Get.offAllNamed(dashboard)` were never
      // reached and the OTP screen span forever — even though the login itself
      // had already succeeded. Login must never depend on push notifications.
      successToast("otp_verified".tr);

      loadingPopUp(false);

      Get.offAllNamed(Routes.dashboard);
    } catch (e) {
      loadingPopUp(false);

      print("Verify OTP Error: $e");

      // A dead code must not keep the customer typing: turn the countdown off so
      // the screen switches to "expired, please resend".
      final code = apiErrorCode(e);
      if (code == 'OTP_EXPIRED' ||
          code == 'OTP_ATTEMPTS_EXCEEDED' ||
          code == 'OTP_NOT_FOUND') {
        _expiryTimer?.cancel();
        expirySeconds.value = 0;
      }

      errorToast(apiErrorMessage(e, "otp_verification_failed".tr));
    } finally {
      // isVerifying.value = false;
      isVerifying.value = false;
      isLoading.value = false;
    }
  }

  // ================= RESEND OTP =================

  /// Asks the backend for a fresh code.
  ///
  /// Uses the same `authentical/send-otp` endpoint: the server keeps the same
  /// customer row (it only creates one when the number is new) and answers 429
  /// with `retry_after_seconds` when the 60 s cooldown has not passed yet.
  Future<void> resend() async {
    if (!canResend) return;

    final number = (phone ?? '').trim();

    if (number.isEmpty) {
      errorToast("enter_phone_number".tr);
      return;
    }

    isResending.value = true;

    try {
      final resp = await repository.postRequestOtpPhone({"phone": number});
      final data = Loginmodel.fromJson(Map<String, dynamic>.from(resp.data));

      if (!data.success) {
        errorToast(
          data.message.isNotEmpty ? data.message : "something_went_wrong".tr,
        );
        return;
      }

      if ((data.id ?? '').isNotEmpty) customerId = data.id!;
      if (data.phone.isNotEmpty) phone = data.phone;

      // Clear the old digits so the customer types the new code.
      otpCtrl.clear();
      otp.value = "";

      successToast("otp_resent_successfully".tr);

      _startTimers(
        resendAfter: data.resendAfterSeconds,
        expiresIn: data.expiresInSeconds,
      );
    } on DioException catch (e) {
      // Respect the server cooldown when it answers 429.
      final retryAfter = apiRetryAfterSeconds(e);
      if (retryAfter != null && retryAfter > 0) {
        resendSeconds.value = retryAfter;
      }

      errorToast(apiErrorMessage(e, "something_went_wrong".tr));
    } catch (e) {
      print("Resend OTP Error: $e");
      errorToast(apiErrorMessage(e, "something_went_wrong".tr));
    } finally {
      isResending.value = false;
    }
  }

  @override
  void onClose() {
    _resendTimer?.cancel();
    _expiryTimer?.cancel();
    otpCtrl.dispose();
    super.onClose();
  }
}
