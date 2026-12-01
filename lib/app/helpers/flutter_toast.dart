import 'dart:async';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:get/get.dart';

import '../config/constants.dart';

/// Success message.
///
/// Android: unchanged `fluttertoast` toast.
/// iOS: a soft rounded banner that comes down from the TOP (iOS has no
/// native toast, and a Material `SnackBar` can only be anchored to the
/// bottom).
void successToast(String msg) {
  if (Platform.isIOS) {
    // Neutral grey card (same look as the info cards in the app) + a green
    // check so a success still reads as a success.
    _showTopBanner(
      msg,
      icon: Icons.check_circle_rounded,
      accent: const Color(0xFF0FA958),
      background: const Color(0xFFF4F5F6),
      border: const Color(0xFFE3E5E7),
      textColor: Colors.grey[800]!,
    );
    return;
  }
  Fluttertoast.showToast(
    msg: msg,
    backgroundColor: Colors.grey[300]!.withValues(alpha: 0.8),
    textColor: Colors.grey[800],
    toastLength: Toast.LENGTH_LONG,
    gravity: ToastGravity.BOTTOM,
    timeInSecForIosWeb: 1,
  );
}

/// Error message. Same platform split as [successToast].
void errorToast(String msg) {
  if (Platform.isIOS) {
    // Same card, red tinted.
    _showTopBanner(
      msg,
      icon: Icons.error_rounded,
      accent: const Color(0xFFE5484D),
      background: const Color(0xFFFDEDED),
      border: const Color(0xFFF4C6C8),
      textColor: Colors.red[800]!,
    );
    return;
  }
  Fluttertoast.showToast(
    msg: msg,
    backgroundColor: Colors.grey[300]!.withValues(alpha: 0.8),
    textColor: Colors.red[800],
    toastLength: Toast.LENGTH_LONG,
    gravity: ToastGravity.BOTTOM,
    timeInSecForIosWeb: 1,
  );
}

/// Rounded banner that drops in from the TOP (iOS only).
///
/// Flutter's own `SnackBar` can only sit at the bottom of the Scaffold, and
/// GetX's `Get.snackbar(snackPosition: TOP)` hijacks `Get.back()` (it closes
/// the snackbar and returns instead of popping dialogs — that is what froze
/// the app), so it is just drawn in the overlay: purely visual, no navigation
/// involvement at all.
OverlayEntry? _bannerEntry;

void _showTopBanner(
  String msg, {
  required IconData icon,
  required Color accent,
  required Color background,
  required Color border,
  required Color textColor,
}) {
  final overlay = Get.key.currentState?.overlay;
  final text = msg.trim();
  if (overlay == null || text.isEmpty) return;

  _removeBanner(); // a new toast replaces the previous one

  final entry = OverlayEntry(
    builder: (_) => _TopBanner(
      message: text,
      icon: icon,
      accent: accent,
      background: background,
      border: border,
      textColor: textColor,
    ),
  );

  _bannerEntry = entry;
  overlay.insert(entry);

  Timer(const Duration(seconds: 3), () {
    if (identical(_bannerEntry, entry)) _removeBanner();
  });
}

void _removeBanner() {
  final entry = _bannerEntry;
  _bannerEntry = null;
  if (entry != null && entry.mounted) entry.remove();
}

/// The card itself. Slides down 70px while fading in, tap it to dismiss.
class _TopBanner extends StatelessWidget {
  const _TopBanner({
    required this.message,
    required this.icon,
    required this.accent,
    required this.background,
    required this.border,
    required this.textColor,
  });

  final String message;
  final IconData icon;
  final Color accent;
  final Color background;
  final Color border;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    // Overlay entries are laid out like a Stack, so `Positioned` is valid.
    // Only the pill is hit-testable, so taps elsewhere reach the screen below.
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: -70, end: 0),
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            builder: (context, dy, child) => Transform.translate(
              offset: Offset(0, dy),
              child:
                  Opacity(opacity: (1 + dy / 70).clamp(0.0, 1.0), child: child),
            ),
            child: GestureDetector(
              onTap: _removeBanner,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: border),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(icon, size: 20, color: accent),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        message,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                          color: textColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

loadingPopUp(show) {
  if (show) {
    return showDialog(
      barrierDismissible: false,
      context: Get.context!,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: Container(
          alignment: FractionalOffset.center,
          height: 60,
          padding: const EdgeInsets.all(8),
          child: Platform.isIOS
              ? CupertinoActivityIndicator(
                  color: Constants.primaryColor,
                  radius: 15,
                )
              : CircularProgressIndicator(color: Constants.primaryColor),
        ),
      ),
    );
  } else {
    Get.back();
  }
}
