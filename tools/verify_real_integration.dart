// tools/verify_real_integration.dart
//
// Verificación de extremo a extremo del Mock Server contra el contrato
// real de la app. Usa los MISMOS modelos con los que Flutter parsea las
// respuestas, así que si este script pasa, los parsers de la app aceptan
// lo que devuelve el servidor.
//
// No depende de Flutter ni de plugins (solo dart:io y modelos puros),
// por eso se puede correr en consola:
//
//     dart run tools/verify_real_integration.dart
//
// Opciones:
//     --base-url=http://localhost:8080/v1
//     --email=demo@royalairlines.com
//     --password=Demo2026!
//
// Código de salida: 0 = todo OK, 1 = hay fallos, 2 = servidor caído.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:royal_airlines/core/network/api_contracts.dart';
import 'package:royal_airlines/models/airport_model.dart';
import 'package:royal_airlines/models/flight_model.dart';
import 'package:royal_airlines/models/reservation_model.dart';
import 'package:royal_airlines/models/traveler_profile_model.dart';
import 'package:royal_airlines/models/user_model.dart';

class ApiResponse {
  ApiResponse(this.status, this.body, this.raw);

  final int status;
  final Map<String, dynamic> body;
  final String raw;
}

int _passed = 0;
int _failed = 0;

void section(String title) {
  stdout.writeln('\n=== $title ===');
}

void check(String name, bool condition, [String detail = '']) {
  if (condition) {
    _passed++;
    stdout.writeln('  [OK]   $name');
  } else {
    _failed++;
    stdout.writeln('  [FALLO] $name${detail.isEmpty ? '' : ' -> $detail'}');
  }
}

Future<ApiResponse> request(
  HttpClient client,
  String baseUrl,
  String method,
  String path, {
  Map<String, dynamic>? body,
  String? token,
}) async {
  final uri = Uri.parse('$baseUrl$path');
  final req = await client.openUrl(method, uri);
  req.headers
      .set(HttpHeaders.contentTypeHeader, 'application/json; charset=utf-8');
  req.headers.set(HttpHeaders.acceptHeader, 'application/json');
  if (token != null && token.isNotEmpty) {
    req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
  }
  if (body != null) req.write(jsonEncode(body));

  final res = await req.close();
  final raw = await res.transform(utf8.decoder).join();

  Map<String, dynamic> parsed;
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) {
      parsed = decoded;
    } else {
      parsed = <String, dynamic>{'__no_map__': decoded};
    }
  } catch (_) {
    parsed = <String, dynamic>{'__invalid_json__': raw};
  }
  return ApiResponse(res.statusCode, parsed, raw);
}

Future<void> main(List<String> args) async {
  var baseUrl = 'http://localhost:8080/v1';
  var email = 'demo@royalairlines.com';
  var password = 'Demo2026!';

  for (final arg in args) {
    if (arg.startsWith('--base-url='))
      baseUrl = arg.substring('--base-url='.length);
    if (arg.startsWith('--email=')) email = arg.substring('--email='.length);
    if (arg.startsWith('--password='))
      password = arg.substring('--password='.length);
  }
  baseUrl = baseUrl.replaceAll(RegExp(r'/+$'), '');

  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);

  stdout.writeln('Verificando Mock Server en $baseUrl');

  try {
    await client.getUrl(Uri.parse('$baseUrl/airports'));
  } on SocketException {
    stderr.writeln(
      '\nNo se pudo conectar al servidor. Arráncalo con:\n'
      '    node tools/mock-backend.js',
    );
    exit(2);
  } on Exception {
    stderr.writeln(
      '\nNo se pudo conectar al servidor. Arráncalo con:\n'
      '    node tools/mock-backend.js',
    );
    exit(2);
  }

  /* ---------------------------------------------------------------- */
  /* 1. Catálogo (sin token)                                           */
  /* ---------------------------------------------------------------- */

  section('1. Catálogo: aeropuertos, promociones y destinos');

  final airports = await request(client, baseUrl, 'GET', ApiEndpoints.airports);
  check('GET /airports responde 200', airports.status == 200,
      'status=${airports.status} body=${airports.raw}');
  check('GET /airports envuelve en {success,data}',
      airports.body['success'] == true && airports.body['data'] is List);
  final airportList = (airports.body['data'] as List? ?? const [])
      .whereType<Map<String, dynamic>>()
      .toList();
  check('GET /airports trae al menos 5 aeropuertos', airportList.length >= 5,
      'total=${airportList.length}');
  var airportsParsed = 0;
  for (final item in airportList) {
    try {
      AirportModel.fromJson(item);
      airportsParsed++;
    } catch (_) {}
  }
  check(
      'AirportModel.fromJson acepta TODOS los aeropuertos',
      airportsParsed == airportList.length,
      '$airportsParsed/${airportList.length}');

  final promotions =
      await request(client, baseUrl, 'GET', ApiEndpoints.promotions);
  check(
      'GET /promotions responde 200', promotions.status == 200, promotions.raw);
  final promoList = (promotions.body['data'] as List? ?? const [])
      .whereType<Map<String, dynamic>>()
      .toList();
  check(
    'GET /promotions trae al menos 3 promociones con title/subtitle/discountLabel',
    promoList.length >= 3 &&
        promoList.every((p) =>
            p['title'] is String &&
            p['subtitle'] is String &&
            p['discountLabel'] is String),
    'total=${promoList.length}',
  );

  final destinations =
      await request(client, baseUrl, 'GET', ApiEndpoints.destinations);
  check('GET /destinations responde 200', destinations.status == 200,
      destinations.raw);
  final destinationList = (destinations.body['data'] as List? ?? const [])
      .whereType<Map<String, dynamic>>()
      .toList();
  check('GET /destinations trae al menos 3 destinos',
      destinationList.length >= 3, 'total=${destinationList.length}');

  /* ---------------------------------------------------------------- */
  /* 2. Autenticación                                                  */
  /* ---------------------------------------------------------------- */

  section('2. Autenticación');

  final login =
      await request(client, baseUrl, 'POST', ApiEndpoints.login, body: {
    'email': email,
    'password': password,
  });
  check('POST /auth/login responde 200', login.status == 200, login.raw);
  final loginData = login.body['data'];
  final token = loginData is Map<String, dynamic> ? loginData['token'] : null;
  check('POST /auth/login devuelve data.token',
      token is String && token.isNotEmpty);
  var demoUserOk = false;
  if (loginData is Map<String, dynamic> &&
      loginData['user'] is Map<String, dynamic>) {
    try {
      final u = UserModel.fromJson(loginData['user'] as Map<String, dynamic>);
      demoUserOk = u.id.isNotEmpty && u.email == email;
    } catch (_) {}
  }
  check('UserModel.fromJson acepta data.user', demoUserOk);
  final authToken = token is String ? token : '';

  final wrongLogin =
      await request(client, baseUrl, 'POST', ApiEndpoints.login, body: {
    'email': email,
    'password': 'clave-mal-incorrecta',
  });
  check(
    'POST /auth/login con contraseña errónea responde 401 con success=false',
    wrongLogin.status == 401 &&
        wrongLogin.body['success'] == false &&
        wrongLogin.body['message'] is String,
    'status=${wrongLogin.status} body=${wrongLogin.raw}',
  );

  final uniqueEmail =
      'verify_${DateTime.now().millisecondsSinceEpoch}@royalairlines.com';
  final register =
      await request(client, baseUrl, 'POST', ApiEndpoints.register, body: {
    'fullName': 'Usuario Verificación',
    'email': uniqueEmail,
    'password': 'Verificacion2026!',
  });
  check('POST /auth/register responde 201', register.status == 201,
      'status=${register.status} body=${register.raw}');
  final regData = register.body['data'];
  check(
    'POST /auth/register devuelve data.token y data.user',
    regData is Map<String, dynamic> &&
        regData['token'] is String &&
        regData['user'] is Map<String, dynamic>,
    register.raw,
  );

  final duplicate =
      await request(client, baseUrl, 'POST', ApiEndpoints.register, body: {
    'fullName': 'Usuario Repetido',
    'email': uniqueEmail,
    'password': 'Verificacion2026!',
  });
  check(
      'POST /auth/register rechaza correo duplicado',
      duplicate.status >= 400 && duplicate.body['success'] == false,
      'status=${duplicate.status}');

  final me = await request(client, baseUrl, 'GET', ApiEndpoints.profile,
      token: authToken);
  check('GET /auth/me responde 200 con token', me.status == 200,
      'status=${me.status} body=${me.raw}');
  var meOk = false;
  if (me.body['data'] is Map<String, dynamic> &&
      (me.body['data'] as Map)['user'] is Map<String, dynamic>) {
    try {
      UserModel.fromJson(
          (me.body['data'] as Map)['user'] as Map<String, dynamic>);
      meOk = true;
    } catch (_) {}
  }
  check('GET /auth/me devuelve data.user parseable', meOk, me.raw);

  final update = await request(
    client,
    baseUrl,
    'PUT',
    ApiEndpoints.profile,
    token: authToken,
    body: {'fullName': 'Alejandro Torres', 'email': email},
  );
  check('PUT /auth/me responde 200', update.status == 200,
      'status=${update.status} body=${update.raw}');
  var updateOk = false;
  if (update.body['data'] is Map<String, dynamic> &&
      (update.body['data'] as Map)['user'] is Map<String, dynamic>) {
    try {
      final updated = UserModel.fromJson(
          (update.body['data'] as Map)['user'] as Map<String, dynamic>);
      updateOk = updated.fullName == 'Alejandro Torres';
    } catch (_) {}
  }
  check('PUT /auth/me devuelve data.user con el valor actualizado', updateOk,
      update.raw);

  final changePw = await request(
    client,
    baseUrl,
    'POST',
    ApiEndpoints.changePassword,
    token: authToken,
    body: {'currentPassword': password, 'newPassword': password},
  );
  check('POST /auth/change-password responde 200', changePw.status == 200,
      'status=${changePw.status} body=${changePw.raw}');

  final noToken =
      await request(client, baseUrl, 'GET', ApiEndpoints.reservations);
  check(
    'GET /reservations sin token responde 401 con success=false',
    noToken.status == 401 && noToken.body['success'] == false,
    'status=${noToken.status} body=${noToken.raw}',
  );

  // --- Login social (Google/Apple) --------------------------------
  // Construye un JWT con la MISMA forma que emiten los proveedores
  // (header.payload.firma). El backend real verifica la firma con las
  // llaves públicas; el mock decodifica el payload como se documenta.
  String fakeJwt(Map<String, Object> claims) {
    String part(Object value) =>
        base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
    final header = part({'alg': 'RS256', 'typ': 'JWT'});
    final payload = part(claims);
    return '$header.$payload.fake-signature';
  }

  final googleJwt = fakeJwt({
    'sub': 'google-e2e-001',
    'email': 'e2e.google@royalairlines.com',
    'name': 'E2E Google',
  });
  final googleLogin = await request(
    client,
    baseUrl,
    'POST',
    ApiEndpoints.authGoogle,
    body: {'identityToken': googleJwt},
  );
  check(
    'POST /auth/google responde 200 con data.token y data.user',
    googleLogin.status == 200 &&
        (googleLogin.body['data']?['token'] as String?)?.isNotEmpty == true &&
        googleLogin.body['data']?['user'] is Map<String, dynamic>,
    'status=${googleLogin.status} body=${googleLogin.raw}',
  );
  final googleUserId =
      (googleLogin.body['data']?['user'] as Map<String, dynamic>?)?['id'];

  final googleAgain = await request(
    client,
    baseUrl,
    'POST',
    ApiEndpoints.authGoogle,
    body: {'identityToken': googleJwt},
  );
  check(
    'POST /auth/google con el mismo token reutiliza el usuario (find-or-create)',
    googleAgain.status == 200 &&
        (googleAgain.body['data']?['user'] as Map<String, dynamic>?)?['id'] ==
            googleUserId,
    'status=${googleAgain.status} body=${googleAgain.raw}',
  );

  final googleBad = await request(
    client,
    baseUrl,
    'POST',
    ApiEndpoints.authGoogle,
    body: {'identityToken': 'esto-no-es-un-jwt'},
  );
  check(
    'POST /auth/google rechaza un token que no es JWT',
    googleBad.status >= 400 && googleBad.body['success'] == false,
    'status=${googleBad.status} body=${googleBad.raw}',
  );

  final appleLogin = await request(
    client,
    baseUrl,
    'POST',
    ApiEndpoints.authApple,
    body: {
      'identityToken': fakeJwt({
        'sub': 'apple-e2e-001',
        'email': 'e2e.apple@royalairlines.com',
      }),
      'fullName': 'E2E Apple',
    },
  );
  var appleUserOk = false;
  try {
    final data = appleLogin.body['data'];
    appleUserOk = appleLogin.status == 200 &&
        UserModel.fromJson(data['user'] as Map<String, dynamic>).email ==
            'e2e.apple@royalairlines.com';
  } catch (_) {}
  check(
    'POST /auth/apple responde 200 y UserModel.fromJson acepta el usuario',
    appleUserOk,
    'status=${appleLogin.status} body=${appleLogin.raw}',
  );

  final appleNoToken = await request(
    client,
    baseUrl,
    'POST',
    ApiEndpoints.authApple,
    body: {'identityToken': ''},
  );
  check(
    'POST /auth/apple sin identityToken responde 400',
    appleNoToken.status == 400 && appleNoToken.body['success'] == false,
    'status=${appleNoToken.status} body=${appleNoToken.raw}',
  );

  /* ---------------------------------------------------------------- */
  /* 3. Búsqueda de vuelos                                             */
  /* ---------------------------------------------------------------- */

  section('3. Búsqueda de vuelos');

  final searchDate = '2026-11-15';
  final search = await request(
    client,
    baseUrl,
    'GET',
    '${ApiEndpoints.flightsSearch}?origin=BOG&destination=MDE&departureDate=$searchDate&returnDate=2026-11-20&passengers=2',
  );
  check('GET /flights/search responde 200', search.status == 200,
      'status=${search.status} body=${search.raw}');
  final flightList = (search.body['data'] as List? ?? const [])
      .whereType<Map<String, dynamic>>()
      .toList();
  check('GET /flights/search trae 6 vuelos', flightList.length == 6,
      'total=${flightList.length}');

  var flightsParsed = 0;
  String? firstFlightId;
  for (final item in flightList) {
    try {
      final flight = FlightModel.fromJson(item);
      if (flight.origin.code == 'BOG' && flight.destination.code == 'MDE')
        flightsParsed++;
      firstFlightId ??= flight.id;
    } catch (_) {}
  }
  check(
    'FlightModel.fromJson acepta TODOS los vuelos (misma forma que FlightService)',
    flightsParsed == flightList.length,
    '$flightsParsed/${flightList.length}',
  );

  final validClasses = {'economy', 'premiumEconomy', 'business', 'first'};
  final badClasses = <String>{};
  var fareCount = 0;
  for (final item in flightList) {
    final fares =
        (item['fares'] as List? ?? const []).whereType<Map<String, dynamic>>();
    for (final fare in fares) {
      fareCount++;
      final tc = fare['travelClass'];
      if (tc is! String || !validClasses.contains(tc)) badClasses.add('$tc');
    }
  }
  check(
    'travelClass usa el nombre exacto del enum (requisito de FareModel.fromJson)',
    badClasses.isEmpty,
    'valores inválidos: $badClasses',
  );
  check(
      'Cada vuelo trae 4 tarifas',
      flightList.isNotEmpty &&
          flightList
              .every((f) => ((f['fares'] as List?) ?? const []).length == 4),
      'total tarifas=$fareCount');

  var fareFieldsOk = true;
  for (final item in flightList) {
    for (final fare in (item['fares'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()) {
      if (fare['tierName'] is! String ||
          fare['price'] is! num ||
          fare['seatsAvailable'] is! int ||
          fare['benefits'] is! List) {
        fareFieldsOk = false;
      }
    }
    if (item['stops'] is! int ||
        item['departureTime'] is! String ||
        item['arrivalTime'] is! String) {
      fareFieldsOk = false;
    }
  }
  check('Campos de tarifa y vuelo con los tipos exactos (int/String/List)',
      fareFieldsOk);

  if (firstFlightId != null) {
    final detail = await request(client, baseUrl, 'GET',
        '${ApiEndpoints.flightDetail.replaceAll('{flightId}', Uri.encodeComponent(firstFlightId))}');
    check(
        'GET /flights/{flightId} responde 200 con el mismo id',
        detail.status == 200 &&
            detail.body['data'] is Map<String, dynamic> &&
            (detail.body['data'] as Map)['id'] == firstFlightId,
        'status=${detail.status} body=${detail.raw}');
  } else {
    check('GET /flights/{flightId} responde 200 con el mismo id', false,
        'no había vuelo para probar');
  }

  /* ---------------------------------------------------------------- */
  /* 4. Flujo de reserva completo                                      */
  /* ---------------------------------------------------------------- */

  section('4. Flujo de reserva (bookings -> payments)');

  final booking = await request(
    client,
    baseUrl,
    'POST',
    ApiEndpoints.bookings,
    token: authToken,
    body: {
      'flightId': firstFlightId,
      'passengers': [
        {
          'fullName': 'Pasajero de Prueba',
          'documentNumber': '12345678',
          // Formato del contrato: yyyy-MM-dd (sin hora).
          'birthDate': '1995-06-15',
        },
      ],
      'fareType': 'economy',
      'seats': ['12A'],
      'extras': {
        'selectedSeats': [
          {'seatCode': '12A', 'category': 'estandar', 'price': 46000},
        ],
        'baggage': {'option': 'included', 'price': 0},
        'services': <Map<String, Object>>[],
      },
    },
  );
  check('POST /bookings responde 201', booking.status == 201,
      'status=${booking.status} body=${booking.raw}');
  final bookingData = booking.body['data'];
  final bookingId =
      bookingData is Map<String, dynamic> ? bookingData['bookingId'] : null;
  check('POST /bookings devuelve data.bookingId',
      bookingId is String && bookingId.isNotEmpty, booking.raw);
  check(
    'POST /bookings devuelve status=pending_payment y totalPrice',
    bookingData is Map<String, dynamic> &&
        bookingData['status'] == 'pending_payment' &&
        bookingData['totalPrice'] is num,
    booking.raw,
  );
  final bookedTotal = bookingData is Map<String, dynamic> &&
          bookingData['totalPrice'] is num
      ? (bookingData['totalPrice'] as num).toDouble()
      : null;

  final payment = await request(
    client,
    baseUrl,
    'POST',
    ApiEndpoints.payments,
    token: authToken,
    body: {
      'bookingId': bookingId,
      'paymentMethod': 'card',
      'cardHolderName': 'Pasajero de Prueba',
      'cardLastFour': '4242',
      'expiry': '12/29',
      // El amount DEBE ser igual al totalPrice devuelto por /bookings.
      'amount': bookedTotal ?? 0,
      'currency': 'COP',
    },
  );
  check('POST /payments/confirm responde 200', payment.status == 200,
      'status=${payment.status} body=${payment.raw}');
  final paymentData = payment.body['data'];
  final reservationId =
      paymentData is Map<String, dynamic> ? paymentData['reservationId'] : null;
  final confirmationCode = paymentData is Map<String, dynamic>
      ? paymentData['confirmationCode']
      : null;
  check(
    'POST /payments/confirm devuelve status=approved, reservationId y confirmationCode',
    paymentData is Map<String, dynamic> &&
        paymentData['status'] == 'approved' &&
        reservationId is String &&
        reservationId.isNotEmpty &&
        confirmationCode is String &&
        confirmationCode.isNotEmpty,
    payment.raw,
  );

  final repeatPay = await request(
    client,
    baseUrl,
    'POST',
    ApiEndpoints.payments,
    token: authToken,
    body: {'bookingId': bookingId, 'amount': 1000},
  );
  check(
      'POST /payments/confirm rechaza un booking ya pagado',
      repeatPay.status >= 400 && repeatPay.body['success'] == false,
      'status=${repeatPay.status}');

  /* ---------------------------------------------------------------- */
  /* 5. Historial de reservas                                          */
  /* ---------------------------------------------------------------- */

  section('5. Historial de reservas');

  final list = await request(client, baseUrl, 'GET', ApiEndpoints.reservations,
      token: authToken);
  check('GET /reservations responde 200 con token', list.status == 200,
      'status=${list.status} body=${list.raw}');
  final reservationList = (list.body['data'] as List? ?? const [])
      .whereType<Map<String, dynamic>>()
      .toList();
  check('GET /reservations incluye las 2 semillas + la recién creada',
      reservationList.length >= 3, 'total=${reservationList.length}');
  check(
    'GET /reservations no expone el campo interno userId',
    reservationList.every((r) => !r.containsKey('userId')),
  );

  var reservationsParsed = 0;
  for (final item in reservationList) {
    try {
      ReservationModel.fromJson(item);
      reservationsParsed++;
    } catch (_) {}
  }
  check(
    'ReservationModel.fromJson acepta TODAS las reservas (misma forma que ReservationsStorage)',
    reservationsParsed == reservationList.length,
    '$reservationsParsed/${reservationList.length}',
  );

  var serviceShapeOk = true;
  for (final item in reservationList) {
    final flight = item['flight'];
    // FlightModel.fromJson (compartido por FlightService y
    // ReservationService) exige flight.fares (plural). El fare singular
    // es la tarifa elegida y vive a nivel reserva.
    if (flight is! Map<String, dynamic> ||
        flight['fares'] is! List ||
        item['fare'] is! Map<String, dynamic> ||
        item['payment'] is! Map<String, dynamic> ||
        (item['payment'] as Map)['maskedCardNumber'] is! String) {
      serviceShapeOk = false;
    }
  }
  check(
    'flight.fares / fare / payment.maskedCardNumber presentes (requisito de los parsers)',
    serviceShapeOk,
  );

  if (reservationId is String && reservationId.isNotEmpty) {
    final detail = await request(
      client,
      baseUrl,
      'GET',
      '${ApiEndpoints.reservationDetail.replaceAll('{reservationId}', Uri.encodeComponent(reservationId))}',
      token: authToken,
    );
    var detailOk =
        detail.status == 200 && detail.body['data'] is Map<String, dynamic>;
    if (detailOk) {
      try {
        ReservationModel.fromJson(detail.body['data'] as Map<String, dynamic>);
      } catch (_) {
        detailOk = false;
      }
    }
    check('GET /reservations/{reservationId} responde con reserva parseable',
        detailOk, 'status=${detail.status} body=${detail.raw}');
  } else {
    check('GET /reservations/{reservationId} responde con reserva parseable',
        false, 'no había reserva creada');
  }

  final notFound = await request(
    client,
    baseUrl,
    'GET',
    '${ApiEndpoints.reservationDetail.replaceAll('{reservationId}', 'RSV_NO_EXISTE')}',
    token: authToken,
  );
  check(
    'GET /reservations/{id} inexistente responde 404 con success=false',
    notFound.status == 404 &&
        notFound.body['success'] == false &&
        notFound.body['message'] is String,
    'status=${notFound.status} body=${notFound.raw}',
  );

  /* ---------------------------------------------------------------- */
  /* 6. Insights de comunidad                                          */
  /* ---------------------------------------------------------------- */

  section('6. Minería de datos: insights de comunidad');

  final insightsRes = await request(
      client, baseUrl, 'GET', ApiEndpoints.communityInsights,
      token: authToken);
  check(
      'GET /insights/community responde 200 con token',
      insightsRes.status == 200,
      'status=${insightsRes.status} body=${insightsRes.raw}');
  CommunityInsights? insights;
  if (insightsRes.body['data'] is Map<String, dynamic>) {
    insights = CommunityInsights.fromJson(
        insightsRes.body['data'] as Map<String, dynamic>);
  }
  check('CommunityInsights.fromJson acepta la respuesta', insights != null,
      insightsRes.raw);
  check(
    'Campos con valores coherentes (promedio > 0, percentil en (0,1], ciudad no vacía)',
    insights != null &&
        insights.averageTripsPerUser > 0 &&
        insights.tripsPercentile > 0 &&
        insights.tripsPercentile <= 1 &&
        insights.trendingDestinationCity.isNotEmpty,
    insights == null
        ? ''
        : 'avg=${insights.averageTripsPerUser} p=${insights.tripsPercentile} city=${insights.trendingDestinationCity}',
  );

  /* ---------------------------------------------------------------- */
  /* 7. Formato de error                                               */
  /* ---------------------------------------------------------------- */

  section('7. Formato de error del contrato');

  final missing = await request(
      client, baseUrl, 'GET', '${ApiEndpoints.flightsSearch}?origin=BOG');
  check(
    'Error usa el envoltorio {success:false, message}',
    missing.status >= 400 &&
        missing.body['success'] == false &&
        missing.body['message'] is String,
    'status=${missing.status} body=${missing.raw}',
  );

  final unknown = await request(client, baseUrl, 'GET', '/no-existe');
  check(
    'Ruta desconocida responde 404 con envoltorio de error',
    unknown.status == 404 && unknown.body['success'] == false,
    'status=${unknown.status} body=${unknown.raw}',
  );

  /* ---------------------------------------------------------------- */

  client.close(force: true);

  stdout.writeln('\n------------------------------------------------------');
  stdout.writeln('Resultado: $_passed OK, $_failed FALLO(S)');
  stdout.writeln('------------------------------------------------------');

  if (_failed > 0) exit(1);
  exit(0);
}
