import 'package:flutter/material.dart';
import 'package:royal_airlines/core/theme/app_colors.dart';
import 'package:royal_airlines/core/theme/app_spacing.dart';
import 'package:royal_airlines/shared/widgets/skeleton.dart';

/// HomeContentSkeleton
/// -------------------
/// Placeholder de carga de Home con la MISMA silueta que el contenido
/// real: buscador, slider de promociones y destinos populares. Se
/// muestra mientras la primera carga de la API está en vuelo, para que
/// la pantalla no quede vacía con un spinner hasta que la petición
/// termine (o agote su timeout).
///
/// El [HomeHeader] NO se replica aquí: no depende de la API y la
/// pantalla lo sigue mostrando real, con el nombre del usuario.
class HomeContentSkeleton extends StatelessWidget {
  const HomeContentSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Cargando promociones y destinos',
      container: true,
      child: SkeletonPulse(
        builder: (context, glow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SearchCardSkeleton(glow: glow),
              const SizedBox(height: 30),
              _SectionTitleSkeleton(glow: glow, width: 132),
              const SizedBox(height: 14),
              _PromotionSliderSkeleton(glow: glow),
              const SizedBox(height: 30),
              _SectionTitleSkeleton(glow: glow, width: 178),
              const SizedBox(height: 14),
              _DestinationListSkeleton(glow: glow),
            ],
          );
        },
      ),
    );
  }
}

/// Silueta de [SearchCard]: selector de tipo de viaje, origen/destino,
/// fecha, pasajeros y CTA. Reproduce los mismos altos y espaciados para
/// que el contenido real ocupe el lugar del skeleton sin "saltos".
class _SearchCardSkeleton extends StatelessWidget {
  final double glow;

  const _SearchCardSkeleton({required this.glow});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.08),
            blurRadius: 26,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SkeletonBox(
            width: double.infinity,
            height: 44,
            glow: glow,
            borderRadius: AppSpacing.radiusMd - 2,
          ),
          const SizedBox(height: AppSpacing.lg),
          SkeletonBox(
            width: double.infinity,
            height: 60,
            glow: glow,
            borderRadius: AppSpacing.radiusMd,
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          SkeletonBox(
            width: double.infinity,
            height: 60,
            glow: glow,
            borderRadius: AppSpacing.radiusMd,
          ),
          const SizedBox(height: AppSpacing.md),
          // El buscador arranca en "Solo ida": un solo campo de fecha.
          SkeletonBox(
            width: double.infinity,
            height: 60,
            glow: glow,
            borderRadius: AppSpacing.radiusMd,
          ),
          const SizedBox(height: AppSpacing.md),
          SkeletonBox(
            width: double.infinity,
            height: 60,
            glow: glow,
            borderRadius: AppSpacing.radiusMd,
          ),
          const SizedBox(height: AppSpacing.xl),
          SkeletonBox(
            width: double.infinity,
            height: 54,
            glow: glow,
            borderRadius: AppSpacing.radiusMd,
          ),
        ],
      ),
    );
  }
}

class _SectionTitleSkeleton extends StatelessWidget {
  final double glow;
  final double width;

  const _SectionTitleSkeleton({required this.glow, required this.width});

  @override
  Widget build(BuildContext context) {
    return SkeletonBox(
      width: width,
      height: 17,
      glow: glow,
      borderRadius: 6,
    );
  }
}

/// Silueta de [PromotionSlider]: tarjeta de 160 de alto con badge de
/// descuento, título/subtítulo y los indicadores de página debajo.
class _PromotionSliderSkeleton extends StatelessWidget {
  final double glow;

  const _PromotionSliderSkeleton({required this.glow});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          height: 160,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: AppColors.primaryGradient,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: AppColors.gold.withValues(alpha: 0.3),
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.35),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SkeletonBox(
                width: 92,
                height: 26,
                glow: glow,
                borderRadius: 9,
                tint: Colors.white.withValues(alpha: 0.18),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(
                    width: 190,
                    height: 21,
                    glow: glow,
                    borderRadius: 6,
                    tint: Colors.white.withValues(alpha: 0.22),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SkeletonBox(
                    width: 140,
                    height: 12,
                    glow: glow,
                    borderRadius: 6,
                    tint: Colors.white.withValues(alpha: 0.14),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SkeletonBox(
              width: 22,
              height: 6,
              glow: glow,
              borderRadius: 3,
            ),
            const SizedBox(width: 6),
            SkeletonBox(
              width: 6,
              height: 6,
              glow: glow,
              borderRadius: 3,
            ),
            const SizedBox(width: 6),
            SkeletonBox(
              width: 6,
              height: 6,
              glow: glow,
              borderRadius: 3,
            ),
          ],
        ),
      ],
    );
  }
}

/// Silueta de [DestinationList]: fila horizontal de tarjetas 128x156.
/// La cuarta se corta en el borde, igual que el contenido real, para
/// conservar la pista visual de que hay más destinos.
class _DestinationListSkeleton extends StatelessWidget {
  final double glow;

  const _DestinationListSkeleton({required this.glow});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 156,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 4,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, __) => SkeletonBox(
          width: 128,
          height: 156,
          glow: glow,
          borderRadius: 18,
        ),
      ),
    );
  }
}
