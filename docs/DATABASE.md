# Base de datos de BLOOM

Motor: **SQLite** mediante **Drift** (`drift` 2.36 + `drift_flutter` 0.3.1).
Archivo: `bloom.sqlite` en el directorio de documentos de la app
(`driftDatabase(name: 'bloom')`). En pruebas se usa `NativeDatabase.memory()` y
`NativeDatabase(archivo)`.

- `schemaVersion = 1`.
- `PRAGMA foreign_keys = ON` en `beforeOpen`.
- Fechas: enteros epoch en milisegundos (UTC).
- Booleanos: enteros 0/1 gestionados por Drift.
- Todas las consultas usan parámetros de Drift/SQLite; no hay concatenación de
  valores en SQL.

## 1. Tablas

### `songs`

| Columna | Tipo | Notas |
|---|---|---|
| `id` | INTEGER PK AUTOINCREMENT | Identidad persistente. |
| `source_id` | TEXT UNIQUE NOT NULL | `_ID` actual de MediaStore. |
| `content_uri` | TEXT NOT NULL | URI `content://` actual. |
| `title` | TEXT NOT NULL | Título o nombre de archivo si faltaba. |
| `artist` | TEXT NOT NULL | Artista o `Artista desconocido`. |
| `album`, `album_artist` | TEXT NULL | Nulos si no hay dato real. |
| `file_name` | TEXT NULL | Nombre de archivo (respaldo y formato). |
| `duration_ms` | INTEGER NULL | Duración en ms. |
| `mime_type` | TEXT NULL | MIME de MediaStore. |
| `codec` | TEXT NULL | Códec de audio verificado (`audio/flac`, `audio/mpeg`, …). |
| `bitrate_bps` | INTEGER NULL | Bitrate real; nunca inventado. |
| `sample_rate_hz` | INTEGER NULL | Frecuencia real. |
| `bit_depth` | INTEGER NULL | Solo si se verifica (FLAC/WAV). |
| `channels` | INTEGER NULL | Canales reales. |
| `file_size`, `modified_at` | INTEGER NULL | Control de cambios y huella. |
| `album_art_uri` | TEXT NULL | URI de álbum de MediaStore (referencia). |
| `play_count` | INTEGER DEFAULT 0 | Reproducciones válidas. |
| `last_played_at` | INTEGER NULL | Última reproducción válida. |
| `is_available` | BOOLEAN DEFAULT true | `false` si el archivo desapareció. |

Índices: `idx_songs_title_artist (title, artist)` e
`idx_songs_available_title (is_available, title)`.

### `playlists`

`id` PK, `name` (normalizado, no vacío), `created_at`, `updated_at`,
`is_pinned` (default false), `pinned_position` (NULL si no está fijada).

### `playlist_tracks`

`id` PK, `playlist_id` → `playlists.id` (`ON DELETE CASCADE`), `song_id` →
`songs.id` (`ON DELETE CASCADE`), `position`, `added_at`.
Restricción única `(playlist_id, song_id)` e índice
`idx_playlist_tracks_playlist (playlist_id, position)`.
Las canciones nunca se guardan como texto/JSON: la relación es una tabla
intermedia y el orden es `position` (se renumera al quitar canciones).

### `search_history`

`id` PK, `query`, `created_at`. Índice por `created_at`.
Lógica: se ignora una consulta vacía o solo con espacios; si coincide con la
última entrada no se duplica; se conservan como máximo 30 entradas recientes.

### `playback_history`

`id` PK, `song_id` → `songs.id` (`ON DELETE SET NULL`), `playlist_id` →
`playlists.id` (`ON DELETE SET NULL`), `started_at`, `listened_ms`
(default 0), `completed` (default false), `counted_as_play` (default false).
Índices por `song_id` y `playlist_id`.

Cada sesión de pista (inicio, cambio de pista, repetición de una sola pista)
crea una fila. Una sola vez por sesión, al cruzar el umbral, se marca
`counted_as_play = 1` y se incrementa `songs.play_count`/`last_played_at` en la
misma transacción. Las sesiones no válidas permanecen como historial de
actividad sin contar.

### `app_preferences`

`key` TEXT PK, `value` TEXT, `updated_at` INTEGER. Permite añadir claves nuevas
sin cambiar el esquema. Claves usadas actualmente:

- `playback.repeat_mode`: `off` | `all` | `one`.
- `playback.shuffle`: `true` | `false`.
- `playback.last_state`: JSON con `canonicalIds`, `effectiveIds`,
  `currentTrackId`, `positionMs`, `origin`, `playlistId`.
- `library.last_updated_at`: epoch ms del último escaneo.

## 2. Reglas y transacciones

- **Sincronización de escaneo** (`DriftMusicLibraryRepository.applyScan`):
  una transacción recorre las pistas detectadas, inserta nuevas, actualiza las
  existentes conservando `id`, `play_count` y `last_played_at`, revincula por
  huella cuando una fila no disponible coincide en título, artista, duración y
  tamaño (caso de `_ID` reasignado) y marca `is_available = 0` en las que ya no
  aparecen. Nunca se borran filas de canciones.
- **Límite de dos playlists fijadas** (`PlaylistsDao.pinPlaylist`): dentro de
  una transacción se cuentan las fijadas; si ya hay dos se lanza
  `PinLimitReachedException` y no se modifica nada. Al fijar se asigna el primer
  hueco libre (`pinned_position` 0 o 1). Desfijar libera el hueco.
- **Alta/baja de canciones en playlists**: transacciones que calculan la última
  posición, ignoran duplicados y actualizan `updated_at`; al quitar se renumeran
  las posiciones restantes.
- **Eliminar playlist**: `ON DELETE CASCADE` borra `playlist_tracks`; las
  canciones y las estadísticas se conservan; `playback_history.playlist_id`
  pasa a `NULL` (`SET NULL`).
- **Reproducción válida** (`PlaybackDao.countValidPlay`): transacción que
  comprueba que la sesión no se haya contado, actualiza el historial e
  incrementa el contador de la canción. Es idempotente por sesión.
- **Historial de búsquedas** (`SearchDao.addQuery`): transacción con
  deduplicación consecutiva y recorte a 30 entradas.
- **Repositorios reactivos**: `watch()` de Drift para canciones, conteos,
  biblioteca, playlists, pistas, historial y resumen/top de Inicio (se
  reconsultan al cambiar cualquiera de las tablas implicadas mediante
  `customSelect` con `readsFrom`).

## 3. Rendimiento

- Listas perezosas (`ListView.builder`) y consultas con `LIMIT` (8 en Inicio,
  6 en más escuchadas, 50 en búsqueda).
- Sin N+1 en resúmenes de playlists: una consulta de pistas para todas las
  playlists y composición en memoria.
- Búsqueda con `LIKE` parametrizado, `LOWER()` y escape de `%`, `_` y `\`
  (`ESCAPE '\'`). Para el volumen inicial es suficiente; FTS5 queda como
  posible evolución futura.
- El escaneo es incremental: no vuelve a analizar metadatos técnicos de pistas
  cuyo `modified_at` y tamaño no cambiaron (si ya tenían datos técnicos).

## 4. Migraciones

`BloomMigrations.migrate(db, migrator, from, to)` recorre versiones
`v → v+1` y lanza `StateError` si falta un paso. Para añadir un cambio:

1. Modifica las tablas/DAOs y las consultas.
2. Incrementa `schemaVersion` en `BloomDatabase`.
3. Añade un `case` en `BloomMigrations._migrateStep` con el paso `from → from+1`
   usando el `Migrator` de Drift (nunca modificar pasos ya publicados).
4. Añade pruebas de actualización desde la versión anterior.

En la versión 1 no hay pasos de actualización: la base se crea con
`migrator.createAll()`.
