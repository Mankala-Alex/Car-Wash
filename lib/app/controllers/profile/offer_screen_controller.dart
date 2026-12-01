import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:car_wash_customer_app/app/controllers/booking_flow/features_list_controller.dart';
import 'package:car_wash_customer_app/app/helpers/flutter_toast.dart';
import 'package:car_wash_customer_app/app/helpers/media_url.dart';
import 'package:car_wash_customer_app/app/models/booking%20slot/services_model.dart';
import 'package:car_wash_customer_app/app/models/offers_model.dart';
import 'package:car_wash_customer_app/app/repositories/auth/book_service/book_slot_repository.dart';
import 'package:car_wash_customer_app/app/routes/app_routes.dart';

class OfferScreenController extends GetxController {
  final BookSlotRepository repository = BookSlotRepository();

  late Offersmodel offer;

  /// Every service the backend offers. Needed to turn the offer's
  /// `service_ids` into something bookable ("Book & Claim Offer").
  final services = <Servicesmodel>[].obs;
  final isLoadingServices = false.obs;

  /// Guards against a double tap on the claim button while services load.
  final isPreparingBooking = false.obs;

  bool get isArabic =>
      (Get.locale?.languageCode ?? 'en').toLowerCase().startsWith('ar');

  @override
  void onInit() {
    offer = Get.arguments as Offersmodel;
    super.onInit();

    // Instant paint from the home screen cache (when it is already loaded),
    // then a background refresh so a service added on the backend shows up.
    if (Get.isRegistered<FeaturesListController>()) {
      final cached = Get.find<FeaturesListController>().services;
      if (cached.isNotEmpty) services.assignAll(cached);
    }
    loadServices();
  }

  /// Loads the service catalogue used to resolve `offer.serviceIds`.
  Future<void> loadServices() async {
    try {
      isLoadingServices.value = services.isEmpty;

      final response = await repository.fetchAllServices();
      final data = response.data;
      if (data is! List) return;

      final fresh = data
          .whereType<Map>()
          .map((e) => Servicesmodel.fromJson(Map<String, dynamic>.from(e)))
          .where((service) => service.id.isNotEmpty)
          .toList();

      if (fresh.isEmpty) return;

      services.assignAll(fresh);

      // Keep the home screen cache in sync with what we just fetched.
      if (Get.isRegistered<FeaturesListController>()) {
        Get.find<FeaturesListController>().applyServices(fresh);
      }
    } catch (e) {
      print("❌ Failed to load services for the offer: $e");
    } finally {
      isLoadingServices.value = false;
    }
  }

  /// Localized offer title (falls back to the other language).
  String get localizedTitle {
    final preferred = isArabic ? offer.titleAr : offer.titleEn;
    final fallback = isArabic ? offer.titleEn : offer.titleAr;
    return preferred.isNotEmpty ? preferred : fallback;
  }

  /// Services this offer may be booked with.
  ///
  /// * `service_ids` empty  -> the offer is valid on every service.
  /// * otherwise            -> only the listed ids, in catalogue order.
  List<Servicesmodel> get offerServices {
    final ids = offer.serviceIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet();

    if (ids.isEmpty) return services.toList();

    return services.where((service) => ids.contains(service.id)).toList();
  }

  /// True when the customer must pick a service before booking.
  bool get needsServiceSelection => offerServices.length > 1;

  /// Restriction summary shown on the booking screen banner
  /// ("Sunday · 11:20 AM").
  String get restrictionLabel {
    final parts = <String>[];

    if (offer.daysOfWeek.isNotEmpty) {
      parts.add(offer.daysOfWeek.map(dayName).join(", "));
    }
    if (offer.slotStartTimes.isNotEmpty) {
      parts.add(offer.slotStartTimes.map(time12h).join(", "));
    }

    return parts.join(" · ");
  }

  static const List<String> _daysEn = [
    'Sunday',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
  ];

  static const List<String> _daysAr = [
    'الأحد',
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
  ];

  /// `0 = Sunday … 6 = Saturday` -> localized day name.
  String dayName(int day) {
    final list = isArabic ? _daysAr : _daysEn;
    return list[day % 7];
  }

  /// "10:00" -> "10:00 AM".
  String time12h(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length < 2) return hhmm;

    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return hhmm;

    return DateFormat('h:mm a').format(DateTime(2000, 1, 1, hour, minute));
  }

  /// Expiry = the offer's creation date + its validity in days (that is what
  /// the backend uses), shown as `dd-MM-yyyy`.
  String getExpiryDate(Offersmodel offer) {
    final base = DateTime.tryParse(offer.createdAt) ?? DateTime.now();
    final expiryDate = base.add(Duration(days: offer.expiryDays));
    return DateFormat('dd-MM-yyyy').format(expiryDate);
  }

  /// Entry point of the "Book & Claim Offer" button.
  ///
  /// * one eligible service -> straight to "Confirm Car Wash"
  /// * several              -> the view opens the service picker sheet
  ///   ([needsServiceSelection] is true) and calls [openBooking] afterwards
  /// * none                 -> toast, nothing to book
  Future<void> claimOffer() async {
    if (isPreparingBooking.value) return;
    isPreparingBooking.value = true;

    try {
      if (services.isEmpty) {
        await loadServices();
      }

      final eligible = offerServices;

      if (eligible.isEmpty) {
        errorToast("no_services_available".tr);
        return;
      }

      if (eligible.length == 1) {
        openBooking(eligible.first);
      }
    } finally {
      isPreparingBooking.value = false;
    }
  }

  /// Opens "Confirm Car Wash" for [service] with this offer attached.
  ///
  /// The offer travels as the coupon (`coupon_code`) plus its day/time rules
  /// (`coupon_days` / `coupon_slot_times`) so the booking screen can hide the
  /// dates and slots the coupon would be rejected on, and auto-apply the code.
  void openBooking(Servicesmodel service) {
    Get.toNamed(
      Routes.bookslot,
      arguments: {
        "image": resolveMediaUrl(service.imageUrl),
        "name": service.getLocalizedName(),
        "description": service.getLocalizedDescription(),
        "price": service.price.toString(),
        "service_id": service.id,
        "features": service.features,

        // VAT breakdown from the backend
        "vat_percentage": service.vatPercentage,
        "vat_amount": service.vatAmount,
        "total_amount": service.totalAmount,

        // ---- Offer (coupon) context ----
        "coupon_code": offer.offerCode,
        "coupon_title": localizedTitle,
        "coupon_days": offer.daysOfWeek,
        "coupon_slot_times": offer.slotStartTimes,
      },
    );
  }
}
