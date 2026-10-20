import 'package:flutter/foundation.dart';
import 'package:royal_airlines/features/recommendations/repository/recommendation_engine.dart';
import 'package:royal_airlines/models/recommendation_model.dart';
import 'package:royal_airlines/models/traveler_preferences_model.dart';

enum RecommendationStatus { idle, empty, success }

/// RecommendationController
/// ------------------------
/// Gestor de estado del motor de recomendaciones (Etapa C). Toma las
/// preferencias declaradas del usuario (Etapa A) y su historial de
/// ciudades visitadas, invoca al [RecommendationEngine] y expone el
/// ranking ya cortado a los N mejores para la UI.
///
/// Es INDEPENDIENTE de [TravelerProfileController] (arquetipo) y de
/// [TravelerPreferencesController] (editor de preferencias): recibe
/// snapshots por parámetro y recalcula vía [rebuild], en vez de
/// acoplarse a su ciclo de vida. Así los tests no necesitan providers.
class RecommendationController extends ChangeNotifier {
  RecommendationController({
    RecommendationEngine? engine,
    int maxRecommendations = 4,
  })  : _engine = engine ?? const RecommendationEngine(),
        _maxRecommendations = maxRecommendations;

  final RecommendationEngine _engine;
  final int _maxRecommendations;

  RecommendationStatus _status = RecommendationStatus.idle;
  List<RecommendationResult> _recommendations = const [];

  RecommendationStatus get status => _status;
  List<RecommendationResult> get recommendations => _recommendations;

  /// Recalcula el ranking a partir de un snapshot de preferencias y las
  /// ciudades del historial. Sin intereses declarados no hay con qué
  /// casar el catálogo → estado `empty` (la UI muestra el CTA).
  void rebuild({
    required TravelerPreferencesModel preferences,
    List<String> visitedCities = const [],
  }) {
    if (!preferences.hasPreferences) {
      _status = RecommendationStatus.empty;
      _recommendations = const [];
      notifyListeners();
      return;
    }

    final results = _engine.recommend(
      preferences: preferences,
      visitedCities: visitedCities,
    );

    _recommendations =
        results.take(_maxRecommendations).toList(growable: false);
    _status = RecommendationStatus.success;
    notifyListeners();
  }
}
