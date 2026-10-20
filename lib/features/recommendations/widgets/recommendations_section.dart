import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:royal_airlines/core/theme/app_colors.dart';
import 'package:royal_airlines/core/theme/app_spacing.dart';
import 'package:royal_airlines/core/theme/app_theme.dart';
import 'package:royal_airlines/features/recommendations/controller/recommendation_controller.dart';
import 'package:royal_airlines/features/recommendations/widgets/comparison_radar.dart';
import 'package:royal_airlines/features/recommendations/widgets/destination_match_sheet.dart';
import 'package:royal_airlines/features/recommendations/widgets/recommendation_card.dart';
import 'package:royal_airlines/features/reservations/repository/reservations_store.dart';
import 'package:royal_airlines/features/traveler_profile/controller/traveler_preferences_controller.dart';
import 'package:royal_airlines/features/traveler_profile/widgets/preferences_sheet.dart';
import 'package:royal_airlines/models/traveler_preferences_model.dart';
import 'package:royal_airlines/shared/widgets/custom_button.dart';

/// RecommendationsSection
/// ----------------------
/// Sección "Recomendado para ti" dentro de la pestaña "Para ti"
/// (Etapa C del motor de recomendaciones). Observa las preferencias
/// declaradas (Etapa A) y el historial de reservas, recalcula el
/// ranking con [RecommendationController] y lista las N mejores
/// tarjetas; al tocar una abre [DestinationMatchSheet].
///
/// Estados:
/// - Sin preferencias → CTA para completarlas (el motor no tiene con
///   qué casar el catálogo).
/// - Con preferencias → tarjetas con % de afinidad.
class RecommendationsSection extends StatefulWidget {
  const RecommendationsSection({super.key});

  @override
  State<RecommendationsSection> createState() => _RecommendationsSectionState();
}

class _RecommendationsSectionState extends State<RecommendationsSection> {
  final _controller = RecommendationController();

  // Firma del último input con el que se calculó el motor. Evita el
  // loop infinito build -> postFrameCallback -> rebuild -> notify ->
  // setState -> build... recalculando solo cuando algo cambió de verdad.
  TravelerPreferencesModel? _lastPreferences;
  String _lastVisitedKey = '';

  @override
  void initState() {
    super.initState();
    // El motor vive como campo local (no como provider), así que este
    // listener es el que traduce notifyListeners() en un setState que
    // redibuje las tarjetas cuando cambia el ranking.
    _controller.addListener(_onEngineChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onEngineChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onEngineChanged() {
    if (mounted) setState(() {});
  }

  void _rebuild() {
    final preferencesController = context.read<TravelerPreferencesController>();
    final reservationsStore = context.read<ReservationsStore>();

    final preferences = preferencesController.preferences;
    final visitedKey = reservationsStore.reservations
        .map((reservation) => reservation.flight.destination.city)
        .join('|');

    if (identical(preferences, _lastPreferences) &&
        visitedKey == _lastVisitedKey) {
      return;
    }
    _lastPreferences = preferences;
    _lastVisitedKey = visitedKey;

    _controller.rebuild(
      preferences: preferences,
      visitedCities: visitedKey.isEmpty ? const [] : visitedKey.split('|'),
    );
  }

  void _openMatchSheet(BuildContext context, result) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusXl),
        ),
      ),
      builder: (_) => DestinationMatchSheet(result: result),
    );
  }

  void _openPreferencesSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusXl),
        ),
      ),
      builder: (_) => PreferencesSheet(
        controller: context.read<TravelerPreferencesController>(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final preferencesController =
        context.watch<TravelerPreferencesController>();
    // watch (sin usar la variable directamente) deja la sección atenta
    // a nuevas reservas: cada compra recalcula el historial del motor.
    context.watch<ReservationsStore>();

    // Recalcula cuando cambian las preferencias o llega una reserva
    // nueva (ambos son ChangeNotifier; watch re-renderiza y aquí se
    // vuelve a evaluar el motor con los datos frescos).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _rebuild();
    });

    if (!preferencesController.isActive) return const SizedBox.shrink();

    if (!preferencesController.hasPreferences) {
      return _EmptyState(
        onOpenPreferences: () => _openPreferencesSheet(context),
      );
    }

    final recommendations = _controller.recommendations;
    if (recommendations.isEmpty) {
      // PreferencesController dice que hay datos pero el motor aún está
      // recalculando en el primer frame: se muestra el header vacío.
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                gradient: AppColors.goldGradient,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.auto_awesome_rounded,
                color: AppColors.primaryDark,
                size: 19,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            const Expanded(
              child: Text(
                'Recomendado para ti',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        const Text(
          'Matching entre tus preferencias y nuestro catálogo: '
          'intereses (40%), presupuesto (25%), estacionalidad (20%) '
          'e historial (15%).',
          style: TextStyle(
            fontSize: 12,
            height: 1.4,
            color: AppColors.textTertiary,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        // Radar multi-destino (el gráfico que pidió el profesor):
        // perfil del usuario vs los 3 mejores matches, en colores.
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(color: AppColors.border),
            boxShadow: AppShadows.card,
          ),
          child: ComparisonRadar(results: recommendations),
        ),
        const SizedBox(height: AppSpacing.xl),
        for (final result in recommendations) ...[
          RecommendationCard(
            result: result,
            onTap: () => _openMatchSheet(context, result),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onOpenPreferences});

  final VoidCallback onOpenPreferences;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: AppColors.goldGradient,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: AppColors.primaryDark,
              size: 21,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const Text(
            'Desbloquea tus recomendaciones',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          const Text(
            'Declara tus intereses, presupuesto y meses disponibles '
            'para que el motor compare tu perfil con cada destino y '
            'te muestre tu índice de afinidad.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          CustomButton(
            label: 'Declarar mis preferencias',
            icon: Icons.tune_rounded,
            onPressed: onOpenPreferences,
          ),
        ],
      ),
    );
  }
}
