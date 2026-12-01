import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:car_wash_customer_app/app/controllers/dashboard/dashboard_controller.dart';
import 'package:car_wash_customer_app/app/custome_widgets/custome_confirmation_dialog.dart';
import 'package:car_wash_customer_app/app/routes/app_routes.dart';
import 'package:car_wash_customer_app/app/theme/app_theme.dart';

class Page4View extends GetView<DashboardController> {
  const Page4View({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.white,
        backgroundColor: AppColors.bgLight,
        title: Text(
          "my_profile".tr,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 20),

                // ---------- AppBar ----------
                // Center(
                //   child: Row(
                //     children: [
                //       const Text(
                //         "My Profile",
                //         style: TextStyle(
                //           fontSize: 22,
                //           fontWeight: FontWeight.w600,
                //         ),
                //       ),
                //       const Spacer(),
                //       const SizedBox(width: 42),
                //     ],
                //   ),
                // ),

                // ---------- Profile card → Account & Privacy ----------
                _profileCard(),

                const SizedBox(height: 26),
                // ---------- Quick Actions ----------
                Row(
                  children: [
                    Expanded(
                      child: _quickActionCard(
                        icon: Icons.assignment_outlined,
                        title: "my_bookings".tr,
                        onTap: () {
                          controller.selectedIndex.value = 1;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _quickActionCard(
                        icon: Icons.car_crash_outlined,
                        title: "my_vehicles".tr,
                        onTap: () {
                          Get.toNamed(Routes.carlist);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Expanded(
                    //   child: _quickActionCard(
                    //     icon: Icons.headset_mic_outlined,
                    //     title: "Help &\nsupport",
                    //     onTap: () {
                    //       // TODO: route
                    //     },
                    //   ),
                    // ),
                  ],
                ),

                const SizedBox(height: 35),

                // ---------- Card Container ----------
                Column(
                  children: [
                    const SizedBox(height: 10),
                    _simpleMenuTile(
                      icon: Icons.location_on_outlined,
                      title: "my_locations".tr,
                      onTap: () => Get.toNamed(Routes.locationslist),
                    ),
                    const SizedBox(height: 10),

                    _simpleMenuTile(
                      icon: Icons.language,
                      title: "language_selection".tr,
                      onTap: () => Get.toNamed(Routes.langchange),
                    ),
                    const SizedBox(height: 10),

                    _simpleMenuTile(
                      icon: Icons.confirmation_number_outlined,
                      title: "my_rewards".tr,
                      onTap: () => Get.toNamed(Routes.mycoupons),
                    ),
                    const SizedBox(height: 10),

                    _simpleMenuTile(
                      icon: Icons.local_offer_outlined,
                      title: "offers".tr,
                      onTap: () => Get.toNamed(Routes.offers),
                    ),
                    const SizedBox(height: 10),

                    _simpleMenuTile(
                      icon: Icons.description_outlined,
                      title: "terms_conditions".tr,
                      onTap: () => Get.toNamed(Routes.termsconditions),
                    ),
                    const SizedBox(height: 10),

                    _simpleMenuTile(
                      icon: Icons.support_agent,
                      title: "contact_support".tr,
                      onTap: () => Get.toNamed(Routes.helpCenter),
                    ),
                    const SizedBox(height: 10),

                    _simpleMenuTile(
                      icon: Icons.info_outline,
                      title: "about_us".tr,
                      onTap: () => Get.toNamed(Routes.aboutus),
                    ),
                    const SizedBox(height: 10),

                    _simpleMenuTile(
                      icon: Icons.privacy_tip_outlined,
                      title: "privacy_policy".tr,
                      onTap: () => Get.toNamed(Routes.privacypolicy),
                    ),
                    const SizedBox(height: 10),

                    // Logout lives here now (moved out of Account & Privacy).
                    _logoutTile(),
                    // _simpleMenuTile(
                    //   title: "my_locations".tr,
                    //   onTap: () => Get.toNamed(Routes.locationslist),
                    // ),
                    // const SizedBox(height: 10),
                    // _simpleMenuTile(
                    //   title: "language_selection".tr,
                    //   onTap: () => Get.toNamed(Routes.langchange),
                    // ),
                    // const SizedBox(height: 10),
                    // _simpleMenuTile(
                    //   title: "my_coupons".tr,
                    //   onTap: () => Get.toNamed(Routes.mycoupons),
                    // ),
                    // const SizedBox(height: 10),
                    // _simpleMenuTile(
                    //   title: "offers".tr,
                    //   onTap: () => Get.toNamed(Routes.offers),
                    // ),
                    // const SizedBox(height: 10),
                    // _simpleMenuTile(
                    //   title: "terms_conditions".tr,
                    //   onTap: () => Get.toNamed(Routes.termsconditions),
                    // ),
                    // const SizedBox(height: 10),
                    // _simpleMenuTile(
                    //   title: "contact_support".tr,
                    //   onTap: () => Get.toNamed(Routes.helpCenter),
                    // ),
                    // const SizedBox(height: 10),
                    // _simpleMenuTile(
                    //   title: "about_us".tr,
                    //   onTap: () => Get.toNamed(Routes.aboutus),
                    // ),
                    // const SizedBox(height: 10),
                    // _simpleMenuTile(
                    //   title: "privacy_policy".tr,
                    //   onTap: () => Get.toNamed(Routes.privacypolicy),
                    // ),
                  ],
                ),

                // Delete account stays on the Account & Privacy screen,
                // reachable from the profile card above.
                const SizedBox(height: 30),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _profileCard() {
    return InkWell(
      onTap: () => Get.toNamed(Routes.accountPrivacy),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            // ---------- Avatar ----------
            Obx(
              () => CircleAvatar(
                radius: 24,
                backgroundColor: AppColors.secondaryLight,
                child: Text(
                  _initials(controller.customerName.value),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textWhiteLight,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),

            // ---------- Name + phone ----------
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Obx(
                    () => Text(
                      controller.customerName.value.isEmpty
                          ? "customer".tr
                          : controller.customerName.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Obx(
                    () => Text(
                      controller.customerPhone.value,
                      // Phone numbers are left-to-right even in Arabic, otherwise
                      // the leading '+' jumps to the other end of the number.
                      textDirection: TextDirection.ltr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        color: Colors.grey,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: Colors.black38,
            ),
          ],
        ),
      ),
    );
  }

  /// "Asdasda Q" -> "AQ" (single word -> "A"), "?" when the name is empty.
  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return "?";

    final first = parts.first.substring(0, 1);
    final last = parts.length > 1 ? parts.last.substring(0, 1) : "";
    return "$first$last".toUpperCase();
  }

  Widget _quickActionCard({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 120,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 28, color: Colors.black),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }

  Widget _simpleMenuTile(
      {required IconData icon,
      required String title,
      required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.borderLightGrayLight),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 24,
              color: AppColors.secondaryLight,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios,
              size: 14,
              color: Colors.black,
            ),
          ],
        ),
      ),
    );
  }

  /// Logout: red border + red text, with the same confirmation dialog the
  /// Account & Privacy screen used before it moved here.
  Widget _logoutTile() {
    return InkWell(
      onTap: _confirmLogout,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.errorLight),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.logout,
              size: 24,
              color: AppColors.errorLight,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                "logout".tr,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.errorLight,
                ),
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios,
              size: 14,
              color: AppColors.errorLight,
            ),
          ],
        ),
      ),
    );
  }

  void _confirmLogout() {
    Get.dialog(
      CustomConfirmationDialog(
        header: 'logout'.tr,
        body: 'are_you_sure_you_want_to_logout'.tr,
        yesText: 'logout'.tr,
        noText: 'cancel'.tr,
        onYes: () {
          Get.back(); // close dialog

          // The logout lives on the dashboard controller (this tab always has
          // it registered). Falling back to plain navigation keeps the button
          // usable if it ever is not.
          if (Get.isRegistered<DashboardController>()) {
            Get.find<DashboardController>().logout();
          } else {
            Get.offAllNamed(Routes.login);
          }
        },
        onNo: () {
          Get.back(); // just close dialog
        },
      ),
      barrierDismissible: false,
    );
  }
}
