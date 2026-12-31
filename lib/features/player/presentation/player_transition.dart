import 'package:material_ui/material_ui.dart';

import '../../../app/app_theme.dart';

/// Identificador estable del elemento compartido entre el MiniPlayer y la
/// tarjeta del reproductor completo.
abstract final class BloomPlayerHeroTags {
  static const ValueKey<String> surface = ValueKey<String>(
    'bloom.player.surface',
  );

  /// Clave de la superficie en vuelo (HeroFlightShuttleBuilder).
  static const ValueKey<String> flightSurface = ValueKey<String>(
    'player-hero-flight-surface',
  );

  /// Claves de contenido para pruebas de la transición.
  static const ValueKey<String> miniContent = ValueKey<String>(
    'mini-player-content',
  );
  static const ValueKey<String> cardContent = ValueKey<String>(
    'player-card-content',
  );
}

/// Valores visuales y temporales de la transición píldora ↔ tarjeta.
abstract final class BloomPlayerHeroMetrics {
  static const double pillRadius = 32;
  static const double cardRadius = 26;

  static const Color pillColor = BloomColors.surface;
  static const Color cardColor = BloomColors.subtle;
  static const Color borderColor = BloomColors.border;

  static const BoxShadow pillShadow = BoxShadow(
    color: Color(0x0D000000),
    blurRadius: 18,
    offset: Offset(0, 4),
  );

  /// La tarjeta expandida no tiene sombra.
  static const BoxShadow cardShadow = BoxShadow(
    color: Color(0x00000000),
    blurRadius: 0,
    offset: Offset.zero,
  );

  static const List<BoxShadow> pillShadows = [pillShadow];
  static const List<BoxShadow> cardShadows = [cardShadow];

  static const Duration expandDuration = Duration(milliseconds: 400);
  static const Duration collapseDuration = Duration(milliseconds: 380);

  /// Curva de la página (fondo y navegación de destino).
  static const Curve pageCurve = Curves.easeInOutCubic;

  /// Aparición del contenido de PlayerCard (tras empezar la expansión).
  static const Interval contentInterval = Interval(
    0.22,
    0.95,
    curve: Curves.easeOutCubic,
  );

  /// Desaparición del contenido compacto del MiniPlayer.
  static const Interval compactContentInterval = Interval(
    0.0,
    0.45,
    curve: Curves.easeOut,
  );

  static const double contentBeginScale = 0.97;
  static const double contentEndScale = 1.0;
}

/// Construcción del recorrido y del aspecto de la superficie durante el vuelo.
abstract final class BloomPlayerHeroFlight {
  /// Recorrido en arco de material entre el rectángulo de origen y destino.
  static RectTween rectTween(Rect? begin, Rect? end) {
    return MaterialRectArcTween(begin: begin, end: end);
  }

  static BoxShadow shadowAt(double cardness) {
    return BoxShadow(
      color: Color.lerp(
        BloomPlayerHeroMetrics.pillShadow.color,
        BloomPlayerHeroMetrics.cardShadow.color,
        cardness,
      )!,
      blurRadius: BloomPlayerHeroMetrics.pillShadow.blurRadius * (1 - cardness),
      offset: Offset.lerp(
        BloomPlayerHeroMetrics.pillShadow.offset,
        BloomPlayerHeroMetrics.cardShadow.offset,
        cardness,
      )!,
    );
  }

  /// Shuttle del Hero: solo la superficie (sin textos ni controles).
  ///
  /// `animation` es la animación de la ruta que vuela: en push va de 0 a 1
  /// (píldora → tarjeta) y en pop de 1 a 0 (tarjeta → píldora). Se normaliza
  /// el progreso según [flightDirection] para que la superficie interpole
  /// siempre entre los mismos extremos.
  static Widget shuttleBuilder(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection flightDirection,
    BuildContext fromHeroContext,
    BuildContext toHeroContext,
  ) {
    final bool fromIsCard = flightDirection == HeroFlightDirection.pop;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final raw = animation.value.clamp(0.0, 1.0);
        // Progreso 0→1 desde el Hero de origen hasta el de destino.
        final progress = fromIsCard ? 1.0 - raw : raw;
        // 0 = píldora (MiniPlayer), 1 = tarjeta (PlayerCard).
        final cardness = (fromIsCard ? 1.0 - progress : progress).clamp(
          0.0,
          1.0,
        );
        return BloomPlayerHeroSurface(
          key: BloomPlayerHeroTags.flightSurface,
          borderRadius: lerpDouble(
            BloomPlayerHeroMetrics.pillRadius,
            BloomPlayerHeroMetrics.cardRadius,
            cardness,
          ),
          color: Color.lerp(
            BloomPlayerHeroMetrics.pillColor,
            BloomPlayerHeroMetrics.cardColor,
            cardness,
          )!,
          borderColor: BloomPlayerHeroMetrics.borderColor,
          boxShadow: [shadowAt(cardness)],
        );
      },
    );
  }
}

/// Superficie decorativa compartida por píldora, tarjeta y shuttle.
///
/// La sombra y el borde se pintan fuera del recorte para conservar la
/// apariencia original; el fondo se recorta con el radio interpolado.
class BloomPlayerHeroSurface extends StatelessWidget {
  const BloomPlayerHeroSurface({
    super.key,
    required this.borderRadius,
    required this.color,
    required this.borderColor,
    required this.boxShadow,
  });

  final double borderRadius;
  final Color color;
  final Color borderColor;
  final List<BoxShadow> boxShadow;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: borderColor),
        boxShadow: boxShadow,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: DecoratedBox(
          decoration: BoxDecoration(color: color, borderRadius: radius),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

/// Revela el contenido (portada, textos, controles) con la animación de la
/// ruta: fundido y un escala discreta 0.97 → 1.0.
///
/// Con `MediaQuery.disableAnimations` o sin animación de ruta devuelve el
/// contenido tal cual.
class BloomPlayerReveal extends StatefulWidget {
  const BloomPlayerReveal({
    super.key,
    required this.animation,
    required this.child,
    this.curve = BloomPlayerHeroMetrics.contentInterval,
    this.beginScale = BloomPlayerHeroMetrics.contentBeginScale,
  });

  final Animation<double>? animation;
  final Widget child;
  final Curve curve;
  final double beginScale;

  @override
  State<BloomPlayerReveal> createState() => _BloomPlayerRevealState();
}

class _BloomPlayerRevealState extends State<BloomPlayerReveal> {
  CurvedAnimation? _curved;
  Animation<double>? _scale;

  @override
  void initState() {
    super.initState();
    _buildAnimations();
  }

  @override
  void didUpdateWidget(covariant BloomPlayerReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation ||
        oldWidget.curve != widget.curve ||
        oldWidget.beginScale != widget.beginScale) {
      _disposeAnimations();
      _buildAnimations();
    }
  }

  void _buildAnimations() {
    final parent = widget.animation;
    if (parent == null) return;
    final curved = CurvedAnimation(parent: parent, curve: widget.curve);
    _curved = curved;
    _scale = Tween<double>(begin: widget.beginScale, end: 1.0).animate(curved);
  }

  void _disposeAnimations() {
    _curved?.dispose();
    _curved = null;
    _scale = null;
  }

  @override
  void dispose() {
    _disposeAnimations();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = _curved;
    final scale = _scale;
    if (curved == null ||
        scale == null ||
        MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(scale: scale, child: widget.child),
    );
  }
}

/// Desvanece el contenido compacto del MiniPlayer cuando la ruta del
/// reproductor completo se abre encima de AppShell (secondaryAnimation) y lo
/// recupera al cerrarse.
///
/// El MiniPlayer permanece en el árbol: solo cambia la opacidad de su
/// contenido; la superficie compartida sigue disponible para el Hero.
class BloomMiniPlayerContentFade extends StatefulWidget {
  const BloomMiniPlayerContentFade({super.key, required this.child});

  final Widget child;

  @override
  State<BloomMiniPlayerContentFade> createState() =>
      _BloomMiniPlayerContentFadeState();
}

class _BloomMiniPlayerContentFadeState
    extends State<BloomMiniPlayerContentFade> {
  CurvedAnimation? _curved;
  Animation<double>? _parent;

  void _bind(Animation<double>? parent) {
    if (identical(parent, _parent)) return;
    _curved?.dispose();
    _parent = parent;
    _curved = parent == null
        ? null
        : CurvedAnimation(
            parent: parent,
            curve: BloomPlayerHeroMetrics.compactContentInterval,
          );
  }

  @override
  void dispose() {
    _curved?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final secondary = ModalRoute.of(context)?.secondaryAnimation;
    _bind(secondary);
    final curved = _curved;
    if (secondary == null ||
        curved == null ||
        MediaQuery.disableAnimationsOf(context)) {
      return Opacity(opacity: 1, child: widget.child);
    }
    return AnimatedBuilder(
      animation: secondary,
      child: widget.child,
      builder: (context, child) {
        final opacity = (1.0 - curved.value).clamp(0.0, 1.0);
        return Opacity(opacity: opacity, child: child);
      },
    );
  }
}

double lerpDouble(double a, double b, double t) => a + (b - a) * t;
