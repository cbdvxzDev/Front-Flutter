import 'package:flutter_test/flutter_test.dart';
import 'package:royal_airlines/features/recommendations/controller/recommendation_controller.dart';
import 'package:royal_airlines/models/traveler_preferences_model.dart';

void main() {
  group('RecommendationController', () {
    test('sin preferencias → estado empty', () {
      final controller = RecommendationController();
      controller.rebuild(preferences: TravelerPreferencesModel.empty());

      expect(controller.status, RecommendationStatus.empty);
      expect(controller.recommendations, isEmpty);
      controller.dispose();
    });

    test('con preferencias → ranking con hasta N recomendaciones', () {
      final controller = RecommendationController(maxRecommendations: 3);
      controller.rebuild(
        preferences: const TravelerPreferencesModel(
          interests: [TravelInterest.playa],
          budgetMin: 200000,
          budgetMax: 6000000,
          preferredMonths: [1, 2, 12],
        ),
        visitedCities: ['Cartagena'],
      );

      expect(controller.status, RecommendationStatus.success);
      expect(controller.recommendations.length, 3);
      controller.dispose();
    });

    test('recalcula al volver a llamar rebuild', () {
      final controller = RecommendationController(maxRecommendations: 2);
      controller.rebuild(preferences: TravelerPreferencesModel.empty());
      expect(controller.status, RecommendationStatus.empty);

      controller.rebuild(
        preferences: const TravelerPreferencesModel(
          interests: [TravelInterest.cultura],
          budgetMin: 0,
          budgetMax: 10000000,
          preferredMonths: [5],
        ),
      );
      expect(controller.status, RecommendationStatus.success);
      expect(controller.recommendations.length, 2);
      controller.dispose();
    });

    test('notifica a los listeners en cada rebuild', () {
      final controller = RecommendationController();
      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.rebuild(
        preferences: const TravelerPreferencesModel(
          interests: [TravelInterest.aventura],
          budgetMin: 0,
          budgetMax: 3000000,
        ),
      );
      expect(notifications, 1);
      controller.dispose();
    });
  });
}
