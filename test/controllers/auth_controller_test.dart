import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:royal_airlines/core/network/api_client.dart';
import 'package:royal_airlines/features/auth/controller/auth_controller.dart';
import 'package:royal_airlines/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pruebas de [AuthController] contra un backend simulado con
/// [MockClient] de `package:http/testing.dart`. La app ya no tiene
/// modo mock interno: estos tests validan que AuthService sepa
/// hablar con la API real (mismas URLs y JSON que
/// `docs/api-contract.md`) sin depender de red.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // flutter_secure_storage usa un MethodChannel nativo que no existe
  // en el entorno de test; se simula en memoria para que
  // SessionStorage pueda guardar/leer el token durante los tests.
  final secureStorageValues = <String, String>{};
  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (call) async {
    switch (call.method) {
      case 'write':
        final args = call.arguments as Map;
        secureStorageValues[args['key'] as String] = args['value'] as String;
        return null;
      case 'read':
        final args = call.arguments as Map;
        return secureStorageValues[args['key'] as String];
      case 'delete':
        final args = call.arguments as Map;
        secureStorageValues.remove(args['key'] as String);
        return null;
      case 'deleteAll':
        secureStorageValues.clear();
        return null;
      case 'readAll':
        return secureStorageValues;
      case 'containsKey':
        final args = call.arguments as Map;
        return secureStorageValues.containsKey(args['key'] as String);
      default:
        return null;
    }
  });

  setUp(() {
    // Cada test arranca con SharedPreferences y secure storage
    // vacíos, para que una sesión guardada en un test no contamine a
    // los demás.
    SharedPreferences.setMockInitialValues({});
    secureStorageValues.clear();
  });

  const demoEmail = 'demo@royalairlines.com';
  const demoPassword = 'Demo2026!';

  Map<String, dynamic> userJson({String email = demoEmail}) => {
        'id': 'usr_001',
        'fullName': 'Alejandro Torres',
        'email': email,
      };

  http.Response successAuthResponse({String email = demoEmail}) =>
      http.Response(
        jsonEncode({
          'success': true,
          'message': 'Operation completed',
          'data': {
            'token': 'jwt-token-de-ejemplo',
            'user': userJson(email: email),
          },
        }),
        200,
        headers: {'content-type': 'application/json'},
      );

  /// Backend simulado con el mismo contrato real: login/registro
  /// devuelven token + usuario, `/auth/me` devuelve el usuario, y
  /// cualquier otra combinación responde 401 como haría Spring Boot
  /// con credenciales inválidas.
  MockClient backendClient() => MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'POST' && path.endsWith('/auth/login')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          if (body['password'] == demoPassword) {
            return successAuthResponse(email: body['email'] as String);
          }
          return http.Response(
            jsonEncode({
              'success': false,
              'message': 'Correo o contraseña incorrectos',
            }),
            401,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.method == 'POST' && path.endsWith('/auth/register')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          if ((body['email'] as String).startsWith('repetido')) {
            return http.Response(
              jsonEncode({
                'success': false,
                'message': 'Ese correo ya está registrado',
              }),
              409,
              headers: {'content-type': 'application/json'},
            );
          }
          return successAuthResponse(email: body['email'] as String);
        }
        if (request.method == 'GET' && path.endsWith('/auth/me')) {
          final auth = request.headers['Authorization'];
          if (auth == null || !auth.startsWith('Bearer ')) {
            return http.Response(
              jsonEncode({'success': false, 'message': 'Token requerido'}),
              401,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'message': 'Operation completed',
              'data': {'user': userJson()},
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(
          jsonEncode({'success': false, 'message': 'No encontrado'}),
          404,
          headers: {'content-type': 'application/json'},
        );
      });

  AuthController buildController() => AuthController(
        authService: AuthService(
          apiClient: ApiClient(
            baseUrl: 'http://localhost:8080/v1',
            client: backendClient(),
          ),
        ),
      );

  group('AuthController - login', () {
    test('login con credenciales válidas deja status success', () async {
      final controller = buildController();
      await controller.login(email: demoEmail, password: demoPassword);

      expect(controller.status, AuthStatus.success);
      expect(controller.isAuthenticated, isTrue);
      expect(controller.currentUser?.email, demoEmail);
    });

    test('login con credenciales inválidas deja status error', () async {
      final controller = buildController();
      await controller.login(
        email: demoEmail,
        password: 'contraseña-incorrecta',
      );

      expect(controller.status, AuthStatus.error);
      expect(controller.errorMessage, 'Correo o contraseña incorrectos');
      expect(controller.isAuthenticated, isFalse);
    });
  });

  group('AuthController - registro', () {
    test('un usuario nuevo se registra correctamente', () async {
      final controller = buildController();
      await controller.register(
        fullName: 'Pasajero Nuevo',
        email: 'nuevo@test.com',
        password: demoPassword,
      );

      expect(controller.registerStatus, AuthStatus.success);
      expect(controller.currentUser?.email, 'nuevo@test.com');
    });

    test('registrar un correo ya tomado deja el error del backend', () async {
      final controller = buildController();
      await controller.register(
        fullName: 'Segundo',
        email: 'repetido@test.com',
        password: demoPassword,
      );

      expect(controller.registerStatus, AuthStatus.error);
      expect(controller.registerErrorMessage, 'Ese correo ya está registrado');
    });
  });

  group('AuthController - sesión', () {
    test('logout limpia el usuario actual y el status', () async {
      final controller = buildController();
      await controller.login(email: demoEmail, password: demoPassword);
      expect(controller.isAuthenticated, isTrue);

      await controller.logout();

      expect(controller.isAuthenticated, isFalse);
      expect(controller.currentUser, isNull);
      expect(controller.status, AuthStatus.idle);
    });

    test('tryRestoreSession recupera la sesión guardada tras login', () async {
      final controller = buildController();
      await controller.login(email: demoEmail, password: demoPassword);

      // Simula "reabrir la app": un controller nuevo debe recuperar
      // la sesión guardada y validarla contra GET /auth/me.
      final restoredController = buildController();
      expect(restoredController.isAuthenticated, isFalse);
      await restoredController.tryRestoreSession();

      expect(restoredController.isAuthenticated, isTrue);
      expect(restoredController.currentUser?.email, demoEmail);
    });

    test('tryRestoreSession no recupera una sesión ya expirada', () async {
      final controller = buildController();
      await controller.login(email: demoEmail, password: demoPassword);
      expect(controller.isAuthenticated, isTrue);

      // Simula que la sesión se guardó hace más tiempo del permitido
      // (SessionStorage.sessionDuration), como si el usuario hubiera
      // dejado la app instalada sin abrirla por semanas.
      final prefs = await SharedPreferences.getInstance();
      final longAgo = DateTime.now().subtract(const Duration(days: 30));
      await prefs.setString(
        'session_login_at',
        longAgo.toIso8601String(),
      );

      final restoredController = buildController();
      await restoredController.tryRestoreSession();

      expect(restoredController.isAuthenticated, isFalse);
      expect(restoredController.currentUser, isNull);
    });

    test('tryRestoreSession conserva la sesión local si el backend está caído',
        () async {
      final controller = AuthController(
        authService: AuthService(
          apiClient: ApiClient(
            baseUrl: 'http://localhost:8080/v1',
            // El backend no responde: simula caída total del servidor.
            client: MockClient(
              (_) async => throw http.ClientException('sin conexión'),
            ),
          ),
        ),
      );
      await controller.login(email: demoEmail, password: demoPassword);
      // El login también falla con el backend caído...
      expect(controller.isAuthenticated, isFalse);

      // ...pero si ya había una sesión guardada de antes, reabrir la
      // app no debe echar al usuario por una falla del servidor.
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('session_user_id', 'usr_001');
      await prefs.setString('session_user_fullName', 'Alejandro Torres');
      await prefs.setString('session_user_email', demoEmail);
      await prefs.setString(
        'session_login_at',
        DateTime.now().toIso8601String(),
      );

      final restoredController = AuthController(
        authService: AuthService(
          apiClient: ApiClient(
            baseUrl: 'http://localhost:8080/v1',
            client: MockClient(
              (_) async => throw http.ClientException('sin conexión'),
            ),
          ),
        ),
      );
      await restoredController.tryRestoreSession();

      expect(restoredController.isAuthenticated, isTrue);
      expect(restoredController.currentUser?.email, demoEmail);
    });
  });
}
