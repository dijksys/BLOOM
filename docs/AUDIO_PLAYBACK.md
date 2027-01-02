# Reproducción de audio en BLOOM

## 1. Componentes

| Componente | Responsabilidad |
|---|---|
| `just_audio` (`AudioPlayer`) | Motor real: carga de `content://` locales, cola, reproducción, pausa, búsqueda, progreso y repetición. |
| `audio_service` (`BloomAudioHandler`) | Servicio en primer plano, sesión multimedia, notificación, controles del sistema, pantalla apagada y eliminación de la tarea reciente. |
| `audio_session` | Configuración de uso como música, interrupciones y evento `becomingNoisy` (auriculares desconectados). |
| `BloomAudioHandler` | Único servicio de aplicación: cola, índice, origen, repetición, aleatorio, estadísticas, portada de la notificación y persistencia. |
| `PlaybackController` | Contrato que consume la interfaz (`playQueue`, `play`, `pause`, `next`, `previous`, `seek`, `setRepeat`, `cycleRepeat`, `setShuffle`, `toggleShuffle`, `stateStream`). |

Solo existe **un** `AudioPlayer` y **un** `BloomAudioHandler` por proceso. Se
crean en `app_initializer.dart` y se inyectan con `playbackControllerProvider`
desde `main.dart`; ninguna pantalla crea su propio reproductor.

## 2. Inicialización

1. `WidgetsFlutterBinding.ensureInitialized()`.
2. Se abre `BloomDatabase.defaults()`.
3. `AudioService.init<BloomAudioHandler>(...)` con:
   - `androidNotificationChannelId: 'com.bloom.bloom.playback'`
   - `androidNotificationChannelName: 'Reproducción'`
   - `androidNotificationOngoing: false`
   - `androidStopForegroundOnPause: false` (permite reanudar desde la
     notificación en segundo plano sin excepciones de reinicio de FGS)
   - intervalos de avance/retroceso de 10 s.
4. `handler.initialize()`:
   - configura `AudioSessionConfiguration.music()` y escucha
     `becomingNoisyEventStream` (pausa) e `interruptionEventStream`
     (`pause`/`unknown` → pausa; `duck` lo gestiona el enfoque de audio).
   - carga repetición y aleatorio de `app_preferences`.
   - restaura la última sesión (cola canónica y efectiva, pista actual,
     posición, origen y playlist) **en pausa**, solo si la pista sigue
     disponible. Si el estado guardado es inválido o la pista ya no existe, se
     ignora.

## 3. Estado compartido

`PlaybackState` contiene: pista actual (`PlaybackTrack`), cola efectiva, índice,
`playing`, `buffering`, posición, duración, modo de repetición, aleatorio,
origen (`home`, `music`, `playlist`, `search`), id de playlist si aplica y
mensaje de error.

- `PlaybackNotifier` se suscribe a `stateStream` y expone `playbackStateProvider`.
- `currentSongIdProvider` e `isPlayingProvider` son selectores para que las
  listas no se reconstruyan en cada tick de posición.
- El reproductor completo, el compacto, las listas y Ajustes leen el mismo
  estado; los cambios hechos desde la notificación o el sistema se reflejan en
  todos.

## 4. Cola, aleatorio y repetición

- **Cargar cola** (`playQueue`): guarda la cola canónica, el origen y la
  playlist; si el aleatorio está activo, calcula un orden efectivo con la pista
  seleccionada primero y el resto barajado; carga las fuentes
  (`AudioSource.uri(contentUri)`) en `just_audio` y empieza a reproducir.
- **Aleatorio** (`setShuffle`): activa/desactiva sin tocar la repetición.
  Reconstruye el orden efectivo conservando pista y posición; la cola canónica
  se conserva para poder volver al orden original. La pista actual sigue siendo
  la misma y la sesión de escucha no se reinicia.
- **Repetición** (`setRepeat` / `cycleRepeat`): `off` → `all` → `one` → `off`.
  Se traduce a `LoopMode.off/all/one` de `just_audio` y se refleja en
  `PlaybackState.repeatMode` y en la notificación (`AudioServiceRepeatMode`).
- **Siguiente / anterior**: se calculan índices explícitos con
  `nextTrackIndex`/`previousTrackIndex` (con `all` se envuelve la cola; con
  `one`, "siguiente" avanza si existe pista siguiente). "Anterior" reinicia la
  pista si se lleva más de 3 s.
- **Fin de la cola**: con `off`, `just_audio` emite `completed` manteniendo
  `playing = true`; el handler finaliza la sesión como completada, pausa el
  motor y deja el estado en pausa al final. Pulsar reproducir de nuevo busca el
  inicio de la pista actual y reproduce.
- **Fin de pista con `one`/`all`**: el bucle lo resuelve `just_audio`; el
  tracker detecta el reinicio de posición (caída desde el final) o el cambio de
  índice para abrir una nueva sesión de escucha.

## 5. Progreso

- La posición y la duración provienen de `positionStream` y `durationStream`
  de `just_audio`; no existe un temporizador paralelo.
- El slider del reproductor completo usa la posición del estado; mientras se
  arrastra muestra un valor local y al soltar llama a `seek`.
- `seek` fija la última posición observada para que el salto no se cuente como
  tiempo escuchado.

## 6. Estadísticas de reproducción

- **Regla de dominio** (`PlaybackTrackerConfig` / `PlaybackSessionTracker`):
  - canción normal o duración desconocida: **30 s** escuchados;
  - canción corta (≤ 60 s): **50 %** de su duración (nunca más de 30 s);
  - el umbral es configurable (`minListened`, `shortTrackMaxDuration`,
    `shortTrackFraction`).
- Solo suma tiempo real: deltas de posición positivos y ≤ 2 s mientras
  `playing` y el estado no es `completed`. Pausas, reanudaciones, saltos hacia
  adelante o atrás no suman.
- Cada sesión de pista crea una fila en `playback_history`. Al cruzar el umbral
  por primera vez se llama a `PlaybackDao.countValidPlay`, que en una
  transacción marca `counted_as_play`, actualiza `listened_ms`/`completed` e
  incrementa `songs.play_count` y `songs.last_played_at`. Una sesión no puede
  contarse dos veces.
- Al pausar, cambiar de pista o cada ~5 s se actualiza `listened_ms`; el
  historial conserva también sesiones no válidas con `counted_as_play = 0`.
- La portada/notificación y la cola pueden reconstruirse sin afectar al
  contador porque el estado de la sesión vive en el handler, no en widgets.

## 7. Notificación y controles del sistema

- `audio_service` recibe `playbackState` con **cinco controles** construidos por
  `BloomNotificationControls.build(...)` en este orden:
  1. Anterior (`MediaControl.skipToPrevious`).
  2. Aleatorio (`MediaControl.custom`, nombre `bloom.toggleShuffle`).
  3. Reproducir/Pausar (`MediaControl.play` / `MediaControl.pause`).
  4. Repetición (`MediaControl.custom`, nombre `bloom.cycleRepeat`).
  5. Siguiente (`MediaControl.skipToNext`).
- `androidCompactActionIndices` es `[0, 2, 4]` (anterior, reproducir/pausar,
  siguiente) en Android 13+ (API 33+). En Android 12L y anteriores se usa
  `[0, 1, 2]` porque audio_service solo añade a la notificación los controles
  nativos; unos índices 0/2/4 desbordarían las acciones nativas. El nivel de
  API se obtiene una vez por el canal `com.bloom.bloom/media` (`androidSdkInt`).
- **Acciones personalizadas** (`BloomAudioHandler.customAction`):
  - `bloom.toggleShuffle` → `toggleShuffle()`.
  - `bloom.cycleRepeat` → `cycleRepeat()`.
  - Cualquier otro nombre se delega en `super.customAction`.
  Ambos métodos son los mismos que usa la interfaz Flutter: actualizan el
  estado en memoria, la cola efectiva si procede (conservando pista y
  posición), persisten la preferencia en `app_preferences`, emiten
  `PlaybackState` a Flutter y publican el nuevo estado a audio_service. No hay
  estado local en la notificación ni lógica duplicada.
- **Iconos de acción** (vectoriales blancos, 24 dp, fondo transparente, sin
  contenedor): `drawable/ic_bloom_shuffle`, `drawable/ic_bloom_shuffle_on`
  (con punto de activo), `drawable/ic_bloom_repeat` (desactivada),
  `drawable/ic_bloom_repeat_on` (toda la cola) e
  `drawable/ic_bloom_repeat_one` (una canción). El icono y la etiqueta se
  eligen según el estado real: `Aleatorio desactivado` / `Aleatorio activado` y
  `Repetición desactivada` / `Repetir toda la cola` / `Repetir una canción`.
- `mediaItem` se actualiza en cada cambio de pista con título, artista, álbum,
  duración y `artUri` cuando existe portada (`file://` de la caché nativa).
- La cola (`queue`) se publica al cargar/reordenar para que el sistema muestre
  las pistas correctas en Android Auto/controles.
- La publicación al sistema se limita a ~2 Hz cuando solo cambia la posición;
  cualquier cambio de estado/pista/arte se publica de inmediato. Así se evita
  el límite de notificaciones de Android (se observó
  `NotificationService: Package enqueue rate` antes de aplicar el límite).
- La notificación usa `MediaStyle` del sistema (Android decide el aspecto
  final). Con portada embebida, el sistema la muestra como fondo/arte de la
  tarjeta multimedia. El encabezado visible de la tarjeta multimedia
  (`REPRODUCIENDO` en la app) está controlado por Android System UI en la
  notificación; BLOOM no lo fuerza ni lo introduce en el título/artista.
- **Selector de salida nativo:** no se sustituye la sesión multimedia ni se
  añade un botón falso. Android muestra su selector de salida (en el Moto G34
  con Android 15 y locale es-ES aparece como «Este teléfono»), que sigue siendo
  el control nativo de enrutamiento para altavoz, auriculares Bluetooth, etc.
- **Vista compacta/expandida y limitaciones de System UI:** Android 13+
  construye la tarjeta multimedia a partir de `PlaybackState` y sus acciones
  personalizadas; el fabricante decide la disposición final. En el Moto G34
  (Android 15) la tarjeta muestra el botón grande de reproducir/pausar, los
  controles anterior/siguiente junto a la barra de progreso y aleatorio/
  repetición al final; los cinco controles quedan visibles y funcionales. No se
  observó una vista compacta separada con solo tres botones porque Android 15
  usa la tarjeta multimedia del sistema. No se usan `RemoteViews` ni
  `DecoratedMediaCustomViewStyle`.
- **Icono pequeño de la notificación:** `AudioServiceConfig.androidNotificationIcon`
  se fija en `'drawable/ic_stat_bloom'` (marca blanca monocromática con fondo
  transparente, generada desde `BLOOM.png`). No se usa `mipmap/ic_launcher` ni
  el icono de Flutter. La portada de la canción sigue viniendo de `artUri` y no
  se sustituye por el logo.

## 8. Enfoque de audio, interrupciones y auriculares

- `AudioSessionConfiguration.music()` y el enfoque gestionado por
  `just_audio`/`audio_session`.
- `becomingNoisyEventStream` → `pause()` (desconexión de auriculares).
- `interruptionEventStream`: en `begin` con tipo `pause` o `unknown` → pausa.
- Limitación de verificación: no se pudo probar físicamente la desconexión de
  auriculares/Bluetooth en el dispositivo (no había ninguno conectado y el
  entorno no permite inyectar el evento). La lógica está implementada y
  aislada en `_configureAudioSession`.

## 9. Persistencia de la sesión

En `app_preferences['playback.last_state']` se guarda un JSON con la cola
canónica, la cola efectiva, la pista actual, la posición, el origen y la
playlist. Se actualiza al cambiar de pista, pausar, buscar, cambiar
repetición/aleatorio y cada ~5 s de escucha. Al reiniciar se restaura en pausa;
no se intenta reanudar automáticamente ni recuperar estados imposibles (si la
pista ya no está disponible, no se restaura).

## 10. Servicio Android

- `MainActivity` extiende `com.ryanheise.audioservice.AudioServiceActivity`.
- `com.ryanheise.audioservice.AudioService` declarado con
  `foregroundServiceType="mediaPlayback"` y filtro
  `android.media.browse.MediaBrowserService`.
- `MediaButtonReceiver` para botones multimedia.
- Permisos: `WAKE_LOCK`, `FOREGROUND_SERVICE`,
  `FOREGROUND_SERVICE_MEDIA_PLAYBACK`.
- `onTaskRemoved` no detiene la reproducción (comportamiento por defecto de
  `BaseAudioHandler`): al retirar BLOOM de recientes, el servicio continúa si
  Android mantiene el proceso. Si el usuario fuerza la detención desde Ajustes o
  el sistema mata el proceso, la reproducción se detiene; eso está fuera del
  control de la app.

### Home Widget y reproductor flotante: misma MediaSession

- El widget nativo 2 × 1 es solo informativo y `BloomPlayerOverlayActivity`
  añade los controles Anterior, Play/Pausa y Siguiente. Ninguno crea un segundo
  `AudioPlayer`, una segunda cola ni una nueva `MediaSession`: se conectan a
  `com.ryanheise.audioservice.AudioService` con
  `MediaBrowserCompat`/`MediaControllerCompat`.
- Los controles del overlay llaman a `transportControls.skipToPrevious()`,
  `play()/pause()` y `skipToNext()`; esas órdenes llegan al mismo
  `BloomAudioHandler` que gestiona repetición, aleatorio, índices, fin de cola
  y estadísticas.
- El widget recibe de Flutter una instantánea ligera mediante `home_widget`
  (`bloom_*` en `HomeWidgetPreferences`) que solo incluye identidad, portada,
  duración y texto técnico; ni la posición ni el estado play/pausa se publican
  en cada tick ni reconstruyen el widget.
- El overlay lee metadata/PlaybackState en tiempo real y usa la misma sesión
  para el progreso y `seekTo`; cerrar el overlay no pausa, no modifica la cola
  y no destruye la sesión.
- La notificación, el widget, el overlay y Flutter siguen reflejando el mismo
  estado; no existe un motor de audio paralelo.

## 11. Verificación física (Moto G34 5G, Android 15 / API 35)

Comprobado en el dispositivo con audio real:

- Reproducción de MP3, FLAC, WAV, AAC/M4A y Opus de MediaStore.
- Pausa/reanudación, siguiente/anterior, repetición (off/all/one) y aleatorio
  desde el reproductor completo, el compacto y el sistema.
- Conteo de reproducción válida una sola vez (umbral de 30 s y de canciones
  cortas), incremento de `play_count` y `last_played_at`, historial en SQLite.
- Pantalla apagada: la sesión sigue `PLAYING` y la posición avanza.
- Otra app en primer plano: la reproducción continúa y al volver a BLOOM la
  interfaz está sincronizada con la pista actual.
- Controles de la notificación (pausa y siguiente) y órdenes multimedia del
  sistema (`cmd media_session dispatch next|pause|play`) con pantalla apagada.
- Retirar BLOOM de la lista de recientes: el proceso y la sesión siguen activos
  y la posición avanza.
- Notificación con portada embebida, título y artista actualizados.
- Al finalizar la cola sin repetición, estado en pausa y botón de reproducir.

- Widget 2 × 1 nativo informativo (portada, título, artista) y overlay
  flotante con Anterior, Play/Pausa, Siguiente, progreso, seek y calidad
  técnica sincronizados con la misma sesión, incluso con `MainActivity`
  retirada de Recientes.

No verificado físicamente: desconexión de auriculares/Bluetooth y controles en
una pantalla de bloqueo con PIN (el dispositivo no tiene bloqueo configurado).
