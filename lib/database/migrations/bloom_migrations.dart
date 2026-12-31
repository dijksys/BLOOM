import 'package:drift/drift.dart';

import '../bloom_database.dart';

/// Migraciones versionadas de BLOOM.
///
/// Cada paso transforma el esquema de la versión `v` a `v + 1`. Al añadir una
/// columna o tabla en el futuro: incrementa `schemaVersion` y registra aquí el
/// paso correspondiente; nunca modifiques pasos ya publicados.
abstract final class BloomMigrations {
  static Future<void> migrate(
    BloomDatabase db,
    Migrator migrator,
    int from,
    int to,
  ) async {
    for (var version = from; version < to; version++) {
      await _migrateStep(db, migrator, version);
    }
  }

  /// Ejecuta el paso `from -> from + 1`.
  static Future<void> _migrateStep(
    BloomDatabase db,
    Migrator migrator,
    int from,
  ) async {
    switch (from) {
      // Próximas versiones: añade aquí `case 1:` con el paso 1 -> 2.
      default:
        throw StateError(
          'No existe una migración registrada de la versión $from '
          'a ${from + 1}.',
        );
    }
  }
}
