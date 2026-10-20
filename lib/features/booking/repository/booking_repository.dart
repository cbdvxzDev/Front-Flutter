import 'package:royal_airlines/models/flight_model.dart';
import 'package:royal_airlines/models/passenger_model.dart';
import 'package:royal_airlines/models/payment_model.dart';
import 'package:royal_airlines/models/reservation_model.dart';
import 'package:royal_airlines/services/booking_service.dart';

/// Error propio del flujo de reserva/pago, para que la UI pueda
/// mostrar un mensaje claro cuando el backend rechaza la operación.
class PaymentException implements Exception {
  const PaymentException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// BookingRepository
/// -----------------
/// Única responsable de confirmar una reserva contra el backend real:
/// 1. `POST /bookings` crea la reserva (queda en estado pendiente de
///    pago) y devuelve el `bookingId`.
/// 2. `POST /payments/confirm` confirma el pago de esa reserva y
///    devuelve el `reservationId` y el `confirmationCode`.
class BookingRepository {
  BookingRepository({BookingService? bookingService})
      : _bookingService = bookingService ?? BookingService();

  final BookingService _bookingService;

  Future<ReservationModel> confirmBooking({
    required FlightModel flight,
    required FareModel fare,
    required List<String> seats,
    required List<PassengerModel> passengers,
    required PaymentModel payment,
    required double totalPrice,
    Map<String, dynamic>? extras,
  }) async {
    final booking = await _bookingService.createBooking(
      flightId: flight.id,
      passengers: passengers,
      fareType: fare.travelClass.name,
      seats: seats,
      extras: extras,
    );
    final bookingId = booking['bookingId'] as String?;
    if (bookingId == null || bookingId.isEmpty) {
      throw const PaymentException(
          'El backend no devolvió el identificador de reserva.');
    }

    // El backend calcula el totalPrice definitivo (tarifa + asientos +
    // extras). El pago DEBE enviar ese monto para que la entidad
    // financiera y el backend coincidan; el total del cliente solo se
    // conserva como fallback si el backend aún no devuelve totalPrice.
    final backendTotal = booking['totalPrice'];
    final amount = backendTotal is num ? backendTotal.toDouble() : totalPrice;

    final paymentResponse = await _bookingService.confirmBooking(
      bookingId: bookingId,
      payment: payment,
      totalPrice: amount,
    );
    if (paymentResponse['status'] != 'approved') {
      throw const PaymentException('Pago rechazado por la entidad financiera.');
    }

    final reservationId =
        paymentResponse['reservationId'] as String? ?? bookingId;
    final confirmationCode =
        paymentResponse['confirmationCode'] as String? ?? reservationId;
    return ReservationModel(
      id: reservationId,
      confirmationCode: confirmationCode,
      flight: flight,
      fare: fare,
      seats: seats,
      passengers: passengers,
      payment: payment,
      totalPrice: amount,
      bookedAt: DateTime.now(),
    );
  }
}
