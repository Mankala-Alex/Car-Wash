import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../helpers/shared_preferences.dart';
import 'api_service.dart';

/// Keeps the BACKEND in sync with the language the customer app is using.
///
/// Why this exists: a push notification is drawn by the phone (system tray), so
/// the app cannot translate it — the backend has to send the right language.
/// `customers.preferred_language` is what the backend renders the notification
/// with, so it must follow this device.
///
/// Where it is sent from:
///   * `fcm_registration.dart` — after login / on every dashboard load (rides
///     along with the FCM token call, so a fresh login is instantly correct),
///   * `main.dart` — on app start / token refresh (self-healing resync),
///   * `lang_change_controller.dart` — the moment the customer switches language.

/// `ar-SA` / `AR` / `ar` -> `ar`; everything else -> `en`.
String normalizeNotificationLanguage(String? code) {
  final value = (code ?? '').trim().toLowerCase();
  return value.startsWith('ar') ? 'ar' : 'en';
}

/// The language the app is ACTUALLY showing.
///
/// `Get.locale` wins over the stored value: it is updated the instant the
/// customer taps a language (`Get.updateLocale`), while the SharedPreferences
/// write can still be in flight — and on the language-selection screen it used
/// to be fired without `await`, so the store could stay on the old language
/// while the whole UI was already Arabic. That mismatch is exactly how an Arabic
/// customer received English notifications.
Future<String> currentNotificationLanguage() async {
  final live = Get.locale?.languageCode;
  if (live != null && live.isNotEmpty) {
    return normalizeNotificationLanguage(live);
  }

  try {
    final code = await SharedPrefsHelper.getString(
      SharedPrefsHelper.languageCode,
    );
    return normalizeNotificationLanguage(code);
  } catch (e) {
    debugPrint('[i18n] could not read the stored language: $e');
    return 'en';
  }
}

/// Tells the backend which language to use for this customer's notifications.
///
/// Requires a signed-in customer. Never throws: failing to sync must never
/// break a language change (the value is already saved on the device and the
/// next FCM-token call re-sends it).
Future<void> syncNotificationLanguage() async {
  try {
    final language = await currentNotificationLanguage();

    await ApiService.put('customers/language', {
      'language': language,
    }, requireAuthToken: true);

    debugPrint('[i18n] notification language synced: $language');
  } catch (e) {
    debugPrint('[i18n] could not sync the notification language: $e');
  }
}
