import 'package:dio/dio.dart';
import 'package:car_wash_customer_app/app/services/api_service.dart';
import 'package:car_wash_customer_app/app/services/endpoints.dart';

class ProfileRepository {
  /// Offers shown in the app ("Offers for you" card + the offers list).
  ///
  /// Hits the customer-scoped endpoint so a coupon the customer already used
  /// (or one that expired) disappears from the list. Falls back to the public
  /// list only when that endpoint does not exist yet (older backend), so the
  /// screen never goes blank during a partial deployment.
  Future<Response> fetchoffers() async {
    try {
      return await ApiService.get(
        EndPoints.apiGetMyOffers,
        requireAuthToken: true,
      );
    } on DioException catch (e) {
      print(
        "⚠️ offers/available failed (${e.response?.statusCode ?? e.type}) — "
        "falling back to the public offer list",
      );
      return await ApiService.get(EndPoints.apiGetfetchoffers);
    }
  }

  /// The new-customer login popup offer (null in the payload when there is
  /// nothing to show).
  Future<Response> fetchPopupOffer() async {
    return await ApiService.get(
      EndPoints.apiOfferPopup,
      requireAuthToken: true,
    );
  }

  /// Tells the backend the popup was displayed, so it never pops again.
  Future<Response> markPopupSeen(String offerId) async {
    return await ApiService.post(
        EndPoints.apiOfferPopupSeen,
        {
          "offer_id": offerId,
        },
        requireAuthToken: true);
  }

  Future<Response> getTermsAndConditions() async {
    return await ApiService.get(EndPoints.apiGetTermsAndConditions);
  }

  Future<Response> getPrivacyPolicy() async {
    return await ApiService.get(EndPoints.apiGetPrivacyPolicy);
  }
}
