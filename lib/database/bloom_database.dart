import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'daos/playback_dao.dart';
import 'daos/playlists_dao.dart';
import 'daos/preferences_dao.dart';
import 'daos/search_dao.dart';
import 'daos/songs_dao.dart';
import 'migrations/bloom_migrations.dart';
import 'tables/tables.dart';

part 'bloom_database.g.dart';

@DriftDatabase(
  tables: [
    Songs,
    Playlists,
    PlaylistTracks,
    SearchHistory,
    PlaybackHistory,
    AppPreferences,
  ],
  daos: [SongsDao, PlaylistsDao, SearchDao, PlaybackDao, PreferencesDao],
)
class BloomDatabase extends _$BloomDatabase {
  BloomDatabase(super.e);

  /// Base de datos persistente de la aplicación (archivo SQLite en documentos).
  BloomDatabase.defaults() : super(driftDatabase(name: 'bloom'));

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
    },
    onUpgrade: (m, from, to) async {
      await BloomMigrations.migrate(this, m, from, to);
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
