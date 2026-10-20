import 'package:royal_airlines/core/network/api_client.dart';
import 'package:royal_airlines/core/network/api_contracts.dart';
import 'package:royal_airlines/models/flight_model.dart';
import 'package:royal_airlines/models/passenger_model.dart';
import 'package:royal_airlines/models/payment_model.dart';
import 'package:royal_airlines/models/reservation_model.dart';

/// ReservationService
/// ------------------
/// Servicio de historial y detalle de reservas contra el backend real.
class ReservationService {
  ReservationService({ApiClient? client}) : _client = client ?? ApiClient();

  final ApiClient _client;

  /// Lista las reservas del usuario autenticado.
  ///
  /// A propósito NO recibe `userId`: el backend identifica al usuario
  /// por el token de la sesión (`Authorization`), no por un parámetro
  /// de la URL — así se evita que un cliente pueda pedir las reservas
  /// de otra cuenta cambiando un query param.
  Future<List<ReservationModel>> fetchReservations() async {
    final response = await _client.get(ApiEndpoints.reservations);

    final data = response['data'];
    final items = data is List ? data : const <dynamic>[];
    return items
        .map((item) => _reservationFromMap(item as Map<String, dynamic>))
        .toList();
  }

  /// Detalle puntual de una reserva (`GET /reservations/{reservationId}`):
  /// devuelve los datos MÁS ACTUALIZADOS (estado, vuelo, asientos,
  /// precio) que tenga el backend para esa reserva.
  Future<ReservationModel> fetchReservationDetail(String reservationId) async {
    final response = await _client.get(
      ApiEndpoints.reservationDetail.replaceAll(
        '{reservationId}',
        Uri.encodeComponent(reservationId),
      ),
    );

    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException(
        'El backend no devolvió el detalle de la reserva',
      );
    }
    return _reservationFromMap(data);
  }

  /// Parsea una reserva usando los MISMOS modelos que el resto de la
  /// app (`FlightModel`/`FareModel`), para que la forma aceptada por el
  /// backend sea una sola: `flight` siempre incluye `fares` (plural).
  /// El `fare` de nivel reserva es la tarifa que el pasajero eligió.
  ReservationModel _reservationFromMap(Map<String, dynamic> json) {
    final flight = FlightModel.fromJson(json['flight'] as Map<String, dynamic>);
    final selectedFare =
        FareModel.fromJson(json['fare'] as Map<String, dynamic>);
    final payment = PaymentModel.fromJson(
      json['payment'] as Map<String, dynamic>,
    );

    final passengers = (json['passengers'] as List? ?? const [])
        .map((item) => PassengerModel(
              fullName: item['fullName'] as String,
              documentNumber: item['documentNumber'] as String,
              birthDate:
                  DateTime.tryParse(item['birthDate'] as String? ?? '') ??
                      DateTime.now().subtract(const Duration(days: 365 * 30)),
            ))
        .toList();

    return ReservationModel(
      id: json['id'] as String,
      confirmationCode: json['confirmationCode'] as String,
      flight: flight,
      fare: selectedFare,
      seats: (json['seats'] as List? ?? const []).cast<String>(),
      passengers: passengers,
      payment: payment,
      totalPrice: (json['totalPrice'] as num).toDouble(),
      bookedAt: DateTime.parse(json['bookedAt'] as String),
    );
  }
}
