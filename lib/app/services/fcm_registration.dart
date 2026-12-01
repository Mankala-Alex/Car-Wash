import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'api_service.dart';
import 'notification_language.dart';

/// Registers THIS device's FCM token for the signed-in customer.
///
/// Why this exists: `main.dart` resolves the token once at app start — which is
/// usually BEFORE the customer logs in. The `PUT customers/fcm-token` call then
/// fails with 401, and nothing re-sends it afterwards: the account ends up with
/// `fcm_token = NULL`, so the backend queues every booking notification with
/// `no-token` and the customer never receives anything (until the app is
/// restarted while already logged in).
///
/// Call this after login and whenever the dashboard loads — it is idempotent and
/// never throws.
Future<String?> registerDeviceFcmToken() async {
  try {
    final token = await FirebaseMessaging.instance.getToken();

    if (token == null || token.isEmpty) {
      debugPrint('[FCM] no device token available yet — skipped');
      return null;
    }

    await ApiService.put('customers/fcm-token', {
      'fcmToken': token,
      // Lets the backend tell an iPhone token from an Android one, so a
      // device that never registered is visible instead of silent.
      'platform': Platform.operatingSystem,
      // Push text is rendered by the BACKEND (the phone draws the banner), so
      // it needs the language this app is running in. Riding along with the
      // token sync means a fresh login is instantly correct, and every app
      // start repairs a missed update.
      'language': await currentNotificationLanguage(),
    }, requireAuthToken: true);

    debugPrint('[FCM] device token registered for the signed-in customer');
    return token;
  } catch (e) {
    debugPrint('[FCM] could not register the device token: $e');
    return null;
  }
}
