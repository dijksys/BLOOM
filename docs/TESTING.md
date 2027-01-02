# Pruebas de BLOOM

## 1. Comandos

```bash
flutter pub get
dart run tool/generate_brand_assets.dart
dart run flutter_launcher_icons
dart run tool/verify_brand_assets.dart
dart run build_runner build
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test --coverage
flutter build apk --debug
```

Resultado local con Flutter 3.50.4 / Dart 3.14.4:

- `dart format --output=none --set-exit-if-changed .` → 0 archivos sin formatear.
- `flutter analyze --fatal-infos` → **No issues found**.
- `dart run tool/verify_brand_assets.dart` → **Identidad gráfica válida**.
- `flutter test --coverage` → **156 pruebas, todas correctas** (cobertura de
  líneas de `lcov.info`: ~54,3 %; incluye código generado y widgets no
  ejercitados en pruebas).
- `flutter build apk --debug` → APK generada correctamente.

## 2. Estructura de pruebas automatizadas

### 2.1 Unitarias (`test/unit/`)

- **Popularidad** (`popularity_service_test.dart`): orden por reproducciones
  descendente, exclusión de elementos con 0 reproducciones, desempate por
  última reproducción y título, límite de 6, mezcla de canciones y playlists,
  menos de 6 disponibles, determinismo.
- **Umbral de reproducción válida** (`playback_tracker_test.dart`): 30 s para
  canciones normales o duración desconocida, 50 % para canciones cortas
  (≤ 60 s), umbral configurable, conteo una sola vez por sesión, pausa/
  reanudación, deltas nulos/negativos, nueva sesión, finalización al 95 %.
- **Información técnica** (`audio_format_info_test.dart`): FLAC, MP3, AAC,
  WAV, Opus, OGG, omisión de campos no disponibles, formato desconocido,
  ausencia de etiquetas SBC.
- **Formateo** (`formatters_test.dart`): duraciones, horas, progreso acotado y
  fechas.
- **Cola y repetición** (`queue_order_test.dart`): orden aleatorio con pista
  actual primera, siguiente/anterior con y sin repetición de cola.
- **Playlists** (`playlist_domain_test.dart`): normalización y rechazo de
  nombres vacíos, orden de fijadas y por fecha de modificación.

### 2.2 Base de datos (`test/database/`)

SQLite real con Drift (`NativeDatabase.memory()` y archivo temporal).

- **Biblioteca musical**: orden alfabético, límite de 8, escaneos repetidos sin
  duplicados, actualización de metadatos conservando `id`/`play_count`/
  `last_played_at`/playlists, archivos ausentes marcados no disponibles,
  resumen de escaneo, revinculación por huella al cambiar el `_ID` de
  MediaStore, campos técnicos nulos, conteo reactivo y carga por ids.
- **Playlists**: creación con nombre normalizado, error de nombre vacío,
  renombrado, alta/baja conservando orden y renumerando, eliminación con
  cascada de relaciones sin borrar canciones ni estadísticas, límite
  transaccional de dos fijadas (tercera rechazada sin desfijar nada), hueco
  reutilizado al desfijar, idempotencia, emisión reactiva, claves foráneas,
  cascada al borrar canción, persistencia tras cerrar y reabrir conexión,
  fechas de modificación, portada con solo canciones disponibles.
- **Búsqueda e historial**: búsqueda vacía, canciones por artista/título/álbum
  sin distinguir mayúsculas, playlists con recuento, resultados combinados,
  escape de `%`, `_` y comillas (sin inyección), orden del historial, sin vacías
  ni duplicados consecutivos, borrado individual y limpieza total sin afectar
  a canciones ni playlists.
- **Estadísticas e Inicio**: reproducción válida cuenta una sola vez e
  incrementa contador/última reproducción, sesiones no válidas quedan en
  historial sin contar, estado `completed` conservado, resumen real de Inicio,
  ranking combinado con playlists por reproducciones reales, exclusión de no
  disponibles.
- **Escáner**: primer escaneo con metadatos, segundo sin releer ni duplicar,
  modificadas reanalizadas conservando estadísticas, eliminadas no disponibles
  conservando playlists, permiso (el controlador es quien verifica).
- **Preferencias**: valores por defecto, guardado/carga de repetición y
  aleatorio, valores corruptos, clave/valor genérico.

### 2.3 Widgets e integración (`test/widget/`)

La app completa se monta con base de datos Drift real en memoria, biblioteca
del dispositivo simulada, lector de metadatos y portadas simulados y
`FakePlaybackController` (reproductor simulado que registra llamadas y emite
estados), en una superficie de 360×800 lógicos (Moto G34).

- **Navegación y permisos**: estado vacío sin permiso y solicitud automática,
  permiso bloqueado con apertura de ajustes, concesión + escaneo real (10
  canciones, 8 en Inicio, sin elementos inventados en Más escuchadas),
  navegación entre las cinco secciones, Ver más → Música, reproductor compacto
  ausente sin pista; overlay flotante sin fondo exterior con el contenido
  ocupando toda la altura, exactamente dos `BackdropFilter` (uno por píldora,
  dentro de `ClipRRect` y nunca sobre el contenido o el Scaffold), píldoras
  translúcidas (~92 % blanco) de 64 dp con radio 32, mini reproductor blanco
  opaco de 64 dp, 16 dp compacto–píldoras y 14 dp entre píldoras; contenido
  desplazándose por detrás de las píldoras y última fila completamente visible
  por encima de ellas al final del scroll.
- **Reproductor**: reproducir desde Música actualiza el compacto (cola, origen,
  pausa y siguiente), cambios externos del motor actualizan la interfaz,
  reproductor completo (título, artista, técnica, tiempos, pausa/play, siguiente/
  anterior, repetición off/all/one, aleatorio, slider con `seek`, volver),
  metadatos reales mostrados (`FLAC · 44.1 kHz · 16-bit`), estado vacío sin
  pista; composición vertical compacta a 360×800 (técnica centrada con
  `TextAlign.center`, tiempos a izquierda/derecha, controles con
  `ValueKey('player-controls')` a ≤ 28 dp de la técnica y sin pegarse al borde
  inferior, orden de controles y callbacks intactos); tarjeta independiente
  (`player-card`, fondo `#F5F5F5`, radio 26) con navegación flotante visible y
  fuera de la tarjeta, separación tarjeta–navegación de 16–24 dp, navegación a
  Música desde el reproductor que cierra la ruta conservando pista, cola y
  llamadas al motor; adaptación sin desbordes a 320×720 y con scroll a una
  pantalla baja de 360×500 manteniendo la navegación visible; estado vacío con
  tarjeta y navegación; transición Hero píldora ↔ tarjeta con vuelo de
  superficie (`player-hero-flight-surface`) en fotogramas intermedios,
  progresión de radio/color/sombra, contenido compacto que se desvanece y
  contenido completo que aparece con fundido/escala, vuelo inverso por
  `player-back` y atrás de Android, navegación a las cinco pestañas con cierre
  animado y estado de reproducción intacto, pulsaciones repetidas sin apilar
  rutas, controles internos que no abren el reproductor, ruta directa sin Hero
  de origen, título/artista extensos en 320×720, cambio de pista durante la
  transición y reducción de movimiento.
- **Playlists**: flujo completo crear → abrir → añadir (sin duplicar) → reproducir
  en orden → empezar por una canción → quitar → renombrar → eliminar; nombre
  vacío con error; límite de dos fijadas con aviso y sin desfijar en silencio;
  desfijar y fijar la tercera; orden de fijadas primero; Inicio con más
  escuchadas reales y reproducción desde Inicio (canción y playlist).
- **Búsqueda**: debounce (no guarda historial antes del tiempo), resultados de
  canciones y playlists, reproducción desde resultados, abrir playlist, botón
  de reproducir playlist, limpiar consulta, búsquedas recientes, recuperar sin
  duplicar, eliminar entrada, sin resultados.
- **Inicio**: **Más escuchadas** con tarjetas horizontales compactas en grid
  2 × 3 (máximo 6), claves `home-top-song-*` / `home-top-playlist-*` y
  `home-top-artwork-*` sin colisión entre tipos; portadas de 44–56 dp (52 dp
  en 360/393), tarjetas de 78 dp de alto, separación de 12 dp, alturas y
  columnas uniformes, portada a la izquierda y título/subtítulo a la derecha
  con `maxLines: 1` y ellipsis; reproducción de canción (cola de más
  escuchadas) y playlist con `PlaybackOrigin.home`; adaptación sin desbordes a
  320×720, 360×800, 393×852 y `textScaleFactor` 1.5, con **Ver más** accesible.
- **Ajustes**: tres tarjetas independientes (`settings-section-library`,
  `settings-section-history`, `settings-section-app`) con encabezados
  externos `settings-title-library`, `settings-title-history` y
  `settings-title-about` encima de cada contenedor (sin títulos dentro ni
  duplicados; «Aplicación» ya no aparece y «Acerca de» aparece una vez); fondo
  `#F5F5F5`, radio 20, borde `#EEEEEE` de 1 dp, sin sombra, padding 16/14 dp,
  `ClipRRect` para el ripple, márgenes y separación; permiso de audio
  concedido/denegado/bloqueado (abre ajustes del sistema), cantidad de
  canciones, reescaneo con estado **Explorando…** y fila deshabilitada,
  cantidad y limpieza del historial (sin búsquedas, una, múltiples, cancelar y
  confirmar conservando canciones y playlists), logo, nombre, versión y
  descripción; ausencia de la sección **Reproducción** (`Repetición`,
  `Reproducción aleatoria`, claves `settings-repeat` y `settings-shuffle`,
  ningún `Switch`), sin invocar repetición/aleatorio desde Ajustes. Adaptación
  sin desbordes a 320×720, 360×800, 393×852 y con `textScaleFactor` 1.5. La
  repetición y el aleatorio se siguen probando en el reproductor completo.
- **Teclado**: con `viewInsets` simulando teclado se oculta la barra inferior,
  no hay desbordamientos y al cerrarlo vuelve la navegación.
- **Reproductor completo / técnica**: `PlayerProgressSection` agrupa slider,
  tiempos e información técnica; la técnica queda 8–12 dp bajo la fila de
  tiempos, centrada, por encima de los controles y sin desplazarse al fondo en
  320×720, 360×800 y 393×852.
- **Widget Android / sincronización**: `player_widget_publisher_test.dart`
  verifica las claves `bloom_*` sin `isPlaying`, deduplicación por firma,
  estado vacío, error del publisher que no interrumpe la reproducción y cambios
  no visuales sin actualizaciones duplicadas; `android_widget_config_test.dart`
  valida manifiesto sin `BloomPlayerWidgetActionReceiver`, `AppWidgetProvider`,
  `targetCellWidth=2`/`targetCellHeight=1`, `updatePeriodMillis=0`, widget sin
  controles, único `PendingIntent` en `bloom_widget_root`, overlay con
  Anterior/Play-Pausa/Siguiente junto al resto de IDs, tema translúcido,
  `home_widget: ^0.11.0`, ausencia de `SYSTEM_ALERT_WINDOW`, `sourceBounds` y
  llamadas `transportControls` en la Activity, y presencia/eliminación de los
  archivos Kotlin y recursos.

### 2.4 Marca y recursos Android (`test/brand/`)

- `brand_assets_test.dart` ejecuta `verifyBrandAssets()` sobre el repositorio:
  original intacto por SHA-256, copias exactas, existencia y dimensiones de
  todos los PNG, píxeles visibles y transparencia de foreground/notificación,
  proporción de la marca en iconos de launcher (lado mayor entre 41 % y 47 %
  del lienzo en icono legado, foreground adaptativo y capa monocromática),
  iconos de app con fondo claro, configuración de `flutter_launcher_icons`,
  XML del launcher con foreground y monochrome, manifiesto con
  `@mipmap/launcher_icon` en `android:icon` y `android:roundIcon`, ausencia de
  `mipmap-*/ic_launcher.png` de Flutter, Ajustes usando
  `bloom_logo_dark.png`, `androidNotificationIcon` configurado y recursos
  locales referenciados por el README existentes. El test de iconografía
  comprueba además los recursos de foreground/monochrome por densidad,
  `ic_stat_bloom` en todas las densidades y que el manifiesto no use
  `ic_launcher` antiguo.
- Comprueba además que `BLOOM.png`, `bloom_logo_original.png` y
  `bloom_logo.png` comparten el SHA-256 esperado.

### 2.5 Notificación multimedia (`test/unit/notification_controls_test.dart`)

- **Controles publicados:** cinco controles en orden (anterior, aleatorio
  personalizado `bloom.toggleShuffle`, reproducir/pausar, repetición
  personalizada `bloom.cycleRepeat`, siguiente), nombres e iconos estables y
  etiquetas en español; los iconos cambian según el estado real (shuffle
  activado/desactivado, repetición desactivada/toda la cola/una canción) y
  `play`/`pause` según `playing`.
- **Vista compacta:** índices `[0, 2, 4]` en API 33+ y fallback `[0, 1, 2]` en
  API < 33.
- **Despacho de acciones:** `dispatchAction` enruta aleatorio y repetición a
  los callbacks del handler y delega acciones desconocidas en la clase base.
- **Handler real con `AudioPlayer` y SQLite en memoria:**
  - Aleatorio: activar/desactivar desde `customAction('bloom.toggleShuffle')`
    actualiza `handler.state` y emite por `stateStream` (lo que consume
    Flutter), persiste en `app_preferences`, publica
    `AudioServiceShuffleMode.all/none` y actualiza icono/etiqueta del control.
  - Repetición: ciclo desactivada → toda la cola → una canción → desactivada
    mediante `customAction('bloom.cycleRepeat')`, con persistencia, emisión a
    Flutter, `AudioServiceRepeatMode` e icono/etiqueta correctos en cada paso.
  - Acción desconocida: no altera el estado.
  - Android < 13: el estado publicado usa índices compactos compatibles.

## 3. Pruebas físicas en Moto G34 5G

### 3.1 Dispositivo

Salida real de ADB/Flutter en el entorno:

```
adb devices -l
10.49.108.62:37069     device product:fogos_gn model:moto_g34_5G device:fogos transport_id:1

ro.product.model          moto g34 5G
ro.build.version.release  15
ro.build.version.sdk      35
wm size                   Physical size: 720x1600
wm density                Physical density: 280 (Override density: 306)
```

APK instalada con `adb install -r build/app/outputs/flutter-apk/app-debug.apk`
(compilada con `flutter build apk --debug`).

Audio de prueba añadido al dispositivo (fuera del repositorio) en
`/sdcard/Music/BLOOM`: MP3 etiquetados con portada embebida (5 s, 10 s, 30 s),
MP3 de 192 kbps, FLAC 44,1 kHz/16-bit, WAV 48 kHz/16-bit y 44,1 kHz, y M4A/AAC,
además de las pistas ya presentes en el dispositivo (18 canciones indexadas y
3 playlists conservadas en el dispositivo).

### 3.2 Pruebas visuales (capturas revisadas)

- Fondo blanco en todas las pantallas, sin gradientes decorativos.
- Dos píldoras independientes de 64 dp con separación de 14 dp; iconos Lucide;
  estado seleccionado con icono negro y punto inferior.
- Reproductor compacto de 64 dp (píldora con borde tenue y sombra discreta),
  separado 16 dp de la navegación; portada 50×50, título/artista truncados,
  pausa y siguiente funcionales.
- Adaptación a 720×1600 / densidad 280–306: sin desbordamientos en Inicio,
  Música, Playlists, Buscar, Ajustes, reproductor completo, detalle de playlist,
  diálogos ni con el teclado abierto (se corrigió un overflow detectado en
  Buscar con teclado y se verificó de nuevo).
- Portadas reales visibles en resultado de búsqueda, reproductor compacto,
  reproductor completo, notificación y Más escuchadas; sustitución neutral de
  BLOOM cuando no hay arte.
- Legibilidad y scroll correctos; listas y contenido no quedan ocultos tras la
  barra.
- **Icono de launcher (Recientes/launcher):** icono adaptativo blanco con la
  marca oscura de BLOOM centrada, sin recortes ni símbolo de Flutter.
- **Ajustes → Aplicación:** logo oscuro `bloom_logo_dark.png` sobre contenedor
  blanco de 52×52 dp con borde `#EEEEEE` y radio 14 dp; sin fondo negro.
- **Notificación:** icono pequeño propio de BLOOM (marca blanca) en la tarjeta
  multimedia; sin icono de Flutter; la portada del álbum se mantiene cuando la
  pista tiene arte embebido.
- Sustitución neutral de portada con la marca original en gris claro.

### 3.3 Pruebas funcionales realizadas en el dispositivo

1. Primera apertura con datos limpios (`pm clear`): diálogo de permiso de audio.
2. Denegación del permiso: estado vacío con explicación y botón **Conceder
   permiso**.
3. Concesión: escaneo de 17 canciones y aparición de la biblioteca.
4. Orden alfabético y límites (8 en Inicio, 6 en Más escuchadas).
5. Navegación entre Inicio, Música, Playlists, Buscar y Ajustes; **Ver más**.
6. Creación de playlist, añadir canciones, portada compuesta, reproducción en el
   orden definido, quitar, renombrar y eliminar.
7. Fijación de dos playlists; intento de fijar una tercera rechazado con aviso
   y sin desfijar las existentes; orden de fijadas primero.
8. Búsqueda de canciones y playlists, historial persistente, recuperación y
   limpieza del historial sin borrar canciones ni playlists.
9. Reproducción real de MP3, FLAC, WAV, AAC y Opus; pausa, siguiente, anterior,
   repetición (off/all/one), aleatorio, progreso y duración.
10. Información técnica real mostrada: `FLAC · 44.1 kHz · 16-bit`,
    `WAV · 48 kHz · 16-bit`, `AAC · 96 kbps`, `MP3 · 192 kbps`, `MP3 · 8 kbps`.
11. Estadísticas: una reproducción válida cuenta una sola vez (p. ej. canción
    de 10 s: umbral 5 s, contada a los 10 s con `counted_as_play = 1` y
    `play_count = 1`; canción de 74 s contada tras 30 s); las sesiones no
    válidas quedan en el historial sin incrementar.
12. Persistencia: tras `am force-stop` y reapertura se conservan estadísticas,
    historial, preferencias y la última sesión restaurada en pausa.
13. Rescaneo incremental desde Ajustes; detección de archivo modificado
    (actualización de metadatos técnicos y portada) sin duplicar canciones;
    `Explorar nuevamente` actualiza la fecha.

### 3.4 Pruebas de segundo plano realizadas

Con reproducción real en curso:

- **Pantalla apagada** (`KEYCODE_POWER`, `mWakefulness=Asleep`): la sesión
  multimedia sigue en `PLAYING` y la posición avanza (6,6 s → 17,4 s tras 8 s).
- **Controles con pantalla apagada**: `cmd media_session dispatch next`,
  `pause` y `play` cambian pista/estado en la sesión multimedia y en la app.
- **Otra aplicación en primer plano** (Ajustes del sistema): la reproducción
  continúa, avanza de pista al terminar y al volver a BLOOM la pestaña Música,
  el reproductor compacto y la fila activa están sincronizados.
- **Notificación multimedia**: controles anterior, pausa/play y siguiente
  funcionales desde la cortina; título, artista, progreso y portada
  actualizados al cambiar de pista (`MediaStyle` del sistema).
- **Retirar BLOOM de recientes** (gesto en la pantalla de recientes): el
  proceso sigue vivo (`pidof`), la sesión permanece `PLAYING` y la posición
  avanza; al reabrir, la interfaz se sincroniza.
- **Fin de cola sin repetición**: el reproductor queda en pausa al final (no
  muestra "reproduciendo" indefinidamente) y al pulsar reproducir reinicia la
  pista.

### 3.5 Verificación de identidad visual (corrección de recursos)

Realizada sobre el Moto G34 5G con `adb install -r` (sin `pm clear` ni
desinstalación); se conservaron 17 canciones, 3 playlists, 30 entradas de
historial y las preferencias existentes.

- **Launcher/Recientes:** el icono muestra fondo blanco y la marca oscura de
  BLOOM centrada, sin recorte y sin el icono azul de Flutter. Se comprobó en la
  pantalla de recientes del launcher (icono adaptativo enmascarado).
- **Ajustes:** se comprobó visualmente la sección Aplicación con el nuevo
  contenedor blanco, borde sutil y logo oscuro; se mantienen nombre, versión y
  texto descriptivo.
- **Notificación con portada:** reproduciendo «Diez Segundos» (MP3 con portada
  embebida) la tarjeta multimedia muestra la portada, título, artista, pausa y
  progreso; el icono pequeño es la marca blanca de BLOOM y no el icono de
  Flutter.
- **Notificación sin portada:** con una pista sin arte la tarjeta muestra el
  icono de BLOOM, título, artista, pausa, anterior y siguiente.
- **Controles desde la notificación:** pausa → `PAUSED`; reproducir → `PLAYING`;
  siguiente → cambia a `AUD-20260516-WA0000` y actualiza la notificación.
- **Pantalla apagada:** con `KEYCODE_POWER` (`mWakefulness=Asleep`) la sesión
  permanece `PLAYING` y la posición avanza (13,7 s → 19,5 s en 6 s).
- **APK:** `aapt2 dump resources` confirma que el icono pequeño de la
  notificación (`Icon id=0x7f06000f`) corresponde a `drawable/ic_stat_bloom`;
  `aapt dump badging` muestra `launcher_icon.xml` como icono de aplicación y no
  existen recursos `mipmap-*/ic_launcher.png` de Flutter.
- **Generador:** `dart run tool/generate_brand_assets.dart`,
  `dart run flutter_launcher_icons` y
  `dart run tool/verify_brand_assets.dart` terminaron correctamente y dos
  ejecuciones consecutivas produjeron los mismos SHA-256 en todos los PNG/XML
  (idempotencia); `BLOOM.png` y sus copias conservaron el SHA-256
  `15d7010332ffbaced7bb679eab4bcd5dc318d9b1b00b9f448ddf393983fa0f99`.

### 3.6 Comportamientos anómalos detectados y corregidos durante las pruebas

- **Aleatorio**: al reconstruir la cola, `just_audio` emitía un índice
  transitorio que cerraba la sesión y persistía la pista equivocada. Se ignoran
  los eventos del motor mientras se recarga la cola; verificado con
  `currentTrackId` y posición estables al activar/desactivar aleatorio.
- **Rate limit de notificaciones**: se emitían actualizaciones de posición a
  5 Hz y Android descartaba notificaciones (`Package enqueue rate`). Se limitó
  la publicación de posición al sistema a ~2 Hz; sin descartes tras la
  corrección.
- **Fin de cola**: `just_audio` mantiene `playing = true` al completar; se
  pausa explícitamente y se evita crear sesiones fantasma al final.
- **FLAC**: MediaExtractor exponía FLAC como `audio/raw`; la cabecera
  `STREAMINFO` ahora fija `audio/flac` y se verificó en SQLite y en la UI.
- **Teclado en Buscar**: desbordamiento de 87 px con el teclado abierto; se
  oculta la barra inferior y los estados vacíos son desplazables; verificado en
  dispositivo y con prueba de widgets.
- **Portada obsoleta al modificar un archivo**: la caché de portada ahora usa
  `songId + modifiedAt`; al reemplazar la portada de un MP3 y reescanear se
  mostró la nueva imagen.
- **Toque a través del diálogo de permisos**: al conceder permiso, el toque
  podía caer sobre una fila de canción ya dibujada e iniciar reproducción; es
  comportamiento del sistema al cerrar el diálogo, no un fallo de la app.
- **Foreground adaptativo transparente (corregido):** `_compose()` usaba la
  opacidad del fondo como opacidad de la marca; con fondo transparente el PNG
  quedaba vacío y el launcher mostraba solo el fondo negro. Ahora la opacidad
  del fondo, la de la marca, el color y el alfa original son independientes y
  se validan píxeles visibles.
- **Icono de launcher oscuro y con icono de Flutter (corregido):** se pasó a
  fondo blanco `#FFFFFF` con marca `#111111`, capa `monochrome`, y se
  eliminaron los `mipmap-*/ic_launcher.png` azules del template.
- **Icono de notificación predeterminado (corregido):** se configuró
  `androidNotificationIcon: 'drawable/ic_stat_bloom'` con recursos
  monocromáticos blancos generados desde `BLOOM.png`.
- **Ajustes con contenedor negro (corregido):** ahora usa
  `bloom_logo_dark.png` sobre fondo blanco con borde `#EEEEEE`.

### 3.7 Pruebas no realizadas o no verificables en este entorno

- **Desconexión de auriculares/Bluetooth**: no había auriculares ni dispositivo
  Bluetooth conectado y el entorno no permite inyectar
  `ACTION_AUDIO_BECOMING_NOISY` en la app. La pausa ante `becomingNoisy` está
  implementada con `audio_session`, pero **no se verificó físicamente**.
- **Pantalla de bloqueo con PIN/patrón**: el dispositivo no tiene bloqueo de
  pantalla configurado (`isKeyguardShowing=false`), por lo que no se probaron
  controles sobre una pantalla de bloqueo segura; sí se probaron con pantalla
  apagada, notificación y sesión multimedia.
- **Cambio de dispositivo de salida de audio**: no verificable sin accesorios
  Bluetooth/auriculares.
- **Moto G34 con Android < 15**: el dispositivo está en Android 15 (API 35);
  no se probó en API ≤ 32 (permiso `READ_EXTERNAL_STORAGE`) ni en API 33–34.

## 4. Integración continua

`.github/workflows/ci.yml` reproduce el flujo local: checkout, Java 21, Flutter
3.50.4 stable con caché, `pub get`, generación de recursos de marca, generación
de iconos de launcher (`flutter_launcher_icons`), validación de identidad
gráfica (`tool/verify_brand_assets.dart`), `build_runner`, formato, análisis
con `--fatal-infos`, `flutter test --coverage`, `flutter build apk --debug` y
publicación del APK como artefacto temporal, con `permissions: contents: read`.

- YAML validado localmente con un parser.
- **No ejecutado en GitHub Actions**: el repositorio local no tiene remoto
  configurado, por lo que no hay ninguna ejecución real que reportar.

### 3.8 Verificación física de la segunda iteración visual

Realizada sobre el Moto G34 5G (Android 15 / API 35) con `adb install -r` sin
`pm clear` ni desinstalación; se conservaron los datos existentes (17
canciones, 3 playlists, historial y preferencias).

- **Ajustes:** la pantalla muestra únicamente tres secciones: **Biblioteca
  musical** (Permiso de audio: Concedido; Explorar nuevamente; Última
  actualización; Canciones indexadas: 17), **Historial** (Limpiar historial de
  búsquedas) y **Aplicación** (logo oscuro, BLOOM, Versión 1.0.0 (1) y
  descripción). No aparece la sección Reproducción ni controles de repetición
  o aleatorio; el espaciado entre secciones es de 24 dp y todo cabe sin
  elementos duplicados.
- **Navegación:** el reproductor compacto y las dos píldoras conservan su
  superficie blanca, bordes redondeados, borde tenue y sombra; el contenedor
  exterior ya no pinta fondo propio (comprobado en el árbol de widgets).
- **Reproductor completo:** portada, título, artista, barra de progreso,
  tiempos a izquierda/derecha, información técnica centrada
  (`FLAC · 44.1 kHz · 16-bit`, `Opus · 19 kbps`) y controles inmediatamente
  debajo (sin `Spacer` ni hueco hasta el borde inferior). En el dispositivo se
  comprobaron play/pausa (`PLAYING`/`PAUSED`), siguiente (cambia de pista),
  anterior (vuelve a la pista previa), repetición (all → one → off → all,
  persistido en `app_preferences`) y aleatorio (true → false → true, persistido).
  La adaptación con scroll a alturas reducidas (360×500) se verificó mediante
  prueba de widgets.
- **Icono de aplicación:** en el launcher y en Recientes el icono adaptativo
  muestra fondo blanco con la marca oscura centrada, más pequeña que en la
  iteración anterior (44 % del lienzo), con márgenes amplios dentro de la
  máscara circular y sin recortes ni símbolo de Flutter.
- **Icono temático (monochrome):** la capa se genera y valida por recursos
  (misma escala del 44 % que el foreground); el launcher del dispositivo no
  tenía activados los iconos temáticos, por lo que no se verificó visualmente
  con esa máscara.
- **Datos:** tras la actualización se mantuvieron 17 canciones, 3 playlists y
  el historial; la reproducción en segundo plano siguió activa durante las
  pruebas.

### 3.9 Verificación física de la tercera iteración (notificación, floating pills y full player)

Realizada sobre el Moto G34 5G (Android 15 / API 35) con `adb install -r` sin
`pm clear` ni desinstalación; se conservaron 17 canciones, 3 playlists y el
historial existente.

- **Floating Pill UI:** capturas en Inicio y Música muestran el contenido
  pasando por detrás del overlay, las píldoras translúcidas con desenfoque
  sutil y el mini reproductor blanco opaco; el overlay no tiene panel de fondo.
  En Música, tras desplazar hasta el final, la última fila («Treinta Segundos»)
  queda completamente visible por encima del mini reproductor. En Buscar, al
  abrir el teclado el overlay desaparece y el contenido ocupa el espacio; las
  píldoras vuelven al cerrarlo. Navegación entre Inicio, Música, Playlists,
  Buscar y Ajustes comprobada sin cambios funcionales.
- **Full Player:** captura de la tarjeta `#F5F5F5` con radio 26, encabezado
  «REPRODUCIENDO», portada, título, artista, slider con tiempos, técnica
  centrada (`Opus · 19 kbps`) y controles dentro de la tarjeta; debajo, con
  separación, las dos píldoras flotantes. En el dispositivo se comprobaron
  pausa/play (`PAUSED`/`PLAYING`), siguiente/anterior, repetición
  (`one → off → all`) y aleatorio (`true → false → true`) con persistencia en
  `app_preferences`, y la sincronización de la tarjeta al cambiar de pista
  desde la notificación. Al pulsar Música en la navegación del reproductor
  completo, la ruta se cierra y AppShell muestra la pestaña Música con la misma
  pista reproduciéndose y el mini reproductor actualizado.
- **Notificación:** en la tarjeta multimedia expandida de Android 15 se ven la
  marca de BLOOM como icono pequeño, la portada cuando existe, título, artista,
  botón grande de reproducir/pausar, barra de progreso y los controles de
  anterior, siguiente, aleatorio y repetición; el selector nativo de salida de
  Android aparece como «Este teléfono» y no fue sustituido. La disposición real
  la decide System UI (los controles personalizados quedan al final de la fila
  inferior y play/pausa como botón principal), no la vista compacta de tres
  botones.
- **Acciones personalizadas desde la notificación (tocadas en pantalla):**
  - Aleatorio: `true → false → true`, persistido en `app_preferences` y
    reflejado en `PlaybackState` (`shuffleMode` y etiqueta/icono
    `Aleatorio desactivado/activado`).
  - Repetición: `one → off → all → one`, persistido y reflejado en
    `PlaybackState` (`repeatMode` y `Repetir una canción`/`Repetición
    desactivada`/`Repetir toda la cola` con su icono).
  - Sincronización con la app: tras pulsar aleatorio y repetición en la
    notificación, el reproductor completo mostró los mismos estados (punto
    activo e icono de repetir una canción). A la inversa, al cambiar
    aleatorio/repetición desde el reproductor completo, el estado publicado a
    AudioService mostró las nuevas etiquetas e iconos.
  - Al cambiar de pista (avance automático/notificación), la tarjeta del
    reproductor completo y el mini reproductor mostraron la nueva pista.
- **Pantalla apagada:** con `KEYCODE_POWER` (`mWakefulness=Asleep`) la sesión
  sigue `PLAYING` y la posición avanza (24,8 s → 30,8 s en 6 s); los controles
  personalizados permanecen en `PlaybackState`. No se probó la interacción
  táctil sobre la pantalla de bloqueo porque el dispositivo no tiene bloqueo
  con PIN configurado.


### 3.10 Verificación física de la cuarta iteración (iconografía Android y Ajustes)

Realizada sobre el Moto G34 5G (Android 15 / API 35) con `adb install -r` sin
`pm clear` ni desinstalación; se conservaron 18 canciones, 3 playlists y el
estado de reproducción (`Raindance (feat. Tems)`).

- **Manifiesto y APK:** `aapt2 dump xmltree` del APK debug confirma
  `android:icon` y `android:roundIcon` apuntando ambos a `@mipmap/launcher_icon`;
  el manifiesto fusionado
  (`build/app/intermediates/merged_manifests/debug/processDebugManifest/AndroidManifest.xml`)
  no contiene referencias a `@mipmap/ic_launcher` ni `ic_launcher_round`. Los
  recursos compilados incluyen `mipmap/launcher_icon`,
  `drawable/ic_launcher_foreground`, `drawable/ic_launcher_monochrome` y
  `drawable/ic_stat_bloom`.
- **Sesión multimedia e iconografía:** con BLOOM reproduciendo, `dumpsys
  media_session` muestra una única sesión activa, `package=com.bloom.bloom`, e
  `dumpsys audio` asocia el foco y el `AudioTrack` a `com.bloom.bloom`; al
  detener la app no queda ninguna sesión de BLOOM ni duplicada. La tarjeta
  multimedia de la cortina muestra el icono blanco monocromático actual de
  BLOOM y la portada de la pista.
- **Panel de volumen (auditoría, no modificación):** la ventana es
  `VolumeDialogImpl` de `com.android.systemui` con la integración
  `com.motorola.multivolume`. El indicador de nota musical es el icono genérico
  de `STREAM_MUSIC`; el botón circular con símbolo oscuro es un control del
  panel de SystemUI/Motorola (volumen adicional/efecto del sistema), no el icono
  del paquete BLOOM. Tras instalar la actualización con `roundIcon`, el panel
  sigue mostrando los mismos indicadores del sistema; no se modificó SystemUI.
- **Ajustes:** capturas reales muestran las tres tarjetas redondeadas
  independientes (`Biblioteca musical`, `Historial`, `Aplicación`) con fondo
  `#F5F5F5`, borde tenue y títulos dentro de cada tarjeta sobre fondo blanco.
  Al desplazar hasta el final, la tarjeta Aplicación queda completamente visible
  por encima del mini reproductor y de las píldoras flotantes. **Explorar
  nuevamente** actualizó la última actualización de `18:31` a `18:32`
  manteniendo 18 canciones; **Limpiar historial de búsquedas** abrió el diálogo
  de confirmación con el aviso de conservar canciones, playlists y estadísticas.


### 3.11 Verificación física de la quinta iteración (Inicio compacto y Ajustes)

Realizada sobre el Moto G34 5G (Android 15 / API 35) con `adb install -r` sin
`pm clear` ni desinstalación; se conservaron 18 canciones, 3 playlists y la
reproducción de `Raindance (feat. Tems)`.

- **Inicio / Más escuchadas:** captura real a 720×1600 con las seis tarjetas
  horizontales en 2 columnas × 3 filas, portada pequeña a la izquierda y
  título/secundario truncados a la derecha; el grid compacto deja **Mis
  canciones** y **Ver más** visibles en la primera pantalla. Al tocar una
  tarjeta de canción cambió la pista activa en la sesión multimedia
  (`AUD-20260912-WA0054`) y el mini reproductor se actualizó; **Ver más** abrió
  la sección **Música**. El dispositivo no tenía playlists entre sus seis
  elementos más escuchados, por lo que la pulsación de una tarjeta de playlist
  quedó cubierta por las pruebas automatizadas y no se forzaron datos de
  reproducción para provocarla.
- **Ajustes:** capturas reales muestran **Biblioteca musical**, **Historial** y
  **Acerca de** como encabezados externos encima de sus tarjetas redondeadas
  `#F5F5F5`; «Aplicación» ya no aparece. Tras desplazar hasta el final, la
  tarjeta **Acerca de** (logo, BLOOM, versión y descripción) queda
  completamente visible por encima del mini reproductor y de las píldoras.
  No se modificaron preferencias ni datos durante la prueba.


### 3.12 Verificación física de la sexta iteración (PlayerCard + Home Widget + overlay)

Realizada sobre el Moto G34 5G (Android 15 / API 35, conexión
`10.49.108.62:39417`) con `adb install -r` sin `pm clear` ni desinstalación. El
dispositivo tenía en ese momento 21 canciones y 0 playlists; no se borraron
datos locales.

- **Selector de widgets:** al mantener pulsado el escritorio → Widgets, BLOOM
  aparece con «1 widget»; al expandir muestra **BLOOM Player**, etiqueta
  **2 × 1**, descripción «Reproductor compacto de BLOOM» y preview con el
  layout real (BLOOM / Tu música local). El widget se añadió a la pantalla de
  inicio.
- **Widget 2 × 1 físico:** superficie blanca horizontal con radio, borde tenue,
  portada real (y placeholder cuando no hay arte), título/artista truncados con
  ellipsis y botones Play/Pausa y Siguiente apilados a la derecha. El launcher
  le asignó aproximadamente 162 × 77 dp; el layout se adaptó con portada 44 dp y
  columna de botones de 40 dp.
- **Controles:** Play/Pausa cambió el estado real de `MediaSession`
  (`PAUSED ↔ PLAYING`) y el icono del widget; Siguiente cambió pista, portada,
  título y artista (también con `MainActivity` retirada de Recientes). La
  notificación mostró la misma pista/estado y su botón Siguiente actualizó el
  widget.
- **Segundo plano / Recientes:** con BLOOM reproduciendo se retiró su tarjeta
  de Recientes (sin tarea de `MainActivity`); el proceso y la sesión siguieron
  activos, la posición avanzó y el widget recibió el cambio de pista desde la
  notificación y desde su propio botón Siguiente. Con pantalla bloqueada
  (`KEYCODE_POWER`, `mWakefulness=Asleep`) la sesión siguió `PLAYING` y la
  posición avanzó; se reactivó la pantalla.
- **Overlay flotante:** al pulsar la superficie del widget se abrió
  `BloomPlayerOverlayActivity` sobre el launcher (fondo/iconos visibles,
  atenuación ligera, tarjeta central). Mostró chevron, «REPRODUCIENDO»,
  portada, título, artista, SeekBar, tiempos, duración total y calidad técnica
  (`MP3 · 320 kbps` / `FLAC · 44.1 kHz · 16-bit`). Arrastrar la barra ejecutó
  `seekTo` (posición de sesión cambió de 161,8 s a 78,5 s); durante reproducción
  el tiempo visible avanzó de 1:27 a 1:30 en ~2 s. Un cambio de pista externo
  actualizó portada, título, artista y calidad en caliente (`bloom_muestra`).
  El cierre con chevron, botón atrás y toque fuera cerró el overlay sin pausar
  ni cortar la reproducción. También se abrió correctamente con `MainActivity`
  retirada de Recientes.
- **Estado vacío del widget:** se observó el estado sin pista (BLOOM / Tu
  música local, controles atenuados) al no estar aún disponible la instantánea.
  El estado vacío del overlay no se validó visualmente en el dispositivo.


### 3.13 Verificación física de la séptima iteración (widget informativo + overlay expandible)

Realizada sobre el Moto G34 5G (Android 15 / API 35, conexión
`10.49.108.62:39417`) con `adb install -r` sin `pm clear` ni desinstalación.

- **Widget 2 × 1 informativo:** se observó en el escritorio con portada real,
  título y artista (sin controles ni columna de botones), más ancho útil para
  los metadatos; en estado vacío mostró placeholder, `BLOOM` y
  `Tu música local`. El widget existente se actualizó sin recrearlo.
- **Apertura desde el widget:** al pulsar la superficie se abrió
  `BloomPlayerOverlayActivity` sobre el launcher; la tarjeta apareció en la
  zona inferior cubriendo por completo el widget (y=730–1577 px sobre un widget
  en y≈1190–1338 px), en lugar del fallback centrado anterior. Se confirmó que
  `Intent.sourceBounds` llega a la Activity usando `PendingIntent` mutable con
  Intent explícito (Android 15 ignora el fill-in `sourceBounds` si es
  inmutable).
- **Controles del overlay:** la tarjeta muestra Anterior, Play/Pausa central
  circular negro con icono blanco y Siguiente, además de portada, título,
  artista, SeekBar, tiempos y calidad técnica. Play/Pausa cambió el estado real
  de `MediaSession` (`PAUSED ↔ PLAYING`) y el icono; Siguiente cambió la pista
  y actualizó portada/título/artista/duración/calidad; Anterior cambió la pista
  respetando la lógica existente. Los cambios se reflejaron en
  `dumpsys media_session`.
- **Cierre y animación inversa:** una captura intermedia del cierre con chevron
  muestra la tarjeta reduciéndose y desplazándose hacia el widget con
  opacidad decreciente; al finalizar, el widget vuelve a quedar completamente
  visible y la reproducción continúa. La superficie del widget sigue siendo la
  única zona con `PendingIntent` de apertura; no quedan controles en el widget.
- **Observación del entorno:** el dispositivo presentó toques fantasma que
  abrieron apps ajenas y movieron páginas del launcher durante algunas
  capturas; las pruebas se reintentaron. No se completó físicamente mover el
  widget a las zonas superior/central para comparar `sourceBounds` en varias
  posiciones; la lógica de contención/desplazamiento está implementada y el
  caso inferior real sí se verificó.
