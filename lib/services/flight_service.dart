import 'package:royal_airlines/core/network/api_client.dart';
import 'package:royal_airlines/core/network/api_contracts.dart';
import 'package:royal_airlines/models/flight_model.dart';

/// FlightService
/// -------------
/// Servicio HTTP para buscar vuelos y consultar el detalle contra el
/// backend real (Spring Boot). Nunca genera datos localmente.
class FlightService {
  FlightService({ApiClient? client}) : _client = client ?? ApiClient();

  final ApiClient _client;

  Future<List<FlightModel>> searchFlights({
    required String origin,
    required String destination,
    required DateTime departureDate,
    DateTime? returnDate,
    int passengers = 1,
  }) async {
    final response = await _client.get(
      ApiEndpoints.flightsSearch,
      queryParameters: {
        'origin': origin,
        'destination': destination,
        // Fecha simple (yyyy-MM-dd) exactamente como pide el contrato:
        // un backend con LocalDate estricto rechazaría el ISO datetime.
        'departureDate': departureDate.toIso8601String().split('T').first,
        if (returnDate != null)
          'returnDate': returnDate.toIso8601String().split('T').first,
        'passengers': passengers.toString(),
      },
    );

    final data = response['data'];
    final items = data is List ? data : const <dynamic>[];
    return items
        .map((item) => FlightModel.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  /// Detalle de un vuelo puntual (`GET /flights/{flightId}`): devuelve
  /// el vuelo con sus tarifas y cupos ACTUALIZADOS, según lo tenga el
  /// backend en este momento.
  Future<FlightModel> getFlightDetail(String flightId) async {
    final response = await _client.get(
      ApiEndpoints.flightDetail.replaceAll(
        '{flightId}',
        Uri.encodeComponent(flightId),
      ),
    );

    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException('El backend no devolvió el detalle del vuelo');
    }
    return FlightModel.fromJson(data);
  }
}
