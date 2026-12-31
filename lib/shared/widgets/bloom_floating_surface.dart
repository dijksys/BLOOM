import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../app/app_theme.dart';

/// Superficie individual de las píldoras flotantes: fondo blanco translúcido
/// con desenfoque sutil del contenido que pasa por detrás.
///
/// El [BackdropFilter] se aplica únicamente dentro de esta superficie (nunca a
/// toda la barra inferior ni al Scaffold).
class BloomFloatingSurface extends StatelessWidget {
  const BloomFloatingSurface({
    super.key,
    required this.child,
    this.width,
    this.height = 64,
    this.borderRadius = 32,
  });

  final Widget child;
  final double? width;
  final double height;
  final double borderRadius;

  /// Blanco con ~92 % de opacidad.
  static const Color surfaceColor = Color(0xEBFFFFFF);

  /// Desenfoque discreto (sigma 10).
  static const double blurSigma = 10;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 18,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(borderRadius),
              border: Border.all(color: BloomColors.border),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
