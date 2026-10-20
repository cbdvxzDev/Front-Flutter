import 'package:royal_airlines/core/network/api_client.dart';
import 'package:royal_airlines/core/network/api_contracts.dart';
import 'package:royal_airlines/models/airport_model.dart';
import 'package:royal_airlines/models/promotion_model.dart';

/// HomeRepository
/// --------------
/// Única responsable de proveer los datos que consume Home: lista de
/// aeropuertos disponibles, promociones activas y destinos populares.
/// Todo viene del backend real (`GET /airports`, `GET /promotions`,
/// `GET /destinations`).
class HomeRepository {
  HomeRepository({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<List<AirportModel>> getAirports() async {
    final response = await _apiClient.get(ApiEndpoints.airports);
    return _airportList(response['data']);
  }

  /// Promociones activas para el slider de Home.
  Future<List<PromotionModel>> getPromotions() async {
    final response = await _apiClient.get(ApiEndpoints.promotions);
    final data = response['data'];
    if (data is! List) return const <PromotionModel>[];
    return data
        .whereType<Map<String, dynamic>>()
        .where((item) => item['active'] != false)
        .map((item) => PromotionModel(
              title: item['title'] as String? ?? 'Promoción',
              subtitle: item['subtitle'] as String? ?? '',
              discountLabel: item['discountLabel'] as String? ?? '',
            ))
        .toList();
  }

  /// Destinos populares destacados en Home.
  Future<List<AirportModel>> getPopularDestinations() async {
    final response = await _apiClient.get(ApiEndpoints.destinations);
    return _airportList(response['data']);
  }

  List<AirportModel> _airportList(Object? data) {
    if (data is! List) return const <AirportModel>[];
    return data
        .whereType<Map<String, dynamic>>()
        .map(AirportModel.fromJson)
        .toList();
  }
}
