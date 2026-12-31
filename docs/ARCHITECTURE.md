# Arquitectura de BLOOM

## 1. Visión general

BLOOM es un **monolito modular por funcionalidades**. Todo el código de
aplicación es Dart (Flutter); Kotlin se limita a la integración con Android que
Dart no puede resolver con fiabilidad (permisos, `MediaStore`, metadatos
técnicos y portadas embebidas). No hay microservicios, backend ni procesos
externos.

```
lib/
  main.dart                  Arranque: DB, audio_service, ProviderScope
  app/
    bloom_app.dart           MaterialApp, tema, rutas
    app_shell.dart           Contenido + reproductor compacto + 2 píldoras
    app_router.dart          Rutas: reproductor, detalle de playlist, añadir canciones
    app_theme.dart           Paleta, tipografía Inter, estilos Material
    app_providers.dart       Proveedores base (DB, repositorios, plataforma)
    app_initializer.dart     Inicialización de audio_service + handler
    app_tabs.dart            Pestaña seleccionada
  core/
    constants/app_constants.dart
    errors/app_exceptions.dart
    utils/formatters.dart
  database/
    bloom_database.dart      @DriftDatabase, schemaVersion, migración
    tables/tables.dart       Definición de tablas e índices
    daos/                    SongsDao, PlaylistsDao, SearchDao, PlaybackDao, PreferencesDao
    migrations/bloom_migrations.dart
  features/
    home/                    domain/ (HomeRepository, PopularityService), data/, presentation/
    music_library/           domain/ (Song, MusicLibraryRepository, AudioLibraryScanner), data/, presentation/
    playlists/               domain/ (Playlist, PlaylistRepository), data/, presentation/
    search/                  domain/ (SearchRepository), data/, presentation/
    settings/                domain/ (PreferencesRepository), data/, presentation/
    player/                  domain/ (PlaybackController, tracker, formatos, cola),
                             data/ (BloomAudioHandler), presentation/
  platform/
    audio_technical_metadata_reader.dart
    android/
      bridge/media_channel.dart
      audio_library/         AndroidDeviceAudioLibrary + contratos
      metadata/              AndroidAudioTechnicalMetadataReader
  shared/widgets/            Artwork, PlaylistCover, SongTile, EmptyState
```

## 2. Capas y reglas de dependencia

1. **Presentación** (`presentation/`, `shared/widgets/`, `app/`):
   widgets y proveedores de Riverpod. No contiene SQL ni llama a `just_audio`.
   Usa entidades de dominio y contratos.
2. **Dominio** (`domain/` de cada feature y `core/`): entidades, contratos de
   repositorio, reglas puras (umbral de reproducción, clasificación de
   popularidad, orden de cola, etiquetas de formato, validación de nombres).
   No depende de Flutter ni de Drift.
3. **Datos** (`data/`): repositorios Drift que implementan los contratos de
   dominio y mapean filas a entidades. `BloomAudioHandler` implementa la
   reproducción real.
4. **Plataforma** (`platform/`, Kotlin en `android/`): acceso a Android.
   `DeviceAudioLibrary` y `AudioTechnicalMetadataReader` son interfaces que
   permiten cambiar de implementación sin tocar la interfaz.

Dependencias entre funcionalidades (siempre hacia contratos):

- `home` depende de `music_library` y `playlists` (entidades y repositorios).
- `search` depende de `music_library` y `playlists`.
- `player` depende de `music_library` (pista), `settings` (`PreferencesRepository`)
  y `platform` (`ArtworkProvider`). Su presentación la consumen todas.
- `music_library` depende de `settings` (`PreferencesRepository`) solo para
  guardar la fecha del último escaneo.
- `settings` usa `PlaybackController` a través de Riverpod para repetir y
  aleatorio.

## 3. Gestión de estado e inyección (Riverpod)

- `app_providers.dart` expone proveedores base: base de datos, canal nativo,
  biblioteca del dispositivo, lector de metadatos, portadas, repositorios y el
  escáner. `databaseProvider` y `playbackControllerProvider` se sobrescriben en
  `main` (instancia real) y en pruebas (base en memoria y reproductor simulado).
- Cada funcionalidad declara sus proveedores derivados:
  - `availableSongsProvider`, `availableSongCountProvider`,
    `libraryControllerProvider` (permisos + escaneo).
  - `homeOverviewProvider`, `topPlayedProvider`, `homeSongsProvider`.
  - `playlistsProvider`, `playlistTracksProvider(id)`.
  - `searchControllerProvider`, `searchHistoryProvider`.
  - `playbackControllerProvider`, `playbackStateProvider` y selectores
    `currentSongIdProvider` / `isPlayingProvider` para evitar reconstruir
    listas en cada tick de posición.
  - `packageInfoProvider`.
- `LibraryController` (Notifier) coordina permisos y escaneo con estados
  explícitos: permiso, escaneando, error, inicializado.
- `SearchController` (Notifier) aplica debounce de 300 ms, descarta respuestas
  obsoletas con un contador de peticiones y guarda la búsqueda en SQLite.
- `PlaybackNotifier` refleja el `Stream<PlaybackState>` del controlador; toda
  la interfaz lee el mismo estado.

## 4. Navegación y overlay flotante

- `AppShell` contiene un `Stack`:
  - `Positioned.fill → SafeArea → IndexedStack` con las cinco secciones; el
    contenido ocupa toda la pantalla y conserva estado y scroll entre pestañas.
  - `Positioned(bottom) → SafeArea → Padding → Column` con el `MiniPlayer` (si
    hay pista) y `BloomFloatingNavigation`. El overlay no pinta ningún fondo
    exterior: entre las píldoras se ve el contenido que pasa por detrás.
- `BloomFloatingNavigation` (`lib/shared/widgets/bloom_floating_navigation.dart`)
  es el componente compartido por `AppShell` y `FullPlayerPage`: píldora
  principal (Inicio, Música, Playlists, Buscar) y píldora circular de Ajustes
  (64 dp de alto, 64 dp de ancho, separación de 14 dp). Actualiza
  `selectedTabProvider` y admite un callback `onTabSelected`.
- Cada píldora usa `BloomFloatingSurface`: `ClipRRect` + `BackdropFilter`
  (sigma 10) + fondo blanco translúcido (~92 % de opacidad), borde fino y
  sombra discreta. El desenfoque se aplica solo dentro de cada superficie,
  nunca a toda la barra ni al Scaffold. El `MiniPlayer` conserva su fondo
  blanco opaco y su altura de 64 dp, con 16 dp de separación respecto a las
  píldoras.
- `BloomFloatingNavigationMetrics` centraliza las medidas del overlay y calcula
  el padding inferior que reservan las listas desplazables (Home, Música,
  Playlists, Buscar y Ajustes) para que la última fila pueda quedar por encima
  de las píldoras.
- Con el teclado abierto (`MediaQuery.viewInsetsOf(context).bottom > 0`) el
  overlay se oculta y vuelve a aparecer al cerrarlo.
- `FullPlayerPage` usa dos bloques independientes: `PlayerCard`
  (`player_widgets/player_card.dart`: encabezado REPRODUCIENDO, portada,
  título/artista, slider, tiempos, técnica centrada y controles con scroll
  interno adaptable) y, debajo con 20 dp de separación, la misma
  `BloomFloatingNavigation`. Al elegir una pestaña desde el reproductor
  completo se actualiza `selectedTabProvider` y se cierra la ruta, volviendo a
  `AppShell` con la reproducción intacta. Sin pista, la tarjeta muestra el
  estado vacío y la navegación sigue visible.
- El reproductor compacto, el reproductor completo, la notificación y Ajustes
  consumen el mismo `playbackStateProvider`/`playbackControllerProvider`; no
  existe estado paralelo de reproducción, cola, repetición o aleatorio.
- Rutas con `Navigator` y `onGenerateAppRoute`:
  - `/` (`AppShell` en una `PageRouteBuilder` sin transición visual, para que
    la ruta del reproductor pueda coordinar su `secondaryAnimation`),
  - `/player` (`PageRouteBuilder` de 400 ms de entrada y 380 ms de salida con
    `Curves.easeInOutCubic` y un `FadeTransition` discreto; sin
    `FadeUpwards` ni desplazamiento vertical),
  - `/playlist` (argumento `int` id),
  - `/playlist/add-songs` (argumento `int` id).
- El botón atrás de Android cierra el reproductor o el detalle y vuelve a la
  pestaña anterior del shell.

### Player Shared Element Transition

- **Hero tag:** `BloomPlayerHeroTags.surface` (`ValueKey('bloom.player.surface')`),
  único en cada ruta. El Hero comparte solo la superficie decorativa, nunca el
  contenido.
- **Origen y destino:** `MiniPlayer` (`MiniPlayer` de 64 dp, radio 32, fondo
  `BloomColors.surface` y sombra) y `PlayerCard` (radio 26, fondo
  `BloomColors.subtle`, borde `BloomColors.border`). Ambos envuelven la
  superficie en `Hero` dentro de un `Stack`; los textos, la portada y los
  controles quedan fuera del vuelo.
- **Shuttle builder:** `BloomPlayerHeroFlight.shuttleBuilder` usa
  `AnimatedBuilder` sobre la animación de la ruta e interpreta
  `HeroFlightDirection.push` (píldora → tarjeta) y `pop` (tarjeta → píldora).
  Interpola radio, color de fondo, borde y sombra (la sombra de la píldora se
  desvanece hasta desaparecer en la tarjeta). La superficie en vuelo se
  identifica con la clave `player-hero-flight-surface`.
- **Geometría:** `BloomPlayerHeroFlight.rectTween` devuelve un
  `MaterialRectArcTween` para recorrer el arco de material entre el
  rectángulo de origen y el destino.
- **Animación del contenido:** el contenido del `MiniPlayer` se desvanece con
  la `secondaryAnimation` de la ruta del shell (permanece en el árbol con
  opacidad 0 al completarse la expansión); `BloomPlayerReveal` aplica al
  contenido de `PlayerCard` un fundido y una escala de 0.97 → 1.0 según la
  `animation` de su ruta, con un intervalo posterior al inicio del vuelo para
  que primero crezca la superficie.
- **Inverso y botón atrás:** `Navigator.maybePop`, el botón `player-back` y el
  gesto/atrás de Android reproducen el vuelo inverso tarjeta → píldora. Elegir
  una pestaña en `BloomFloatingNavigation` desde el reproductor actualiza
  `selectedTabProvider`, cierra la ruta con la misma animación inversa y
  conserva reproducción, cola y estado de `AppShell`; la navegación flotante
  queda fuera del Hero.
- **Degradación:** sin pista de origen (ruta `/player` directa) no hay vuelo
  Hero y se usa la transición de página; con `MediaQuery.disableAnimationsOf`
  se omiten Hero y animaciones de contenido, y el reproductor abre/cierra sin
  vuelo. Las pulsaciones repetidas en el `MiniPlayer` se ignoran si su ruta ya
  no es la actual, y los botones internos de play/pausa y siguiente no abren la
  ruta.

## 5. Flujo de datos de la biblioteca

```
MediaStore.Audio (Kotlin)
   │ scanAudio()
   ▼
AudioLibraryScanner ──► AudioTechnicalMetadataReader (solo nuevas/modificadas)
   │                      AudioMetadataCache nativa para portadas
   ▼
MusicLibraryRepository.applyScan()  (transacción SQLite)
   │
   ├─ upsert por source_id conservando id/play_count/last_played_at
   ├─ revinculación por huella si MediaStore cambió el _ID
   └─ marcar is_available = 0 en las ausentes
   │
   ▼
Consultas reactivas Drift (watch) ──► providers ──► widgets
```

## 6. Decisiones arquitectónicas destacadas

| Decisión | Motivo |
|---|---|
| Un único `BloomAudioHandler` que implementa `AudioHandler` y `PlaybackController` | Evita duplicar lógica entre notificación, reproductor compacto y pantalla completa. |
| Orden aleatorio propio (no `shuffleMode` de just_audio) | Permite exponer una cola efectiva coherente en la UI y conservar la pista actual al activar/desactivar. |
| Repetición con `LoopMode` de just_audio (off/all/one) y pausa explícita al completar la cola | `just_audio` mantiene `playing = true` al completar; pausar deja el estado real y evita sesiones fantasma. |
| Reproducción válida en `PlaybackSessionTracker` puro | Regla de dominio comprobable sin motor de audio y configurable. |
| Popularidad en `PopularityService` puro + consultas SQL reales | Orden determinista y testeable; nunca datos aleatorios. |
| Historial y preferencias en SQLite | Requisito de persistencia local; no se usa almacenamiento clave-valor del sistema como base de datos. |
| Bloqueo de recarga de cola (`_loadingQueue`) | `just_audio` emite índices transitorios al reemplazar la cola; se ignoran para no cerrar sesiones ni persistir pistas erróneas. |
| `BloomNotificationControls` + `customAction` en el handler | Los controles personalizados de la notificación (aleatorio y repetición) se construyen en un único lugar y delegan en `toggleShuffle()`/`cycleRepeat()` del mismo handler; sin lógica duplicada. |
| Overlay flotante con `Stack` y `BackdropFilter` por píldora | Permite que el contenido pase por detrás de las píldoras sin pintar un panel inferior; el desenfoque se limita a cada superficie para no afectar al rendimiento del scroll. |
| Publicación de estado al sistema limitada a ~2 Hz para posición | Evita descartes de notificaciones por rate limit de Android; los cambios de estado se publican de inmediato. |
| Portada cacheada por `songId + modifiedAt` | Si el archivo cambia, la carátula se vuelve a extraer; si no, se reutiliza la caché nativa. |
| `material_ui` en lugar de `flutter/material.dart` | Flutter 3.50 marca `package:flutter/material.dart` como deprecado. |
| Sin interfaces que solo reenvíen llamadas | Los contratos existen donde hay una frontera real (persistencia, plataforma, motor de audio). |

## 7. Manejo de errores

- Errores de dominio explícitos: `PinLimitReachedException`,
  `InvalidPlaylistNameException`, `SongUnavailableException`,
  `AudioLibraryException`.
- Los repositorios convierten fallos en `Future` rechazadas (métodos `async`),
  no en excepciones síncronas inesperadas.
- La UI captura errores de operaciones (crear/renombrar/eliminar/fijar, añadir
  o quitar canciones) y muestra mensajes con `SnackBar`.
- `PlaybackState.errorMessage` comunica fallos de carga del motor sin romper la
  navegación.
- Los metadatos técnicos y portadas nunca lanzan hacia la UI: ante cualquier
  fallo devuelven vacío/`null` y la interfaz muestra "Información técnica no
  disponible" o la portada neutral.
