import 'package:flutter/material.dart';
import 'package:royal_airlines/core/animations/app_motion.dart';
import 'package:royal_airlines/core/theme/app_colors.dart';
import 'package:royal_airlines/core/theme/app_spacing.dart';

/// SkeletonPulse
/// -------------
/// Envoltura animada para placeholders de carga. Repite un pulso suave
/// (sin paquetes externos) y entrega a [builder] un `glow` entre 0 y 1
/// que cada [SkeletonBox] usa para interpolar su brillo.
///
/// El árbol se excluye de semántica: el lector de pantalla debe anunciar
/// "cargando" una sola vez desde el contenedor que use este widget, no
/// leer decenas de cajas decorativas.
class SkeletonPulse extends StatefulWidget {
  final Widget Function(BuildContext context, double glow) builder;

  const SkeletonPulse({super.key, required this.builder});

  @override
  State<SkeletonPulse> createState() => _SkeletonPulseState();
}

class _SkeletonPulseState extends State<SkeletonPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppMotion.slow,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => widget.builder(context, _controller.value),
      ),
    );
  }
}

/// SkeletonBox
/// -----------
/// Bloque rectangular que imita un elemento real (texto, imagen, campo)
/// mientras llegan los datos. [tint] permite usar la misma pieza sobre
/// fondos oscuros (tarjetas con gradiente de marca), donde el gris
/// claro del skeleton no se vería.
class SkeletonBox extends StatelessWidget {
  final double width;
  final double height;
  final double glow;
  final double borderRadius;
  final Color? tint;

  const SkeletonBox({
    super.key,
    required this.width,
    required this.height,
    required this.glow,
    this.borderRadius = AppSpacing.radiusSm,
    this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final baseColor = tint ?? AppColors.skeletonBase;
    final highlightColor = Color.lerp(
          baseColor,
          tint == null
              ? AppColors.skeletonHighlight
              : Colors.white.withValues(alpha: 0.45),
          0.22 + (glow * 0.52),
        ) ??
        baseColor;

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            baseColor,
            highlightColor,
            baseColor,
          ],
        ),
      ),
    );
  }
}
