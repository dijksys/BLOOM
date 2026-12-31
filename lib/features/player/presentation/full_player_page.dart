import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_theme.dart';
import '../../../shared/widgets/bloom_floating_navigation.dart';
import 'player_widgets/player_card.dart';

/// Reproductor a pantalla completa: tarjeta independiente del reproductor y,
/// debajo, la misma navegación flotante global de BLOOM (AppShell).
class FullPlayerPage extends ConsumerWidget {
  const FullPlayerPage({super.key});

  /// Separación entre la tarjeta del reproductor y la navegación inferior.
  static const double cardToNavigationGap = 20;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: BloomColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            children: [
              Expanded(
                child: PlayerCard(
                  onBack: () => Navigator.of(context).maybePop(),
                ),
              ),
              const SizedBox(height: cardToNavigationGap),
              BloomFloatingNavigation(
                onTabSelected: (_) {
                  // selectedTabProvider ya fue actualizado por la navegación;
                  // cerramos el reproductor para volver a AppShell en esa
                  // pestaña sin tocar la reproducción.
                  final navigator = Navigator.of(context);
                  if (navigator.canPop()) navigator.pop();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
