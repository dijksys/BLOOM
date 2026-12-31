import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Índice de la pestaña principal seleccionada (Inicio, Música, Playlists,
/// Buscar, Ajustes).
class SelectedTabNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void select(int index) => state = index;
}

final selectedTabProvider = NotifierProvider<SelectedTabNotifier, int>(
  SelectedTabNotifier.new,
);
