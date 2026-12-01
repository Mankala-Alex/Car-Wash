import 'package:dio/dio.dart';
import 'dart:async';
import 'package:car_wash_customer_app/app/controllers/booking_flow/features_list_controller.dart';
import 'package:car_wash_customer_app/app/custome_widgets/cancel_booking_sheet.dart';
import 'package:car_wash_customer_app/app/controllers/profile/offers_controller.dart';
import 'package:car_wash_customer_app/app/helpers/secure_store.dart';
import 'package:car_wash_customer_app/app/models/advertisement/advertisement_model.dart';
import 'package:car_wash_customer_app/app/models/offers_model.dart';
import 'package:car_wash_customer_app/app/custome_widgets/new_user_offer_popup.dart';
import 'package:car_wash_customer_app/app/repositories/auth/book_service/profile_repository.dart';
import 'package:car_wash_customer_app/app/repositories/advertisment/advertisement_repository.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:car_wash_customer_app/app/custome_widgets/custome_confirmation_dialog.dart';
import 'package:car_wash_customer_app/app/helpers/flutter_toast.dart';
import 'package:car_wash_customer_app/app/helpers/shared_preferences.dart';
import 'package:car_wash_customer_app/app/models/booking slot/booking_history_model.dart';
import 'package:car_wash_customer_app/app/repositories/auth/auth_repository.dart';
import 'package:car_wash_customer_app/app/repositories/auth/book_service/book_slot_repository.dart';
import 'package:car_wash_customer_app/app/repositories/customers/customer_repository.dart';
import 'package:car_wash_customer_app/app/routes/app_routes.dart';
import 'package:car_wash_customer_app/app/services/notification_permission_service.dart';
import 'package:car_wash_customer_app/app/services/fcm_registration.dart';
import 'package:car_wash_customer_app/app/services/socket_service.dart';
import 'package:car_wash_customer_app/app/models/reviews/review_model.dart';

class DashboardController extends GetxController {
  //for demo purpose only
  //Timer? _refreshTimer;
  // this is just for demo purpose for auto refreshing
  // void _startAutoRefresh() {
  //   _refreshTimer?.cancel();

  //   _refreshTimer = Timer.periodic(
  //     const Duration(seconds: 5), // 👈 demo-friendly
  //     (timer) {
  //       if (customerUuid.isNotEmpty) {
  //         fetchBookingHistory();
  //       }
  //     },
  //   );
  // }
  // this is just for demo purpose for auto refreshing
  final OffersController offersController = Get.find<OffersController>();
  final FeaturesListController featuresController =
      Get.find<FeaturesListController>();

  final AdvertisementRepository advertisementRepository =
      AdvertisementRepository();

  RxList<AdvertisementModel> advertisements = <AdvertisementModel>[].obs;

  RxBool isAdvertisementsLoading = false.obs;

  //-----------------------
  // NEW-CUSTOMER OFFER POPUP
  //-----------------------
  final ProfileRepository profileRepository = ProfileRepository();

  /// Only one popup per app run.
  bool _offerPopupChecked = false;

  /// Asks the backend whether a new customer should see an offer popup.
  ///
  /// The backend decides everything (new customer = no bookings, offer active,
  /// not used and never shown to him), so the app only renders the answer.
  Future<void> maybeShowNewUserOfferPopup() async {
    if (_offerPopupChecked) return;
    _offerPopupChecked = true;

    if (customerUuid.isEmpty) return;

    try {
      final response = await profileRepository.fetchPopupOffer();
      final data = response.data;

      final raw = data is Map ? data['offer'] : null;
      if (raw is! Map) return;

      final offer = Offersmodel.fromJson(Map<String, dynamic>.from(raw));
      if (offer.offerCode.isEmpty) return;

      // Wait for the home screen to be fully on screen.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (Get.currentRoute.isEmpty) return;
        showNewUserOfferPopup(offer);
      });

      // Remember it right away so it never pops twice (even if the customer
      // closes the app while it is open).
      profileRepository.markPopupSeen(offer.id);
    } catch (e) {
      // A popup must never break the home screen.
      print("ℹ️ Offer popup skipped: $e");
    }
  }

  Future<void> refreshHomeData() async {
    try {
      await Future.wait([
        featuresController.getAllServices(),
        offersController.fetchOffers(),
        fetchBookingHistory(),
        fetchAdvertisements(),
      ]);

      print("✅ Home page refreshed successfully");
    } catch (e) {
      print("❌ Error refreshing home page: $e");
    }
  }

  Future<void> fetchAdvertisements() async {
    try {
      isAdvertisementsLoading.value = true;

      final response = await advertisementRepository.getAdvertisements();

      final data = response.data;

      if (data is List) {
        final List<AdvertisementModel> loadedAdvertisements = data
            .map(
              (item) =>
                  AdvertisementModel.fromJson(Map<String, dynamic>.from(item)),
            )
            .where((ad) => ad.status.toLowerCase() == 'active')
            .toList();

        loadedAdvertisements.sort(
          (a, b) => a.displayOrder.compareTo(b.displayOrder),
        );

        advertisements.assignAll(loadedAdvertisements);

        print("✅ Advertisements loaded: ${advertisements.length}");
      } else {
        advertisements.clear();

        print("⚠️ Advertisement API returned unexpected data");
      }
    } catch (e) {
      advertisements.clear();

      print("❌ Advertisement error: $e");
    } finally {
      isAdvertisementsLoading.value = false;
    }
  }

  var selectedIndex = 0.obs;
  final repo = BookSlotRepository();

  final AuthRepository _authRepo = AuthRepository();

  var isLoading = false.obs;

  Rx<Datum?> trackingBooking = Rx<Datum?>(null);

  RxString customerName = ''.obs;
  RxString customerEmail = ''.obs;
  RxString customerPhone = ''.obs;

  // BOOKINGS
  RxList<Datum> currentBookings = <Datum>[].obs;
  RxList<Datum> pastBookings = <Datum>[].obs;

  /// UUID (no numeric ID anymore)
  String customerUuid = "";

  /// Fallback poll for the tracking card (see `_startActiveBookingPoll`).
  Timer? _activeBookingTimer;

  /// Debounce for the socket-driven refresh (several events can arrive at once).
  Timer? _socketRefreshDebounce;

  /// Pulls the latest booking state right after a socket event.
  ///
  /// The technician app refreshes its lists on every socket event; the customer
  /// app does the same here so the tracking card can never show a stale status
  /// because a payload did not fit the local model.
  void _scheduleSocketRefresh() {
    _socketRefreshDebounce?.cancel();
    _socketRefreshDebounce = Timer(const Duration(milliseconds: 400), () {
      fetchBookingHistory(silent: true);
    });
  }

  @override
  void onInit() {
    super.onInit();
    _initializeController();
  }

  @override
  void onClose() {
    // Leaving the home page (logout, or `Get.offAllNamed(Routes.dashboard)`
    // after a booking) arms the notification prompt again, so coming back home
    // asks once more while notifications are still disabled.
    NotificationPermissionService.instance.resetPromptFlag();
    _activeBookingTimer?.cancel();
    _activeBookingTimer = null;
    _socketRefreshDebounce?.cancel();
    _socketRefreshDebounce = null;
    super.onClose();
  }

  Future<void> _initializeController() async {
    try {
      isLoading.value = true;

      await loadCustomerInfo();

      // Always try to refresh customer details from server when UUID present
      if (customerUuid.isNotEmpty) {
        await fetchCustomerDetails();
      }

      await fetchAdvertisements();

      // New customers get the offer popup once, right after the home loads.
      await maybeShowNewUserOfferPopup();

      // The push-notification permission is asked here — never on the splash
      // screen — and asked again on every launch until the customer accepts.
      // Not awaited: the home screen must not wait for the customer's answer.
      NotificationPermissionService.instance.promptAfterLoginIfNeeded();

      final arg = Get.arguments;

      if (arg != null && arg is int) {
        selectedIndex.value = arg;
      }

      if (customerUuid.isNotEmpty) {
        await _setupSocketConnection();
        _setupSocketListeners();

        // Safety net for accounts that logged in before their device token was
        // stored (fresh install / token resolved before login): make sure the
        // backend knows this device, otherwise every push is queued as
        // "no-token" and the customer receives nothing.
        unawaited(registerDeviceFcmToken());

        // Safety net: sockets can be dropped (mobile network, app backgrounded,
        // iOS suspending the process). Polling only while a booking is active
        // means the tracking card can never stay stuck on an old status.
        _startActiveBookingPoll();

        // Load the bookings right away — not only when the My Bookings tab was
        // opened. The HOME screen shows the tracking card, so the customer must
        // see "technician assigned" the moment it happens, even on a cold start.
        await fetchBookingHistory(silent: true);
      }
    } catch (e) {
      print("❌ Dashboard init error: $e");
    } finally {
      isLoading.value = false;
    }
  }

  // @override
  // void onInit() {
  //   super.onInit();
  //   _initializeController();
  //   final arg = Get.arguments;
  //   if (arg != null && arg is int) {
  //     selectedIndex.value = arg;
  //     print("🔥 Setting selectedIndex from arguments → $arg");
  //   }
  // }

  // // Initialize controller with proper async handling
  // Future<void> _initializeController() async {
  //   try {
  //     isLoading.value = true;

  //     await loadCustomerInfo();
  //     if (customerUuid.isNotEmpty) {
  //       // Don't fetch booking history here.
  //       // It will be fetched only when user opens Page2 (My Bookings).

  //       await _setupSocketConnection();
  //       _setupSocketListeners();
  //     }
  //     // if (customerUuid.isNotEmpty) {
  //     //   await fetchBookingHistory();
  //     //   // Connect socket and set up listeners
  //     //   _setupSocketConnection();
  //     //   _setupSocketListeners();
  //     //   // this is just for demo purpose for auto refreshing
  //     //   _startAutoRefresh();
  //     //   // this is just for demo purpose for auto refreshing
  //     // }
  //   } catch (e) {
  //     print("❌ Dashboard init error: $e");
  //   } finally {
  //     isLoading.value = false;
  //   }
  // }

  // ===== SOCKET.IO INTEGRATION =====

  /// 30 s refresh while the customer has an active booking.
  ///
  /// The socket pushes status changes instantly; this poll is the fallback for
  /// the cases where the socket is not connected (backgrounded app, network
  /// switch, server restart). It stops touching the API as soon as no booking is
  /// active any more.
  void _startActiveBookingPoll() {
    _activeBookingTimer?.cancel();
    _activeBookingTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (customerUuid.isEmpty) return;
      // No `currentBookings.isEmpty` guard: the very first booking (or the one
      // accepted right now) has to appear by itself, which means we must keep
      // asking the server even while the list is still empty.
      fetchBookingHistory(silent: true);
    });
  }

  /// Called when the app comes back to the foreground (see `main.dart`).
  ///
  /// iOS suspends the process and the socket is usually dead afterwards, so the
  /// tracking card is refreshed immediately instead of waiting for the poll.
  void refreshOnResume() {
    if (customerUuid.isEmpty) return;
    fetchBookingHistory(silent: true);
  }

  /// Setup socket connection
  Future<void> _setupSocketConnection() async {
    try {
      final socketService = Get.find<SocketService>();
      if (!socketService.isConnected) {
        await socketService.connect();
      }
    } catch (e) {
      print("❌ Socket connection error: $e");
    }
  }

  /// Setup socket event listeners
  void _setupSocketListeners() {
    try {
      final socketService = Get.find<SocketService>();

      // Listen to booking_accepted event
      ever(socketService.bookingAcceptedEvent, (data) {
        if (data != null) {
          print("📡 Socket: booking_accepted received");
          _updateBookingFromSocket(data, "ASSIGNED");
        }
      });

      // Listen to booking_arrived event
      ever(socketService.bookingArrivedEvent, (data) {
        if (data != null) {
          print("📡 Socket: booking_arrived received");
          _updateBookingFromSocket(data, "ARRIVED");
        }
      });

      // Listen to booking_started event
      ever(socketService.bookingStartedEvent, (data) {
        if (data != null) {
          print("📡 Socket: booking_started received");
          _updateBookingFromSocket(data, "IN_PROGRESS");
        }
      });

      // Listen to booking_completed event
      ever(socketService.bookingCompletedEvent, (data) {
        if (data != null) {
          print("📡 Socket: booking_completed received");
          _updateBookingFromSocket(data, "COMPLETED");
        }
      });

      // Technician asked the office to cancel, or the office decided
      // (approved = cancelled + refund decision, rejected = service continues).
      // The tracking card must not wait for a manual refresh: pull the latest
      // state straight away.
      ever(socketService.bookingUpdatedEvent, (data) {
        if (data != null) {
          print("📡 Socket: booking updated (cancellation flow)");
          _scheduleSocketRefresh();
        }
      });

      print("✅ Socket listeners set up successfully");
    } catch (e) {
      print("❌ Error setting up socket listeners: $e");
    }
  }

  /// Update booking status from socket event
  /// Safely handles both payload formats
  void _updateBookingFromSocket(
    Map<String, dynamic> socketData,
    String expectedStatus,
  ) {
    try {
      // Extract booking ID from socket data
      final bookingId = socketData['id'] ?? socketData['booking_id'];
      if (bookingId == null) {
        print("⚠️ No booking ID found in socket data");
        return;
      }

      print("🔄 Updating booking: $bookingId to status: $expectedStatus");

      // Update in currentBookings
      final currentIndex = currentBookings.indexWhere(
        (booking) => booking.id == bookingId,
      );

      if (currentIndex != -1) {
        // UPDATE existing booking
        final oldBooking = currentBookings[currentIndex];
        final updatedJson = oldBooking.toJson();
        updatedJson['status'] = expectedStatus;

        if (socketData.containsKey('washer_id')) {
          updatedJson['washer_id'] = socketData['washer_id'];
        }
        if (socketData.containsKey('washer_name')) {
          updatedJson['washer_name'] = socketData['washer_name'];
        }
        if (socketData.containsKey('washer_phone')) {
          updatedJson['washer_phone'] = socketData['washer_phone'];
        }

        final updatedBooking = Datum.fromJson(updatedJson);
        currentBookings[currentIndex] = updatedBooking;

        trackingBooking.value = updatedBooking;
      } else {
        // The booking is not in the list yet (or the payload does not match the
        // model). Instead of guessing with a half-parsed booking, pull the real
        // state from the API — this is what makes the card appear/update
        // without a manual refresh.
        fetchBookingHistory(silent: true);
      }

      // Whatever happened above, confirm the state with the server (the same
      // thing the technician app does with `refreshAll()` after a socket event).
      _scheduleSocketRefresh();

      // Check if booking should move to past bookings (COMPLETED)
      if (expectedStatus == "COMPLETED") {
        final pastIndex = pastBookings.indexWhere(
          (booking) => booking.id == bookingId,
        );

        if (pastIndex == -1 && currentIndex != -1) {
          // Move from current to past
          final booking = currentBookings.removeAt(currentIndex);
          pastBookings.add(booking);
          trackingBooking.value = null;

          print("✅ Booking moved to past bookings: $bookingId");
        }
      }
    } catch (e) {
      print("❌ Error updating booking from socket: $e");
    }
  }

  // ===== END SOCKET.IO INTEGRATION =====

  // -----------------------------------------------------
  // LOAD CUSTOMER DATA (UUID + NAME + EMAIL)
  // -----------------------------------------------------
  Future<void> loadCustomerInfo() async {
    customerUuid = await SharedPrefsHelper.getString("customerUuid") ?? "";
    customerName.value =
        await SharedPrefsHelper.getString("customerName") ?? "";
    customerEmail.value =
        await SharedPrefsHelper.getString("customerEmail") ?? "";
    customerPhone.value =
        await SharedPrefsHelper.getString("customerPhone") ?? "";

    print("UUID = $customerUuid");
  }

  final CustomerRepository _customerRepo = CustomerRepository();

  Future<void> fetchCustomerDetails() async {
    if (customerUuid.isEmpty) return;

    try {
      isLoading.value = true;

      final resp = await _customerRepo.getCustomer(customerUuid);

      final data = resp.data;

      if (data != null && data is Map<String, dynamic>) {
        final first = (data['firstName'] ?? '') as String;
        final last = (data['lastName'] ?? '') as String;
        final fullName = ("${first.trim()} ${last.trim()}".trim());

        if (fullName.isNotEmpty) customerName.value = fullName;
        if ((data['email'] ?? '').toString().isNotEmpty) {
          customerEmail.value = data['email'];
        }
        if ((data['mobile'] ?? '').toString().isNotEmpty) {
          customerPhone.value = data['mobile'];
        }

        // Persist for later launches
        await SharedPrefsHelper.setString("customerName", customerName.value);
        await SharedPrefsHelper.setString("customerEmail", customerEmail.value);
        await SharedPrefsHelper.setString("customerPhone", customerPhone.value);
      }
    } catch (e) {
      print("❌ fetchCustomerDetails error: $e");
    } finally {
      isLoading.value = false;
    }
  }

  // -----------------------------------------------------
  // FETCH BOOKING HISTORY USING UUID ONLY
  // -----------------------------------------------------
  /// Loads the customer's bookings.
  ///
  /// [silent] skips the loading overlay — used by the socket listeners and the
  /// 30 s safety poll, so the tracking card can refresh in the background
  /// without flashing a spinner over the whole dashboard.
  Future<void> fetchBookingHistory({bool silent = false}) async {
    if (customerUuid.isEmpty) return;

    try {
      if (!silent) isLoading.value = true;

      final body = {"customer_id": customerUuid};
      final resp = await repo.postBookingsHistory(body);

      final model = Bookinghistorymodel.fromJson(resp.data);
      splitBookings(model.bookings);
      await loadReviewsForCompletedBookings();
    } catch (e) {
      print("❌ History error: $e");
    } finally {
      if (!silent) isLoading.value = false;
    }
  }

  // -----------------------------------------------------
  // SPLIT INTO CURRENT & PAST BOOKINGS
  // -----------------------------------------------------
  void splitBookings(List<Datum> allBookings) {
    // Status values are compared case-insensitively: the backend has legacy
    // rows stored as 'arrived' / 'pending' that must not disappear.
    String st(Datum b) => (b.status ?? '').toUpperCase();

    // CURRENT BOOKINGS (VISIBLE LIST)
    currentBookings.value = allBookings
        .where(
          (b) =>
              st(b) == "PENDING" ||
              st(b) == "ASSIGNED" ||
              st(b) == "ARRIVED" ||
              st(b) == "IN_PROGRESS",
        )
        .toList();

    // TRACKING BOOKING (PRIORITY BASED)
    final trackingList = allBookings
        .where(
          (b) =>
              st(b) == "IN_PROGRESS" ||
              st(b) == "ARRIVED" ||
              st(b) == "ASSIGNED",
        )
        .toList();

    trackingBooking.value = trackingList.isNotEmpty ? trackingList.first : null;

    // PAST BOOKINGS
    // Completed services AND cancelled ones (an approved cancellation keeps the
    // booking row, so the customer can still see its details and refund state).
    pastBookings.value = allBookings
        .where(
          (b) =>
              st(b) == "COMPLETED" ||
              st(b) == "CANCELLED" ||
              st(b) == "CANCELED",
        )
        .toList();

    for (final booking in pastBookings) {
      if (booking.id.isNotEmpty &&
          !reviewsByBookingId.containsKey(booking.id)) {
        reviewsByBookingId.remove(booking.id);
      }
    }

    print("trackingBooking = ${trackingBooking.value?.status}");
  }

  // -----------------------------------------------------
  // BOTTOM NAVIGATION
  // -----------------------------------------------------
  Future<void> updateIndex(int index) async {
    selectedIndex.value = index;

    // Page2 = My Bookings tab
    if (index == 1) {
      await fetchBookingHistory();
    }
  }

  // ===== WALLET (unchanged) =====
  RxDouble selectedAmount = 1000.0.obs;
  RxInt selectedChipIndex = 1.obs;

  TextEditingController amountCtrl = TextEditingController(text: "1000");

  // DROPDOWN
  RxBool dropdownOpen = false.obs;
  RxInt selectedDropdownValue = 1000.obs;

  List<int> dropdownValues = [500, 1000, 2000, 5000, 10000];

  void toggleDropdown() {
    dropdownOpen.value = !dropdownOpen.value;
  }

  void selectDropdown(int value) {
    selectedDropdownValue.value = value;
    updateAmount(value.toDouble());
    dropdownOpen.value = false;
  }

  void updateAmount(double value) {
    selectedAmount.value = value;
    amountCtrl.text = value.toInt().toString();
    selectedChipIndex.value = -1;
  }

  void selectChip(int index, double value) {
    selectedChipIndex.value = index;
    updateAmount(value);
  }

  void onAmountTyped(String v) {
    selectedChipIndex.value = -1;
    selectedAmount.value = double.tryParse(v) ?? 0;
  }

  // Reviews keyed by booking ID; this is the source of truth after the API has been checked.
  final RxMap<String, ReviewModel?> reviewsByBookingId =
      <String, ReviewModel?>{}.obs;

  bool isBookingReviewed(String bookingId) {
    final review = reviewsByBookingId[bookingId];
    return review != null && review.id.isNotEmpty;
  }

  double getBookingReviewRating(String bookingId) {
    final review = reviewsByBookingId[bookingId];
    return review?.rating.toDouble() ?? 0.0;
  }

  Future<void> loadReviewForBooking(String bookingId) async {
    if (bookingId.trim().isEmpty) return;

    try {
      final response = await repo.getReviewByBooking(bookingId);
      final data = response.data;
      final review = ReviewModel.fromResponse(data);

      if (review != null && review.id.isNotEmpty) {
        reviewsByBookingId[bookingId] = review;
      } else {
        reviewsByBookingId.remove(bookingId);
      }
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 404 || code == 400) {
        reviewsByBookingId.remove(bookingId);
        return;
      }

      if (code == 401 || code == 403) {
        reviewsByBookingId.remove(bookingId);
        errorToast('please_login_again'.tr);
        return;
      }

      reviewsByBookingId.remove(bookingId);
    } catch (e) {
      reviewsByBookingId.remove(bookingId);
    }
  }

  Future<void> loadReviewsForCompletedBookings() async {
    if (pastBookings.isEmpty) return;

    for (final booking in pastBookings) {
      if (booking.id.trim().isNotEmpty) {
        await loadReviewForBooking(booking.id);
      }
    }
  }

  Future<void> submitReview({
    required String bookingId,
    required int rating,
    required String comment,
  }) async {
    if (bookingId.trim().isEmpty) {
      errorToast('invalid_booking'.tr);
      return;
    }

    if (rating < 1 || rating > 5) {
      errorToast('select_rating_range'.tr);
      return;
    }

    try {
      final response = await repo.createReview({
        'booking_id': bookingId,
        'rating': rating,
        'comment': comment,
      });

      final review = ReviewModel.fromResponse(response.data);
      if (review != null) {
        reviewsByBookingId[bookingId] = review;
        successToast('review_submitted'.tr);
        await fetchBookingHistory();
        await loadReviewForBooking(bookingId);
        update();
        return;
      }

      errorToast('review_failed'.tr);
    } on DioException catch (e) {
      final errorMessage = _extractReviewErrorMessage(e);
      if (errorMessage.isNotEmpty) {
        errorToast(errorMessage);
      } else {
        errorToast('unable_submit_review'.tr);
      }
    } catch (e) {
      errorToast('unable_submit_review'.tr);
    }
  }

  String _extractReviewErrorMessage(DioException error) {
    final responseData = error.response?.data;
    if (responseData is Map) {
      final message = responseData['message'] ?? responseData['error'];
      if (message != null && message.toString().isNotEmpty) {
        return message.toString();
      }
    }

    if (responseData is String && responseData.isNotEmpty) {
      return responseData;
    }

    if (error.response?.statusCode == 401 ||
        error.response?.statusCode == 403) {
      return 'session_expired_login'.tr;
    }

    if (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.unknown) {
      return 'connection_problem_try_again'.tr;
    }

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return 'request_took_too_long'.tr;
    }

    return '';
  }

  /// Opens the cancellation sheet for a booking.
  ///
  /// Loads the cancellation policy + the reason list + whether this booking is
  /// still cancellable (technician not assigned and inside the allowed window),
  /// then shows [CancelBookingSheet]. Submitting only creates a request — an
  /// admin approves it in the portal and only then is the payment refunded.
  Future<void> openCancellationSheet(String bookingCode) async {
    if (bookingCode.isEmpty) return;

    isLoading.value = true;

    try {
      final resp = await repo.getCancellationPolicy(bookingCode);
      final data = Map<String, dynamic>.from(resp.data as Map);

      if (data["success"] != true) {
        errorToast("failed_to_load_cancellation_policy".tr);
        return;
      }

      final isArabic = Get.locale?.languageCode == 'ar';

      Get.bottomSheet(
        CancelBookingSheet(
          data: data,
          isArabic: isArabic,
          onSubmit: (reasonCode, notes) async {
            return await submitCancellationRequest(
              bookingCode,
              reasonCode: reasonCode,
              notes: notes,
            );
          },
        ),
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        barrierColor: Colors.black54,
      );
    } catch (e) {
      print("❌ Cancellation policy error: $e");
      errorToast("failed_to_load_cancellation_policy".tr);
    } finally {
      isLoading.value = false;
    }
  }

  /// Sends the cancellation request to the backend.
  Future<bool> submitCancellationRequest(
    String bookingCode, {
    required String reasonCode,
    String? notes,
  }) async {
    try {
      final resp = await repo.requestCancellation(
        bookingCode,
        reasonCode: reasonCode,
        notes: notes,
      );

      if (resp.data["success"] == true) {
        successToast("cancellation_request_sent".tr);
        fetchBookingHistory();
        return true;
      }

      errorToast("failed_to_cancel_booking".tr);
      return false;
    } on DioException catch (e) {
      final data = e.response?.data;
      final message = data is Map ? data["message"]?.toString() : null;

      errorToast(message ?? "failed_to_cancel_booking".tr);
      return false;
    } catch (e) {
      print("❌ Cancellation request error: $e");
      errorToast("failed_to_cancel_booking".tr);
      return false;
    }
  }

  // EDIT
  Future<void> editBooking(Map booking) async {
    // Same rule as cancelling: a technician already took this booking, so the
    // slot/service cannot be changed by the customer any more. Guarded here as
    // well as in the card UI so no stale screen can open the edit flow.
    final code = (booking["booking_code"] ?? "").toString();
    final index = currentBookings.indexWhere((b) => b.bookingCode == code);
    final locked = index == -1
        ? null
        : currentBookings[index].hasTechnicianAssigned;
    if (locked == true) {
      Get.dialog(
        CustomConfirmationDialog(
          header: "edit_booking".tr,
          body: "edit_blocked_technician_assigned".tr,
          yesText: "close".tr,
          isCancel: false,
          onYes: Get.back,
        ),
      );
      return;
    }

    /// Navigate to BookSlotView with booking details but EMPTY selections
    Get.toNamed(
      Routes.featureslist,
      arguments: {
        "is_edit": true,
        "booking_code": booking["booking_code"],
        "vehicle": booking["vehicle"],
        "service_id": booking["service_id"],
        "service_name": booking["service_name"],
        "slot_id": booking["slot_id"],
      },
    );
  }

  Future<void> logout() async {
    try {
      // 1️⃣ Disconnect socket
      final socketService = Get.find<SocketService>();
      await socketService.disconnect();
    } catch (e) {
      print("⚠️ Socket disconnect error: $e");
    }

    try {
      // 2️⃣ Call logout API
      await _authRepo.postLogout();
    } catch (e) {
      print("Logout API error: $e");
    } finally {
      // 3️⃣ Clear SharedPreferences
      await SharedPrefsHelper.clearAll();

      // 4️⃣ Clear Secure Storage  🔥 IMPORTANT
      await FlutterSecureStore().deleteAllData();

      // 5️⃣ Reset GetX
      Get.deleteAll(force: true);

      // 6️⃣ Navigate
      Get.offAllNamed(Routes.login);
    }
  }
  // Future<void> logout() async {
  //   try {
  //     // 1️⃣ Disconnect socket
  //     final socketService = Get.find<SocketService>();
  //     await socketService.disconnect();
  //   } catch (e) {
  //     // Socket disconnect failure should NOT block logout
  //     print("⚠️ Socket disconnect error: $e");
  //   }

  //   try {
  //     // 2️⃣ Call logout API
  //     await _authRepo.postLogout();
  //   } catch (e) {
  //     // API failure should NOT block logout
  //     print("Logout API error: $e");
  //   } finally {
  //     // 3️⃣ Clear local data ALWAYS
  //     await SharedPrefsHelper.clearAll();

  //     // 4️⃣ Reset GetX state
  //     Get.deleteAll(force: true);

  //     // 5️⃣ Navigate to login
  //     Get.offAllNamed(Routes.login);
  //   }
  // }
}
