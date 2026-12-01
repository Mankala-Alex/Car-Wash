import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:car_wash_customer_app/app/routes/app_routes.dart';
import 'package:car_wash_customer_app/app/theme/app_theme.dart';

/// "Account & Privacy" screen.
///
/// Reached from the profile card on the profile tab. It only holds the
/// account-destroying action (delete account), behind its own confirmation:
/// it opens the existing [Routes.deleteAccount] flow, which asks the customer
/// to type DELETE before anything happens.
///
/// Logout was moved to the profile tab (below Privacy Policy).
class AccountPrivacyView extends StatelessWidget {
  const AccountPrivacyView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: AppColors.bgLight,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          'account_privacy'.tr,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ---------- Safety banner ----------
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 22,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.shield_outlined,
                      color: AppColors.secondaryLight,
                      size: 40,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'account_safe_with_us'.tr,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDefaultLight,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'account_privacy_desc'.tr,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 1.45,
                        color: AppColors.textLightBlueLight,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              // ---------- Delete account ----------
              _actionTile(
                icon: Icons.delete_outline,
                title: 'delete_account'.tr,
                subtitle: 'delete_account_desc'.tr,
                background: AppColors.bgLightSecondaryDark,
                borderColor: AppColors.primaryLight,
                onTap: () => Get.toNamed(Routes.deleteAccount),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // ROW
  // ---------------------------------------------------------------------------
  Widget _actionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color background,
    required Color borderColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Icon(icon, size: 26, color: AppColors.secondaryLight),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textDefaultLight,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      color: AppColors.textLightGrayLight,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: AppColors.textLightGrayLight,
            ),
          ],
        ),
      ),
    );
  }
}
