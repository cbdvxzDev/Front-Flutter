import 'package:flutter/foundation.dart';
import 'package:royal_airlines/features/traveler_profile/repository/traveler_preferences_storage.dart';
import 'package:royal_airlines/models/traveler_preferences_model.dart';

enum TravelerPreferencesStatus { idle, loading, success, error }

/// TravelerPreferencesController
/// -----------------------------
/// Gestor de estado de las preferencias DECLARADAS por el usuario
/// (intereses, presupuesto, meses, estilo y clase). Vive junto a la
/// feature de perfil de viajero, pero es deliberadamente SEPARADO de
/// [TravelerProfileController]: ese calcula el arquetipo a partir del
/// historial (input derivado, solo lectura), mientras que este
/// administra datos que el usuario edita y que se persisten por
/// usuario en [TravelerPreferencesStorage].
///
/// Se registra como provider scoped dentro de la pestaña "Para ti"
/// (no en `app.dart`), siguiendo el mismo patrón que
/// [TravelerProfileController]. El [userId] viene de
/// `AuthController.currentUser.id`: así una cuenta jamás carga las
/// preferencias de otra.
class TravelerPreferencesController extends ChangeNotifier {
  TravelerPreferencesController({
    required String userId,
    TravelerPreferencesStorage? storage,
  })  : _userId = userId,
        _storage = storage ?? TravelerPreferencesStorage() {
    // Sin usuario (invitado o sesión no restaurada): el controller
    // queda vacío y la UI no muestra la sección de preferencias.
    if (_userId.isNotEmpty) {
      _load();
    }
  }

  final String _userId;
  final TravelerPreferencesStorage _storage;

  TravelerPreferencesStatus _status = TravelerPreferencesStatus.idle;
  String? _errorMessage;
  TravelerPreferencesModel _preferences = TravelerPreferencesModel.empty();

  TravelerPreferencesStatus get status => _status;
  String? get errorMessage => _errorMessage;
  TravelerPreferencesModel get preferences => _preferences;

  bool get isLoading => _status == TravelerPreferencesStatus.loading;
  bool get hasPreferences => _preferences.hasPreferences;
  bool get isActive => _userId.isNotEmpty;
  int get completionPercentage => _preferences.completionPercentage;

  Future<void> _load() async {
    _status = TravelerPreferencesStatus.loading;
    notifyListeners();

    _preferences = await _storage.load(_userId);
    _status = TravelerPreferencesStatus.success;
    notifyListeners();
  }

  /// Guarda las preferencias si son VÁLIDAS. Devuelve `true` si se
  /// persistieron. Un modelo inválido deja el estado en `error` con el
  /// mensaje correspondiente y NO escribe en disco (los datos
  /// inválidos nunca llegan al storage).
  Future<bool> save(TravelerPreferencesModel candidate) async {
    if (!isActive) return false;

    final validationError = candidate.validationError;
    if (validationError != null) {
      _status = TravelerPreferencesStatus.error;
      _errorMessage = validationError;
      notifyListeners();
      return false;
    }

    _status = TravelerPreferencesStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      await _storage.save(_userId, candidate);
      _preferences = candidate;
      _status = TravelerPreferencesStatus.success;
      _errorMessage = null;
    } catch (_) {
      _status = TravelerPreferencesStatus.error;
      _errorMessage =
          'No se pudieron guardar tus preferencias. Intenta de nuevo.';
    }
    notifyListeners();
    return _status == TravelerPreferencesStatus.success;
  }

  void resetStatus() {
    _status = TravelerPreferencesStatus.idle;
    _errorMessage = null;
    notifyListeners();
  }
}
