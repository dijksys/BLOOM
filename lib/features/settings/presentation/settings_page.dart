import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_providers.dart';
import '../../../app/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/bloom_floating_navigation.dart';
import '../../home/presentation/home_providers.dart';
import '../../../platform/android/audio_library/device_audio_library.dart';
import '../../music_library/presentation/library_controller.dart';
import '../../player/presentation/playback_actions.dart';
import '../../player/presentation/player_providers.dart';
import '../../search/domain/search_repository.dart';
import '../../search/presentation/search_controller.dart';
import 'settings_providers.dart';

/// Ajustes mínimos: biblioteca musical, historial y acerca de.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(libraryControllerProvider);
    final overview = ref.watch(homeOverviewProvider).value;
    final historyCount = ref.watch(searchHistoryProvider).value?.length ?? 0;
    final version = ref.watch(packageInfoProvider).value;
    final hasTrack = ref.watch(hasTrackProvider);
    final bottomPadding = BloomFloatingNavigationMetrics.contentBottomPadding(
      context,
      hasMiniPlayer: hasTrack,
    );
    final libraryController = ref.read(libraryControllerProvider.notifier);
    final historyRepository = ref.read(searchRepositoryProvider);

    final lastUpdated = overview?.lastUpdatedAt;
    final versionLabel = version == null
        ? '1.0.0'
        : '${version.version} (${version.buildNumber})';

    return ListView(
      padding: EdgeInsets.fromLTRB(20, 20, 20, bottomPadding),
      children: [
        Text(
          'Ajustes',
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            fontSize: 30,
            fontWeight: FontWeight.w700,
            color: BloomColors.textPrimary,
          ),
        ),
        const SizedBox(height: 20),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: _SectionTitle(
            key: ValueKey('settings-title-library'),
            'Biblioteca musical',
          ),
        ),
        const SizedBox(height: 8),
        _SettingsSectionCard(
          key: const ValueKey('settings-section-library'),
          children: [
            _SettingsRow(
              key: const ValueKey('settings-permission'),
              label: 'Permiso de audio',
              value: _permissionLabel(library),
              onTap: library.hasPermission ? null : libraryController.explore,
            ),
            _SettingsRow(
              key: const ValueKey('settings-rescan'),
              label: 'Explorar nuevamente',
              value: library.scanning ? 'Explorando…' : null,
              trailing: Icon(
                LucideIcons.refreshCw,
                size: 18,
                color: library.scanning
                    ? BloomColors.disabled
                    : BloomColors.textSecondary,
              ),
              onTap: library.scanning ? null : libraryController.rescan,
            ),
            _SettingsRow(
              key: const ValueKey('settings-last-updated'),
              label: 'Última actualización',
              value: lastUpdated == null
                  ? 'Nunca'
                  : formatDateTime(
                      DateTime.fromMillisecondsSinceEpoch(lastUpdated),
                    ),
            ),
            _SettingsRow(
              key: const ValueKey('settings-song-count'),
              label: 'Canciones indexadas',
              value: '${overview?.songCount ?? 0}',
              showDivider: false,
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: _SectionTitle(
            key: ValueKey('settings-title-history'),
            'Historial',
          ),
        ),
        const SizedBox(height: 8),
        _SettingsSectionCard(
          key: const ValueKey('settings-section-history'),
          children: [
            _SettingsRow(
              key: const ValueKey('settings-clear-history'),
              label: 'Limpiar historial de búsquedas',
              value: historyCount == 0
                  ? 'Sin búsquedas'
                  : '$historyCount ${historyCount == 1 ? 'búsqueda' : 'búsquedas'}',
              showDivider: false,
              onTap: () => _clearHistory(context, historyRepository),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: _SectionTitle(
            key: ValueKey('settings-title-about'),
            'Acerca de',
          ),
        ),
        const SizedBox(height: 8),
        _SettingsSectionCard(
          key: const ValueKey('settings-section-app'),
          children: [
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: BloomColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: BloomColors.border),
                  ),
                  child: Image.asset(
                    'assets/brand/bloom_logo_dark.png',
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'BLOOM',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                          color: BloomColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Versión $versionLabel',
                        style: const TextStyle(
                          fontSize: 13,
                          color: BloomColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Reproductor de música local, minimalista y sin conexión. Tu '
              'música, tus playlists y tus estadísticas permanecen en este '
              'dispositivo.',
              style: TextStyle(
                fontSize: 13,
                color: BloomColors.textSecondary,
                height: 1.45,
              ),
            ),
          ],
        ),
      ],
    );
  }

  String _permissionLabel(LibraryState library) {
    if (!library.initialized) return 'Comprobando…';
    return switch (library.permission) {
      AudioPermissionStatus.granted => 'Concedido',
      AudioPermissionStatus.permanentlyDenied => 'Bloqueado en ajustes',
      AudioPermissionStatus.denied => 'No concedido',
      null => 'Sin comprobar',
    };
  }

  Future<void> _clearHistory(
    BuildContext context,
    SearchRepository repository,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Limpiar historial de búsquedas?'),
        content: const Text(
          'Solo se borrará el historial de búsquedas. Tus canciones, playlists '
          'y estadísticas de reproducción se conservan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const ValueKey('settings-clear-history-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Limpiar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await repository.clearHistory();
    if (context.mounted) {
      showBloomMessage(context, 'Historial de búsquedas eliminado.');
    }
  }
}

class _SettingsSectionCard extends StatelessWidget {
  const _SettingsSectionCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(20);
    return Container(
      decoration: BoxDecoration(
        color: BloomColors.subtle,
        borderRadius: radius,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: BloomColors.border),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: BloomColors.textPrimary,
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    super.key,
    required this.label,
    this.value,
    this.trailing,
    this.onTap,
    this.showDivider = true,
  });

  final String label;
  final String? value;
  final Widget? trailing;
  final Future<void> Function()? onTap;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap == null ? null : () => onTap!(),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: showDivider
              ? const Border(bottom: BorderSide(color: BloomColors.border))
              : null,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              flex: 3,
              child: Text(
                label,
                textAlign: TextAlign.left,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14.5,
                  color: BloomColors.textPrimary,
                ),
              ),
            ),
            if (value != null || trailing != null) ...[
              const SizedBox(width: 10),
              if (value != null)
                Expanded(
                  flex: 2,
                  child: Text(
                    value!,
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
                    style: const TextStyle(
                      fontSize: 13,
                      color: BloomColors.textSecondary,
                    ),
                  ),
                )
              else
                Expanded(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: trailing!,
                  ),
                ),
              if (value != null && trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ],
            ],
          ],
        ),
      ),
    );
  }
}
