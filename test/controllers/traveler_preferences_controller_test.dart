import 'package:flutter_test/flutter_test.dart';
import 'package:royal_airlines/features/traveler_profile/controller/traveler_preferences_controller.dart';
import 'package:royal_airlines/features/traveler_profile/repository/traveler_preferences_storage.dart';
import 'package:royal_airlines/models/traveler_preferences_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pruebas de [TravelerPreferencesController] y [TravelerPreferencesStorage]
/// en modo local (SharedPreferences en memoria), validando persistencia
/// por usuario, aislamiento entre cuentas y tolerancia a datos corruptos.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // Cada test arranca con preferencias vacías en disco.
    SharedPreferences.setMockInitialValues({});
  });

  TravelerPreferencesModel validPreferences() => const TravelerPreferencesModel(
        interests: [TravelInterest.naturaleza, TravelInterest.cultura],
        budgetMin: 800000,
        budgetMax: 2500000,
        preferredMonths: [6, 7],
        style: TravelStyle.equilibrado,
      );

  group('TravelerPreferencesController - carga inicial', () {
    test('un usuario sin datos guardados arranca vacío', () async {
      final controller = TravelerPreferencesController(userId: 'usr_001');
      await Future.delayed(Duration.zero);

      expect(controller.isActive, isTrue);
      expect(controller.hasPreferences, isFalse);
      expect(controller.completionPercentage, 0);
      expect(controller.status, TravelerPreferencesStatus.success);
    });

    test('sin userId el controller queda inactivo (invitado)', () {
      final controller = TravelerPreferencesController(userId: '');

      expect(controller.isActive, isFalse);
      expect(controller.hasPreferences, isFalse);
    });
  });

  group('TravelerPreferencesController - guardado', () {
    test('guardar preferencias válidas las persiste y las expone', () async {
      final controller = TravelerPreferencesController(userId: 'usr_001');
      await Future.delayed(Duration.zero);

      final saved = await controller.save(validPreferences());

      expect(saved, isTrue);
      expect(controller.status, TravelerPreferencesStatus.success);
      expect(controller.hasPreferences, isTrue);
      expect(controller.preferences.interests,
          containsAll([TravelInterest.naturaleza, TravelInterest.cultura]));
    });

    test('guardar un modelo inválido NO persiste ni limpia el error', () async {
      final controller = TravelerPreferencesController(userId: 'usr_001');
      await Future.delayed(Duration.zero);

      const invalid = TravelerPreferencesModel(
        interests: [],
        budgetMin: 0,
        budgetMax: 100000,
      );
      final saved = await controller.save(invalid);

      expect(saved, isFalse);
      expect(controller.status, TravelerPreferencesStatus.error);
      expect(controller.errorMessage, isNotNull);
      expect(controller.hasPreferences, isFalse);

      // Nada inválido llegó al disco.
      final reloaded = await TravelerPreferencesStorage().load('usr_001');
      expect(reloaded.hasPreferences, isFalse);
    });

    test('guardar con presupuesto invertido es rechazado', () async {
      final controller = TravelerPreferencesController(userId: 'usr_001');
      await Future.delayed(Duration.zero);

      const inverted = TravelerPreferencesModel(
        interests: [TravelInterest.playa],
        budgetMin: 900000,
        budgetMax: 100000,
      );
      final saved = await controller.save(inverted);

      expect(saved, isFalse);
      expect(controller.errorMessage,
          'El presupuesto máximo debe ser mayor o igual al mínimo.');
    });
  });

  group('TravelerPreferencesController - persistencia por usuario', () {
    test('un controller nuevo recarga lo guardado por el anterior', () async {
      final first = TravelerPreferencesController(userId: 'usr_001');
      await Future.delayed(Duration.zero);
      await first.save(validPreferences());

      // Simula reabrir la app.
      final restored = TravelerPreferencesController(userId: 'usr_001');
      await Future.delayed(Duration.zero);

      expect(restored.hasPreferences, isTrue);
      expect(restored.preferences.budgetMax, 2500000);
      expect(restored.preferences.preferredMonths, [6, 7]);
    });

    test('las preferencias de una cuenta no se ven en otra', () async {
      final accountA = TravelerPreferencesController(userId: 'usr_A');
      await Future.delayed(Duration.zero);
      await accountA.save(validPreferences());

      final accountB = TravelerPreferencesController(userId: 'usr_B');
      await Future.delayed(Duration.zero);

      expect(accountA.hasPreferences, isTrue);
      expect(accountB.hasPreferences, isFalse);
      expect(accountB.preferences.interests, isEmpty);
    });

    test('el storage lee solo la clave del usuario solicitado', () async {
      final storage = TravelerPreferencesStorage();
      await storage.save('usr_A', validPreferences());

      final fromA = await storage.load('usr_A');
      final fromB = await storage.load('usr_B');

      expect(fromA.hasPreferences, isTrue);
      expect(fromB.hasPreferences, isFalse);
    });
  });

  group('TravelerPreferencesStorage - tolerancia a datos corruptos', () {
    test('JSON corrupto devuelve preferencias vacías sin lanzar', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('traveler_prefs_usr_001', 'esto-no-es-json{{{');

      final loaded = await TravelerPreferencesStorage().load('usr_001');

      expect(loaded.hasPreferences, isFalse);
      expect(loaded.completionPercentage, 0);
    });

    test('JSON con estructura no-objeto devuelve preferencias vacías',
        () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('traveler_prefs_usr_001', '[1,2,3]');

      final loaded = await TravelerPreferencesStorage().load('usr_001');

      expect(loaded.hasPreferences, isFalse);
    });

    test('datos parcialmente válidos se recuperan descartando lo inválido',
        () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'traveler_prefs_usr_001',
        '{"interests":["playa","zzz"],"preferredMonths":[99,8],'
            '"budgetMax":1500000}',
      );

      final loaded = await TravelerPreferencesStorage().load('usr_001');

      expect(loaded.interests, [TravelInterest.playa]);
      expect(loaded.preferredMonths, [8]);
      expect(loaded.budgetMax, 1500000);
    });
  });
}
