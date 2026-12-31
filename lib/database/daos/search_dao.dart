import 'package:drift/drift.dart';

import '../../core/constants/app_constants.dart';
import '../bloom_database.dart';
import '../tables/tables.dart';

part 'search_dao.g.dart';

@DriftAccessor(tables: [SearchHistory])
class SearchDao extends DatabaseAccessor<BloomDatabase> with _$SearchDaoMixin {
  SearchDao(super.db);

  Stream<List<SearchHistoryRow>> watchRecent({int limit = 20}) {
    return (select(searchHistory)
          ..orderBy([
            (h) => OrderingTerm.desc(h.createdAt),
            (h) => OrderingTerm.desc(h.id),
          ])
          ..limit(limit))
        .watch();
  }

  Future<List<SearchHistoryRow>> getRecent({int limit = 20}) {
    return (select(searchHistory)
          ..orderBy([
            (h) => OrderingTerm.desc(h.createdAt),
            (h) => OrderingTerm.desc(h.id),
          ])
          ..limit(limit))
        .get();
  }

  /// Registra una búsqueda no vacía y sin duplicar la última entrada.
  Future<void> addQuery(String rawQuery, int nowMs) async {
    final query = rawQuery.trim();
    if (query.isEmpty) return;
    await transaction(() async {
      final latest =
          await (select(searchHistory)
                ..orderBy([
                  (h) => OrderingTerm.desc(h.createdAt),
                  (h) => OrderingTerm.desc(h.id),
                ])
                ..limit(1))
              .getSingleOrNull();
      if (latest != null && latest.query == query) return;
      await into(
        searchHistory,
      ).insert(SearchHistoryCompanion.insert(query: query, createdAt: nowMs));
      // Conserva solo las entradas más recientes.
      await customStatement(
        'DELETE FROM search_history WHERE id NOT IN '
        '(SELECT id FROM search_history ORDER BY created_at DESC, id DESC LIMIT ?)',
        [AppConstants.searchHistoryLimit],
      );
    });
  }

  Future<void> deleteEntry(int id) {
    return (delete(searchHistory)..where((h) => h.id.equals(id))).go();
  }

  Future<void> clearAll() => delete(searchHistory).go();
}
