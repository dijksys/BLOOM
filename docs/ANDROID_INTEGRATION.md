# Integración con Android

## 1. Configuración de compilación

| Elemento | Valor |
|---|---|
| `applicationId` / `namespace` | `com.bloom.bloom` |
| `compileSdk` / `targetSdk` | 36 (valores por defecto de Flutter 3.50.4) |
| `minSdk` | 24 (Android 7.0) |
| Android Gradle Plugin | 9.3.1 |
| Gradle | 9.5.0 |
| Kotlin | 2.4.20 (soporte integrado de AGP 9 para `src/main/kotlin`) |
| Java / JVM target | 17 en compilación; se recomienda JDK 21 para ejecutar Gradle |
| Firma | Solo `debug` (no hay keystore ni claves en el repositorio) |

Archivos relevantes: `android/settings.gradle.kts`,
`android/app/build.gradle.kts`, `android/gradle/wrapper/gradle-wrapper.properties`,
`android/app/src/main/AndroidManifest.xml`.

## 2. Manifiesto

```xml
<uses-permission android:name="android.permission.READ_MEDIA_AUDIO" />
<uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE"
    android:maxSdkVersion="32" />
<uses-permission android:name="android.permission.WAKE_LOCK" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK" />
```

- `android:label="BLOOM"`, `android:icon="@mipmap/launcher_icon"` y
  `android:roundIcon="@mipmap/launcher_icon"` (el mismo recurso de marca).
- Actividad `.MainActivity` (extiende `AudioServiceActivity`), `launchMode="singleTop"`.
- Servicio `com.ryanheise.audioservice.AudioService` con
  `foregroundServiceType="mediaPlayback"` y filtro de `MediaBrowserService`.
- Receptor `com.ryanheise.audioservice.MediaButtonReceiver`.
- Tema de arranque y tema normal blancos, también en `values-night`.
- **Icono de launcher:** `@mipmap/launcher_icon` (adaptativo con fondo blanco
  `#FFFFFF`, foreground oscuro y capa `monochrome`; icono legado en
  `mipmap-*/launcher_icon.png`). Los antiguos `mipmap-*/ic_launcher.png` de
  Flutter fueron eliminados; `roundIcon` apunta al mismo `launcher_icon` para
  que el sistema y los fabricantes que lo consultan no usen otro icono. Ver
  [`BRAND.md`](BRAND.md).
- **Icono de notificación:** `drawable/ic_stat_bloom` (PNG monocromático blanco
  con transparencia en `drawable/` y `drawable-*dpi/`), configurado en
  `AudioServiceConfig.androidNotificationIcon`.

**No se declara ni solicita `MANAGE_EXTERNAL_STORAGE`.** No se piden permisos
de almacenamiento genéricos ni acceso a todos los archivos.

### Auditoría de iconografía en el panel de volumen

En el Moto G34 5G (Android 15 / API 35) el panel de volumen pertenece a
`com.android.systemui` (ventana `VolumeDialogImpl`, con integración de
`com.motorola.multivolume`). La sesión multimedia activa es única y pertenece a
`com.bloom.bloom`; al detener la app no queda ninguna sesión de BLOOM ni
duplicada. Los dos indicadores inferiores del panel son controles/indicadores
del sistema:

- la **nota musical** es el icono genérico del flujo `STREAM_MUSIC`;
- el **botón circular** con símbolo oscuro es un control del panel de volumen de
  SystemUI/Motorola (volumen adicional/efecto del sistema), no un recurso de
  BLOOM ni información de `ApplicationInfo` del paquete.

BLOOM no puede ni debe reemplazar esos indicadores de SystemUI. El icono que
Android obtiene del paquete (`android:icon` y `android:roundIcon`) y el icono
pequeño de la notificación (`drawable/ic_stat_bloom`) son los recursos propios
de BLOOM; el manifiesto fusionado y el APK compilado se verifican con
`aapt2`.

## 3. Permisos de audio

`MediaBridge.requiredPermission()` elige:

- API ≥ 33 (Android 13+): `READ_MEDIA_AUDIO`.
- API ≤ 32 (Android 12L y anteriores): `READ_EXTERNAL_STORAGE`.

Métodos del canal `com.bloom.bloom/media`:

| Método | Comportamiento |
|---|---|
| `checkPermission` | Devuelve `granted` o `denied`. |
| `requestPermission` | Lanza el diálogo del sistema y devuelve `granted`, `denied` o `permanentlyDenied` según `shouldShowRequestPermissionRationale`. |
| `openAppSettings` | Abre los ajustes de la app (`ACTION_APPLICATION_DETAILS_SETTINGS`), usado cuando el permiso quedó bloqueado. |

Flujo en Flutter (`LibraryController`):

1. `initialize()` comprueba el permiso al arrancar; si no está concedido lo
   solicita. Si se concede, escanea; si se deniega, Inicio muestra el estado
   vacío con explicación y acción.
2. `explore()` se usa para **Conceder permiso** / **Explorar biblioteca** /
   **Explorar nuevamente**. Si el permiso está bloqueado abre los ajustes del
   sistema y, si el usuario lo concede, escanea.
3. Si el usuario concede desde Ajustes y vuelve, pulsar de nuevo la acción
   vuelve a comprobar y escanea.

## 4. Descubrimiento con MediaStore

`MediaStoreScanner.kt` consulta
`MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)` (API 29+) o
`EXTERNAL_CONTENT_URI` (API < 29) con proyección de `_ID`, `TITLE`, `ARTIST`,
`ALBUM`, `ALBUM_ARTIST`, `DURATION`, `MIME_TYPE`, `DISPLAY_NAME`, `SIZE`,
`DATE_MODIFIED` y `ALBUM_ID`.

Filtros:

- `IS_MUSIC != 0`;
- `IS_PENDING = 0` en API 29+;
- en Kotlin se descartan además entradas cuyo MIME no empiece por `audio/` o
  cuyo tamaño sea ≤ 0.

No se incluyen vídeos ni imágenes. La URI de contenido se construye con
`ContentUris.withAppendedId`, y `modifiedAt` se convierte de segundos a
milisegundos.

Normalización en Dart (`AndroidDeviceAudioLibrary._mapScannedSong`):
`<unknown>` y cadenas vacías se convierten en `null`; título ausente →
nombre de archivo → `Audio sin título`; artista ausente →
`Artista desconocido`. La ruta absoluta nunca se usa como identidad.

## 5. Metadatos técnicos reales

Interfaz independiente: `AudioTechnicalMetadataReader.read(contentUri)` →
`AudioTechnicalMetadata(codec, bitrateBps, sampleRateHz, bitDepth, channels)`.
Implementación Android: `AndroidAudioTechnicalMetadataReader` sobre
`TechnicalMetadataReader.kt`:

1. **MediaExtractor**: primer track `audio/*` → MIME del códec, `KEY_SAMPLE_RATE`,
   `KEY_CHANNEL_COUNT`, `KEY_BIT_RATE`.
2. **MediaMetadataRetriever**: `METADATA_KEY_BITRATE` como respaldo si
   MediaExtractor no lo da.
3. **Cabeceras contenedoras** (se leen hasta 64 KB del `content://`):
   - **FLAC**: bloque `STREAMINFO` → frecuencia de muestreo (20 bits), canales
     (3 bits), profundidad de bits (5 bits). Fuerza `codec = audio/flac` porque
     MediaExtractor puede exponer FLAC como `audio/raw`.
   - **WAV**: chunk `fmt ` → formato, canales, frecuencia, byte rate (bitrate) y
     bits por muestra.

Reglas estrictas:

- Los campos no verificables no se incluyen en el resultado y quedan `NULL` en
  SQLite; nunca se rellenan valores por defecto.
- La profundidad de bits solo se informa cuando se analiza realmente
  (FLAC/WAV); en MP3, AAC, Opus, etc. queda `NULL`.
- `AudioFormatInfo.describe` (Dart) construye la etiqueta visible:
  - `FLAC · 44.1 kHz · 16-bit`, `WAV · 48 kHz · 16-bit` (sin pérdida: frecuencia
    y profundidad; no se muestra bitrate);
  - `MP3 · 320 kbps`, `AAC · 256 kbps` (con pérdida: bitrate si existe; si no,
    frecuencia si existe);
  - formato desconocido y sin datos → `Información técnica no disponible`.
- El códec de transporte Bluetooth (p. ej. SBC) no se etiqueta como calidad del
  archivo; no se implementó información de códec Bluetooth en esta versión.
- Evaluación de `audio_metadata_reader`: no se adoptó como lector principal
  porque los archivos se acceden por URI de MediaStore y no por ruta de
  archivo; la interfaz `AudioTechnicalMetadataReader` permite sustituir la
  implementación si en el futuro se necesita otro formato.

## 6. Portadas

`AlbumArtCache.kt`:

- Clave de caché: `songId_modifiedAt` (se sanea a `[A-Za-z0-9_-]`).
- Si existe `files/artwork/<clave>.jpg` se devuelve su ruta.
- Si existe `<clave>.none` se devuelve `null` sin volver a analizar.
- Si no, `MediaMetadataRetriever.embeddedPicture` extrae la imagen embebida, se
  escribe de forma atómica (`.tmp` + rename) y se devuelve la ruta absoluta.
- Si no hay imagen se crea el marcador `.none`.

En Flutter, `AndroidDeviceAudioLibrary.artworkPath` mantiene además una caché
en memoria por sesión de `Future<String?>`, y `Artwork` (widget compartido)
muestra `assets/images/cover_placeholder.png` si no hay ruta o falla la carga,
usando `cacheWidth` para no decodificar imágenes a tamaño completo. La misma
ruta `file://` se pasa a `MediaItem.artUri` para la notificación.

## 7. Canal nativo (`MediaBridge`)

- `MethodChannel('com.bloom.bloom/media')`.
- Los métodos pesados (`scanAudio`, `technicalMetadata`, `artwork`) se ejecutan
  en un `Executors.newSingleThreadExecutor()` y devuelven el resultado en el
  hilo principal; los errores se informan con `result.error('MEDIA_ERROR', …)`.
- Los permisos se gestionan en el hilo principal con
  `Activity.requestPermissions` y `onRequestPermissionsResult` reenviado desde
  `MainActivity`.
- Cliente Dart: `platform/android/bridge/media_channel.dart`.

## 8. Servicio de reproducción

Ver [`AUDIO_PLAYBACK.md`](AUDIO_PLAYBACK.md). Resumen Android:

- `MainActivity` extiende `AudioServiceActivity` y registra `MediaBridge` en
  `configureFlutterEngine`.
- `AudioService.init` configura el canal de notificación
  `com.bloom.bloom.playback`, `androidStopForegroundOnPause: false` y
  `androidNotificationIcon: 'drawable/ic_stat_bloom'`.
- `AndroidManifest.xml` declara permisos y componentes de `audio_service`.

## 9. Decisiones que añaden código nativo

| Código nativo | Motivo |
|---|---|
| `MediaBridge.kt` + `MainActivity.kt` | Permisos por versión de Android y canal hacia Flutter. |
| `MediaStoreScanner.kt` | `MediaStore.Audio` solo es accesible desde Android; Dart no ofrece API equivalente para `content://`. |
| `TechnicalMetadataReader.kt` | `MediaExtractor`/`MediaMetadataRetriever` y cabeceras FLAC/WAV no están disponibles en Dart puro para `content://`. |
| `AlbumArtCache.kt` | Extraer la portada embebida requiere `MediaMetadataRetriever`. |
| `BloomPlayerWidgetProvider.kt` | Render nativo del widget 2 × 1 informativo con `RemoteViews`; toda la superficie tiene el `PendingIntent` de apertura del overlay. |
| `BloomMediaSessionClient.kt` | Conexión `MediaBrowserCompat`/`MediaControllerCompat` a `com.ryanheise.audioservice.AudioService`; no crea otra sesión. |
| `BloomPlayerOverlayActivity.kt` | Reproductor flotante translúcido nativo sobre el launcher, con controles Anterior/Play-Pausa/Siguiente y expansión desde `Intent.sourceBounds`, sin engine Flutter adicional ni `SYSTEM_ALERT_WINDOW`. |
| `BloomWidgetBitmapLoader.kt` | Carga, reduce y cachea portadas para 48 dp/184 dp sin decodificar imágenes gigantes. |

## 10. Android Home Widget 2 × 1 y reproductor flotante

### Widget BLOOM Player

- `BloomPlayerWidgetProvider` (`AppWidgetProvider`) declarado con
  `APPWIDGET_UPDATE` y `@xml/bloom_player_widget_info`: `targetCellWidth=2`,
  `targetCellHeight=1`, `minWidth=180dp`, `minHeight=72dp`,
  `updatePeriodMillis=0`, `widgetCategory=home_screen`, `previewLayout` y
  `previewImage`.
- `layout/bloom_player_widget.xml` es una píldora horizontal blanca con borde
  `#EEEEEE`, radio 28 dp, portada de 44 dp, título (14 sp, una línea) y
  artista (12 sp, una línea), sin columna de controles ni botones. Toda la
  superficie es `R.id.bloom_widget_root`; el único `PendingIntent` del widget
  abre `BloomPlayerOverlayActivity` mediante Intent explícito.
- La superficie tiene `contentDescription` «Abrir reproductor de BLOOM». Sin
  pista muestra placeholder, `BLOOM` y `Tu música local`; si falta artista
  usa `Artista desconocido` y si falta título usa el título normalizado de
  BLOOM/`Audio sin título`, nunca metadatos inventados.
- Ya no existe `BloomPlayerWidgetActionReceiver` ni acciones `ACTION_PLAY_PAUSE`
  / `ACTION_NEXT` en el widget; los controles de reproducción se trasladaron
  al reproductor flotante.

### Datos compartidos y HomeWidget

`home_widget` 0.11.0 actúa como puente; las claves se guardan localmente en
`SharedPreferences` `HomeWidgetPreferences`:

`bloom_has_track`, `bloom_track_id`, `bloom_track_title`,
`bloom_track_artist`, `bloom_artwork_path`, `bloom_duration_ms`,
`bloom_technical_info`.

`isPlaying` ya no forma parte de la instantánea ni de la firma del widget: los
cambios de reproducción no reconstruyen el RemoteViews. La Activity obtiene el
estado directamente de `PlaybackStateCompat`. `HomeWidgetPlayerWidgetPublisher`
serializa la instantánea, deduplica por firma visible y llama a
`HomeWidget.updateWidget` para `BloomPlayerWidgetProvider`.
`BloomAudioHandler` publica en `_emitState` y al terminar `_loadArtworkFor`;
las publicaciones se encolan y solo se conserva la última pendiente. Un fallo
del widget se captura y nunca detiene la reproducción. `HomeWidgetPlugin` queda
registrado en el engine compartido de `audio_service`; se verificó la
actualización con `MainActivity` retirada de Recientes.

### Floating Player: controles y MediaSession

- `BloomPlayerOverlayActivity` es una Activity nativa translúcida
  (`BloomOverlayTheme`, `windowIsTranslucent`, fondo transparente, sin
  ActionBar, `exported=false`, `singleTop`, `excludeFromRecents`). No crea otro
  `FlutterEngine`, no abre `MainActivity` ni `FullPlayerPage`.
- Conserva encabezado `REPRODUCIENDO`, chevron de cierre, portada, título,
  artista, SeekBar, tiempos y calidad técnica. Debajo incorpora
  `bloom_overlay_previous` (48 dp), `bloom_overlay_play_pause` (52 dp, círculo
  `#111111` con icono blanco) y `bloom_overlay_next` (48 dp), con
  `contentDescription` accesible y una sola fila.
- `BloomMediaSessionClient` conecta con
  `com.ryanheise.audioservice.AudioService` mediante `MediaBrowserCompat` y
  `MediaControllerCompat` (clases `android.support.v4.media` de
  `androidx.media:media:1.7.0`, misma versión que `audio_service`). No crea
  MediaSession nueva ni otro `AudioPlayer`.
- Anterior ejecuta `transportControls.skipToPrevious()`; Siguiente ejecuta
  `skipToNext()`; Play/Pausa consulta `PlaybackStateCompat` y llama a
  `pause()` si está activo (`PLAYING`, `BUFFERING` o `CONNECTING`) o `play()`
  en caso contrario. El icono y la descripción se actualizan en
  `updateTransportControls()` al recibir `onPlaybackStateChanged`, sin estados
  optimistas ni lógica de cola propia.
- Si la sesión no está conectada, el estado vacío mantiene el cierre y
  deshabilita/atenúa los tres controles; al perderse la conexión se conserva
  la vista si existe metadata y se reintenta conectar mientras la Activity
  esté visible. Al desconectar no se detiene la reproducción.
- El ticker de progreso (750 ms) se pausa en `onStop`, se reanuda en `onStart`
  y se libera en `onDestroy`; estima la posición con
  `PlaybackStateCompat.position`, `lastPositionUpdateTime` y `speed`, sin tocar
  SQLite. El `SeekBar` solo envía `seekTo` al soltar. La calidad técnica se
  reutiliza de `bloom_technical_info`.

### Expansión desde el widget (`Intent.sourceBounds`)

- El `PendingIntent` de la superficie usa `FLAG_UPDATE_CURRENT` y, en API 31+,
  `FLAG_MUTABLE` con Intent explícito a la Activity no exportada: Android 15
  descarta el fill-in `Intent.sourceBounds` cuando el PendingIntent es
  inmutable, por lo que la mutabilidad es necesaria para recibir el rectángulo
  real del widget pulsado.
- `BloomPlayerOverlayActivity.positionCardFromWidgetSource()` lee
  `intent?.sourceBounds`, lo convierte a coordenadas locales con
  `getLocationOnScreen()` del root, mide la tarjeta real (portada adaptable
  164–132 dp; ancho base 280 dp que crece si el widget es más ancho, con margen
  seguro de 16 dp) y calcula la posición final.
- La tarjeta se centra horizontalmente respecto al widget, se desplaza 20 dp
  hacia abajo y, si el espacio seguro lo permite, elige una posición vertical
  cuyo rectángulo contiene por completo al widget original. Si no hay
  `sourceBounds`, usa fallback centrado con desplazamiento inferior y márgenes
  seguros.
- Apertura: la tarjeta parte con la escala y traslación calculadas desde el
  rectángulo del widget hasta el centro final de la tarjeta, opacidad 0 y
  scrim 0; anima a escala/traslación 0, opacidad 1 y scrim 1 en 280 ms con
  `DecelerateInterpolator`. Cierre (chevron, atrás o toque fuera): invierte
  escala/traslación hacia el widget, opacidad 0 y scrim 0 en 240 ms con
  `AccelerateInterpolator`; luego `finish()`. No se oculta el widget desde
  RemoteViews ni se pausa la reproducción.

No se añadieron otras dependencias nativas (ni Go, ni Rust, ni FFI).
