import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_providers.dart';
import '../../../core/errors/app_exceptions.dart';
import '../../player/presentation/playback_actions.dart';

/// Diálogo para crear una playlist o editar su nombre.
Future<String?> showPlaylistNameDialog(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  String initialName = '',
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _PlaylistNameDialog(
      title: title,
      confirmLabel: confirmLabel,
      initialName: initialName,
    ),
  );
}

class _PlaylistNameDialog extends StatefulWidget {
  const _PlaylistNameDialog({
    required this.title,
    required this.confirmLabel,
    required this.initialName,
  });

  final String title;
  final String confirmLabel;
  final String initialName;

  @override
  State<_PlaylistNameDialog> createState() => _PlaylistNameDialogState();
}

class _PlaylistNameDialogState extends State<_PlaylistNameDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Escribe un nombre para la playlist.');
      return;
    }
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        key: const ValueKey('playlist-name-field'),
        controller: _controller,
        autofocus: true,
        maxLength: 60,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          hintText: 'Nombre de la playlist',
          counterText: '',
          errorText: _error,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const ValueKey('playlist-name-confirm'),
          onPressed: _submit,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// Crea una playlist y muestra el error correspondiente si falla.
Future<void> createPlaylistFlow(BuildContext context, WidgetRef ref) async {
  final name = await showPlaylistNameDialog(
    context,
    title: 'Nueva playlist',
    confirmLabel: 'Crear',
  );
  if (name == null || !context.mounted) return;
  try {
    await ref.read(playlistRepositoryProvider).createPlaylist(name);
  } on InvalidPlaylistNameException catch (error) {
    if (context.mounted) showBloomMessage(context, error.toString());
  } catch (_) {
    if (context.mounted) {
      showBloomMessage(context, 'No se pudo crear la playlist.');
    }
  }
}

/// Renombra una playlist existente.
Future<void> renamePlaylistFlow(
  BuildContext context,
  WidgetRef ref, {
  required int playlistId,
  required String currentName,
}) async {
  final name = await showPlaylistNameDialog(
    context,
    title: 'Editar playlist',
    confirmLabel: 'Guardar',
    initialName: currentName,
  );
  if (name == null || !context.mounted) return;
  try {
    await ref.read(playlistRepositoryProvider).renamePlaylist(playlistId, name);
  } catch (_) {
    if (context.mounted) {
      showBloomMessage(context, 'No se pudo renombrar la playlist.');
    }
  }
}

/// Confirma y elimina una playlist (sin borrar canciones ni estadísticas).
Future<bool> deletePlaylistFlow(
  BuildContext context,
  WidgetRef ref, {
  required int playlistId,
  required String playlistName,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('¿Eliminar playlist?'),
      content: Text(
        'Se eliminará «$playlistName». Tus canciones, estadísticas y el '
        'resto de playlists se conservan.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const ValueKey('playlist-delete-confirm'),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Eliminar'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return false;
  try {
    await ref.read(playlistRepositoryProvider).deletePlaylist(playlistId);
    if (context.mounted) {
      showBloomMessage(context, 'Playlist «$playlistName» eliminada.');
    }
    return true;
  } catch (_) {
    if (context.mounted) {
      showBloomMessage(context, 'No se pudo eliminar la playlist.');
    }
    return false;
  }
}

/// Fija o desfija una playlist respetando el límite de dos.
Future<void> togglePinPlaylistFlow(
  BuildContext context,
  WidgetRef ref, {
  required int playlistId,
  required bool currentlyPinned,
}) async {
  final repository = ref.read(playlistRepositoryProvider);
  try {
    if (currentlyPinned) {
      await repository.unpinPlaylist(playlistId);
    } else {
      await repository.pinPlaylist(playlistId);
    }
  } on PinLimitReachedException catch (error) {
    if (context.mounted) showBloomMessage(context, error.toString());
  } catch (_) {
    if (context.mounted) {
      showBloomMessage(context, 'No se pudo actualizar la playlist.');
    }
  }
}
