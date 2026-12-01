import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../helpers/shared_preferences.dart';

class LangSelectionController extends GetxController {
  var selectedValue = 'en'.obs;
  @override
  void onInit() async {
    String? languageCode = await SharedPrefsHelper.getString(
      SharedPrefsHelper.languageCode,
    );

    // Preselect what the customer used last time (nothing to change on a first
    // install).
    if (languageCode.isNotEmpty) {
      selectedValue.value = languageCode;
    }

    super.onInit();
  }

  Future<void> changeLanguage() async {
    // Await the writes: navigating away before they finish is how the stored
    // language used to stay on the old value while the UI was already Arabic
    // (and therefore why notifications kept arriving in English).
    if (selectedValue.value == 'en') {
      await SharedPrefsHelper.setString(SharedPrefsHelper.languageCode, 'en');
      await SharedPrefsHelper.setString(SharedPrefsHelper.countryCode, 'US');
      Get.updateLocale(const Locale('en', 'US'));
    } else {
      await SharedPrefsHelper.setString(SharedPrefsHelper.languageCode, 'ar');
      await SharedPrefsHelper.setString(SharedPrefsHelper.countryCode, 'SA');
      Get.updateLocale(const Locale('ar', 'SA'));
    }
    Get.offNamed('/login');
  }
}
