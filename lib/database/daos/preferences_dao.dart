import 'package:drift/drift.dart';

import '../bloom_database.dart';
import '../tables/tables.dart';

part 'preferences_dao.g.dart';

@DriftAccessor(tables: [AppPreferences])
class PreferencesDao extends DatabaseAccessor<BloomDatabase>
    with _$PreferencesDaoMixin {
  PreferencesDao(super.db);

  Future<String?> getValue(String key) async {
    final row = await (select(
      appPreferences,
    )..where((p) => p.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> setValue(String key, String value, int nowMs) {
    return into(appPreferences).insertOnConflictUpdate(
      AppPreferencesCompanion.insert(key: key, value: value, updatedAt: nowMs),
    );
  }

  Future<void> remove(String key) {
    return (delete(appPreferences)..where((p) => p.key.equals(key))).go();
  }
}
