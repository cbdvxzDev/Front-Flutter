/// ApiEndpoints
/// ------------
/// Contratos HTTP mínimos para una app de vuelos escolar. Los nombres
/// están pensados para que el backend pueda implementarlos sin más dudas.
class ApiEndpoints {
  ApiEndpoints._();

  static const String login = '/auth/login';
  static const String register = '/auth/register';

  /// Login social: la app envía el token de identidad (JWT) que obtuvo
  /// del proveedor — Google (`idToken`) o Apple (`identityToken`) — y el
  /// backend lo verifica con las llaves públicas del proveedor antes de
  /// crear/devolver la sesión. Mismo shape de respuesta que /auth/login.
  static const String authGoogle = '/auth/google';
  static const String authApple = '/auth/apple';
  static const String profile = '/auth/me';
  static const String changePassword = '/auth/change-password';
  static const String forgotPassword = '/auth/forgot-password';
  static const String airports = '/airports';
  static const String promotions = '/promotions';
  static const String destinations = '/destinations';
  static const String flightsSearch = '/flights/search';
  static const String flightDetail = '/flights/{flightId}';
  static const String bookings = '/bookings';
  static const String payments = '/payments/confirm';
  static const String reservations = '/reservations';
  static const String reservationDetail = '/reservations/{reservationId}';

  /// Comparación agregada del usuario actual frente al resto de la
  /// comunidad de Royal Airlines (promedio de reservas, percentil,
  /// destino en tendencia). Se calcula sobre TODA la base de datos, por
  /// eso es la única parte de "Tu Perfil de Viajero" que sí necesita
  /// backend real — no se puede calcular localmente con el historial
  /// de un solo usuario.
  static const String communityInsights = '/insights/community';
}
