import 'package:drift/drift.dart';

/// Canciones indexadas. Las fechas se guardan como epoch en milisegundos.
@DataClassName('SongRow')
@TableIndex(name: 'idx_songs_title_artist', columns: {#title, #artist})
@TableIndex(name: 'idx_songs_available_title', columns: {#isAvailable, #title})
class Songs extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get sourceId => text().unique()();
  TextColumn get contentUri => text()();
  TextColumn get title => text()();
  TextColumn get artist => text()();
  TextColumn get album => text().nullable()();
  TextColumn get albumArtist => text().nullable()();
  TextColumn get fileName => text().nullable()();
  IntColumn get durationMs => integer().nullable()();
  TextColumn get mimeType => text().nullable()();
  TextColumn get codec => text().nullable()();
  IntColumn get bitrateBps => integer().nullable()();
  IntColumn get sampleRateHz => integer().nullable()();
  IntColumn get bitDepth => integer().nullable()();
  IntColumn get channels => integer().nullable()();
  IntColumn get fileSize => integer().nullable()();
  IntColumn get modifiedAt => integer().nullable()();
  TextColumn get albumArtUri => text().nullable()();
  IntColumn get playCount => integer().withDefault(const Constant(0))();
  IntColumn get lastPlayedAt => integer().nullable()();
  BoolColumn get isAvailable => boolean().withDefault(const Constant(true))();
}

@DataClassName('PlaylistRow')
class Playlists extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  BoolColumn get isPinned => boolean().withDefault(const Constant(false))();
  IntColumn get pinnedPosition => integer().nullable()();
}

@DataClassName('PlaylistTrackRow')
@TableIndex(
  name: 'idx_playlist_tracks_playlist',
  columns: {#playlistId, #position},
)
class PlaylistTracks extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get playlistId =>
      integer().references(Playlists, #id, onDelete: KeyAction.cascade)();
  IntColumn get songId =>
      integer().references(Songs, #id, onDelete: KeyAction.cascade)();
  IntColumn get position => integer()();
  IntColumn get addedAt => integer()();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {playlistId, songId},
  ];
}

@DataClassName('SearchHistoryRow')
@TableIndex(name: 'idx_search_history_created', columns: {#createdAt})
class SearchHistory extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get query => text()();
  IntColumn get createdAt => integer()();
}

@DataClassName('PlaybackHistoryRow')
@TableIndex(name: 'idx_playback_history_song', columns: {#songId})
@TableIndex(name: 'idx_playback_history_playlist', columns: {#playlistId})
class PlaybackHistory extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get songId => integer().nullable().references(
    Songs,
    #id,
    onDelete: KeyAction.setNull,
  )();
  IntColumn get playlistId => integer().nullable().references(
    Playlists,
    #id,
    onDelete: KeyAction.setNull,
  )();
  IntColumn get startedAt => integer()();
  IntColumn get listenedMs => integer().withDefault(const Constant(0))();
  BoolColumn get completed => boolean().withDefault(const Constant(false))();
  BoolColumn get countedAsPlay =>
      boolean().withDefault(const Constant(false))();
}

@DataClassName('AppPreferenceRow')
class AppPreferences extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}
