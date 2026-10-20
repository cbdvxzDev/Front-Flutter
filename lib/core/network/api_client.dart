import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:royal_airlines/core/config/app_config.dart';
import 'package:royal_airlines/services/session_storage.dart';

/// ApiClient
/// ---------
/// Cliente base para todas las llamadas al backend real (Spring Boot).
/// Mantiene un único punto de entrada para endpoints, parsing y manejo
/// de errores, de modo que la UI y los servicios no tengan lógica de
/// red mezclada.
///
/// Toda petición (GET/POST/PUT) pasa por [_send], que aplica un timeout
/// y traduce errores de bajo nivel (sin internet, DNS, conexión
/// rechazada, timeout) a un [ApiException] con un mensaje que la UI
/// puede mostrar directamente, en vez de dejar que la excepción cruda
/// (`SocketException`, `TimeoutException`, etc.) llegue sin envolver
/// hasta la pantalla.
class ApiClient {
  ApiClient({String? baseUrl, http.Client? client})
      : _baseUrl =
            (baseUrl ?? AppConfig.baseUrl).replaceAll(RegExp(r'/+$'), ''),
        _providedClient = client;

  final String _baseUrl;

  /// Cliente HTTP inyectable (los tests usan un cliente simulado). Se
  /// crea perezosamente en la primera petición para no tocar la red al
  /// solo construir el objeto.
  final http.Client? _providedClient;

  /// Cliente compartido por TODAS las instancias de ApiClient: cada
  /// servicio crea su propio ApiClient (algunos por interacción de la
  /// UI), y un `http.Client` nuevo por llamada dejaría sockets sin
  /// cerrar. Uno solo reutiliza el pool de conexiones de principio a
  /// fin de la sesión. Los tests inyectan su propio cliente y no lo
  /// usan.
  static final http.Client _sharedClient = http.Client();

  late final http.Client _http = _providedClient ?? _sharedClient;

  static const Duration _timeout = Duration(seconds: 12);

  Uri _uri(String path, [Map<String, String>? queryParameters]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$_baseUrl$normalizedPath');
    if (queryParameters == null || queryParameters.isEmpty) {
      return uri;
    }
    return uri.replace(queryParameters: queryParameters);
  }

  Future<Map<String, String>> _defaultHeaders({
    Map<String, String>? headers,
  }) async {
    final token = await SessionStorage().loadToken();
    return <String, String>{
      'Content-Type': 'application/json; charset=utf-8',
      'Accept': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      ...?headers,
    };
  }

  /// Ejecuta [request] con timeout y traduce cualquier error de red de
  /// bajo nivel a [ApiException], para que quien llame (controllers)
  /// solo tenga que capturar un único tipo de excepción conocido.
  Future<http.Response> _send(Future<http.Response> Function() request) async {
    try {
      return await request().timeout(_timeout);
    } on TimeoutException {
      throw const ApiException(
        'El servidor tardó demasiado en responder. Intenta de nuevo.',
      );
    } on SocketException {
      throw const ApiException(
        'No hay conexión a internet. Verifica tu red e intenta de nuevo.',
      );
    } on HttpException {
      throw const ApiException(
        'No se pudo conectar con el servidor. Intenta más tarde.',
      );
    } on http.ClientException {
      throw const ApiException(
        'No se pudo conectar con el servidor. Intenta más tarde.',
      );
    } on ApiException {
      rethrow;
    } catch (error) {
      throw ApiException('Ocurrió un error inesperado: $error');
    }
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? queryParameters,
    Map<String, String>? headers,
  }) async {
    final response = await _send(() async => _http.get(
          _uri(path, queryParameters),
          headers: await _defaultHeaders(headers: headers),
        ));
    return _decodeResponse(response, path: path, method: 'GET');
  }

  Future<Map<String, dynamic>> post(
    String path, {
    required Map<String, dynamic> body,
    Map<String, String>? headers,
  }) async {
    final response = await _send(() async => _http.post(
          _uri(path),
          headers: await _defaultHeaders(headers: headers),
          body: jsonEncode(body),
        ));
    return _decodeResponse(response, path: path, method: 'POST');
  }

  Future<Map<String, dynamic>> put(
    String path, {
    required Map<String, dynamic> body,
    Map<String, String>? headers,
  }) async {
    final response = await _send(() async => _http.put(
          _uri(path),
          headers: await _defaultHeaders(headers: headers),
          body: jsonEncode(body),
        ));
    return _decodeResponse(response, path: path, method: 'PUT');
  }

  Map<String, dynamic> _decodeResponse(
    http.Response response, {
    required String path,
    required String method,
  }) {
    if (response.body.isEmpty) {
      return {'success': true, 'method': method, 'path': path, 'data': null};
    }

    late final dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      // Página HTML de error de Spring/proxy, 502/503 con body raro...
      // se conserva el statusCode para que quien dependa de 401 (p. ej.
      // tryRestoreSession limpiando la sesión) siga pudiendo decidir.
      throw ApiException(
        'La respuesta del backend no tiene formato JSON válido',
        statusCode: response.statusCode,
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        'La respuesta del backend no tiene formato JSON válido',
        statusCode: response.statusCode,
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      // El mensaje del backend se acepta SOLO si es string: si un día
      // Spring Boot responde con un objeto/number en `message`, esto no
      // debe explotar con un TypeError dentro del cliente.
      final rawMessage = decoded['message'];
      final errorMessage = rawMessage is String && rawMessage.isNotEmpty
          ? rawMessage
          : 'Error inesperado del servidor';
      throw ApiException(errorMessage, statusCode: response.statusCode);
    }

    // Aunque el HTTP sea 2xx, el backend puede marcar la operación como
    // fallida con `success: false` (p. ej. 200 en login con credenciales
    // inválidas). Ese caso también debe tratarse como error.
    final success = decoded['success'];
    if (success is bool && !success) {
      final rawMessage = decoded['message'];
      final errorMessage = rawMessage is String && rawMessage.isNotEmpty
          ? rawMessage
          : 'El backend reportó la operación como fallida';
      throw ApiException(errorMessage, statusCode: response.statusCode);
    }

    return decoded;
  }
}

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => 'ApiException: $message';
}
