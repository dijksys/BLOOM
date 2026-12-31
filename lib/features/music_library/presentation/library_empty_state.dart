import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_theme.dart';
import '../../../shared/widgets/empty_state.dart';
import 'library_controller.dart';

/// Estado vacío de la biblioteca según permisos, escaneo y errores.
class LibraryEmptyState extends ConsumerWidget {
  const LibraryEmptyState({super.key, required this.library});

  final LibraryState library;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(libraryControllerProvider.notifier);
    if (!library.initialized) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 64),
        child: Center(
          child: CircularProgressIndicator(color: BloomColors.textPrimary),
        ),
      );
    }
    if (library.hasPermission && library.scanning) {
      return const EmptyState(
        icon: LucideIcons.music2,
        title: 'Explorando tu biblioteca',
        message: 'Estamos buscando los archivos de audio de tu dispositivo.',
      );
    }
    if (library.errorMessage != null) {
      return EmptyState(
        icon: LucideIcons.folderOpen,
        title: 'No se pudo explorar la biblioteca',
        message: library.errorMessage!,
        actionLabel: 'Reintentar',
        onAction: controller.rescan,
      );
    }
    if (library.permanentlyDenied) {
      return EmptyState(
        icon: LucideIcons.folderOpen,
        title: 'Permiso de audio bloqueado',
        message:
            'BLOOM necesita permiso para leer tu música. Actívalo en los '
            'ajustes de la aplicación.',
        actionLabel: 'Abrir ajustes',
        onAction: controller.explore,
      );
    }
    if (!library.hasPermission) {
      return EmptyState(
        icon: LucideIcons.folderOpen,
        title: 'Concede acceso a tu música',
        message:
            'BLOOM solo lee archivos de audio locales de tu dispositivo. '
            'No usa Internet ni sube nada.',
        actionLabel: 'Conceder permiso',
        onAction: controller.explore,
      );
    }
    return EmptyState(
      icon: LucideIcons.music2,
      title: 'Tu biblioteca está vacía',
      message:
          'No encontramos archivos de música en el dispositivo. Añade '
          'música y vuelve a explorar la biblioteca.',
      actionLabel: 'Explorar biblioteca',
      onAction: controller.rescan,
    );
  }
}
