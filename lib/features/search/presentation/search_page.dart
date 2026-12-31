import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_providers.dart';
import '../../../app/app_router.dart';
import '../../../app/app_theme.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/bloom_floating_navigation.dart';
import '../../../shared/widgets/playlist_cover.dart';
import '../../../shared/widgets/song_tile.dart';
import '../../player/domain/playback_state.dart';
import '../../player/presentation/playback_actions.dart';
import '../../player/presentation/player_providers.dart';
import '../../playlists/domain/playlist.dart';
import '../domain/search_repository.dart';
import 'search_controller.dart';

/// Búsqueda local de canciones y playlists con historial persistente.
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _runRecentSearch(String query) {
    _textController.value = TextEditingValue(
      text: query,
      selection: TextSelection.collapsed(offset: query.length),
    );
    _focusNode.unfocus();
    ref.read(searchControllerProvider.notifier).searchNow(query);
  }

  void _clearQuery() {
    _textController.clear();
    ref.read(searchControllerProvider.notifier).reset();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(searchControllerProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Buscar',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  color: BloomColors.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                key: const ValueKey('search-field'),
                controller: _textController,
                focusNode: _focusNode,
                textInputAction: TextInputAction.search,
                onChanged: ref
                    .read(searchControllerProvider.notifier)
                    .onQueryChanged,
                onSubmitted: ref
                    .read(searchControllerProvider.notifier)
                    .searchNow,
                decoration: InputDecoration(
                  hintText: 'Canciones, artistas o playlists',
                  prefixIcon: const Icon(
                    LucideIcons.search,
                    size: 18,
                    color: BloomColors.textSecondary,
                  ),
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 42,
                    minHeight: 40,
                  ),
                  suffixIcon: state.text.isEmpty
                      ? null
                      : IconButton(
                          key: const ValueKey('search-clear'),
                          tooltip: 'Borrar búsqueda',
                          onPressed: _clearQuery,
                          icon: const Icon(
                            LucideIcons.x,
                            size: 16,
                            color: BloomColors.textSecondary,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: state.hasQuery
              ? _SearchResultsView(state: state)
              : _RecentSearchesView(onSelected: _runRecentSearch),
        ),
      ],
    );
  }
}

class _SearchResultsView extends ConsumerWidget {
  const _SearchResultsView({required this.state});

  final SearchState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final results = state.results;
    if (state.errorMessage != null && results == null) {
      return _ScrollableState(
        child: EmptyState(
          icon: LucideIcons.search,
          title: 'No se pudo buscar',
          message: state.errorMessage!,
        ),
      );
    }
    if (results == null) {
      return const Center(
        child: CircularProgressIndicator(color: BloomColors.textPrimary),
      );
    }
    if (results.isEmpty && !state.loading) {
      return _ScrollableState(
        child: EmptyState(
          icon: LucideIcons.search,
          title: 'Sin resultados',
          message:
              'No encontramos canciones ni playlists que coincidan con '
              '«${results.query}».',
        ),
      );
    }

    final query = state.text.trim();
    final hasTrack = ref.watch(hasTrackProvider);
    final bottomPadding = BloomFloatingNavigationMetrics.contentBottomPadding(
      context,
      hasMiniPlayer: hasTrack,
    );
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(20, 0, 20, bottomPadding),
      children: [
        if (state.loading)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: LinearProgressIndicator(
              minHeight: 2,
              backgroundColor: BloomColors.border,
              color: BloomColors.textPrimary,
            ),
          ),
        if (results.songs.isNotEmpty) ...[
          _ResultHeader(title: 'Canciones', count: results.songs.length),
          for (var i = 0; i < results.songs.length; i++)
            SongTile(
              key: ValueKey('search-song-${results.songs[i].id}'),
              song: results.songs[i],
              onTap: () {
                ref.read(searchRepositoryProvider).saveSearch(query);
                playSongs(
                  context,
                  ref,
                  results.songs,
                  i,
                  origin: PlaybackOrigin.search,
                );
              },
            ),
          const SizedBox(height: 16),
        ],
        if (results.playlists.isNotEmpty) ...[
          _ResultHeader(title: 'Playlists', count: results.playlists.length),
          for (final playlist in results.playlists)
            InkWell(
              key: ValueKey('search-playlist-${playlist.id}'),
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                ref.read(searchRepositoryProvider).saveSearch(query);
                Navigator.of(context)
                    .pushNamed(AppRoutes.playlist, arguments: playlist.id);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                child: Row(
                  children: [
                    PlaylistCover(
                      playlist: playlist,
                      size: 50,
                      borderRadius: 12,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            playlist.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: BloomColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            trackCountLabel(playlist.trackCount),
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: BloomColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: ValueKey('search-playlist-play-${playlist.id}'),
                      tooltip: 'Reproducir playlist',
                      onPressed: () {
                        ref.read(searchRepositoryProvider).saveSearch(query);
                        playPlaylist(
                          context,
                          ref,
                          playlist.id,
                          origin: PlaybackOrigin.search,
                        );
                      },
                      icon: const Icon(
                        LucideIcons.play,
                        size: 18,
                        color: BloomColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _ResultHeader extends StatelessWidget {
  const _ResultHeader({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: BloomColors.textPrimary,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$count',
            style: const TextStyle(
              fontSize: 13,
              color: BloomColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentSearchesView extends ConsumerWidget {
  const _RecentSearchesView({required this.onSelected});

  final void Function(String query) onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history =
        ref.watch(searchHistoryProvider).value ?? const <SearchHistoryEntry>[];
    final repository = ref.read(searchRepositoryProvider);

    if (history.isEmpty) {
      return const _ScrollableState(
        child: EmptyState(
          icon: LucideIcons.history,
          title: 'Busca en tu música',
          message:
              'Encuentra canciones y playlists por título, artista o '
              'nombre. Tus búsquedas recientes aparecerán aquí.',
          compact: true,
        ),
      );
    }

    final hasTrack = ref.watch(hasTrackProvider);
    final bottomPadding = BloomFloatingNavigationMetrics.contentBottomPadding(
      context,
      hasMiniPlayer: hasTrack,
    );
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(20, 0, 12, bottomPadding),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Búsquedas recientes',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: BloomColors.textPrimary,
                ),
              ),
            ),
            TextButton(
              key: const ValueKey('search-history-clear'),
              onPressed: () => _confirmClear(context, repository),
              child: const Text('Limpiar todo'),
            ),
          ],
        ),
        for (final entry in history)
          InkWell(
            key: ValueKey('search-history-${entry.id}'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => onSelected(entry.query),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.history,
                    size: 18,
                    color: BloomColors.textSecondary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      entry.query,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        color: BloomColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    key: ValueKey('search-history-remove-${entry.id}'),
                    tooltip: 'Eliminar del historial',
                    onPressed: () => repository.removeSearch(entry.id),
                    icon: const Icon(
                      LucideIcons.x,
                      size: 16,
                      color: BloomColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _confirmClear(
    BuildContext context,
    SearchRepository repository,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Limpiar búsquedas recientes?'),
        content: const Text(
          'Se borrará solo el historial de búsquedas. Tus canciones, playlists '
          'y estadísticas no se modifican.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const ValueKey('search-history-clear-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Limpiar'),
          ),
        ],
      ),
    );
    if (confirmed == true) await repository.clearHistory();
  }
}

/// Estado centrado y desplazable para alturas reducidas (teclado abierto).
class _ScrollableState extends ConsumerWidget {
  const _ScrollableState({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasTrack = ref.watch(hasTrackProvider);
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(
        top: 24,
        bottom: BloomFloatingNavigationMetrics.contentBottomPadding(
          context,
          hasMiniPlayer: hasTrack,
        ),
      ),
      children: [child],
    );
  }
}
