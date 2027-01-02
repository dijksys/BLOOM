<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="BLOOM.png">
    <source media="(prefers-color-scheme: light)" srcset="assets/brand/bloom_logo_dark.png">
    <img src="assets/brand/bloom_logo_dark.png" width="160" alt="BLOOM — Reproductor de música local">
  </picture>
</p>

<h1 align="center">BLOOM</h1>

<p align="center">
  Reproductor de música local, minimalista y offline-first.
</p>

<p align="center">
  <img alt="Flutter 3.50.4" src="https://img.shields.io/badge/Flutter-3.50.4-02569B?style=flat-square&amp;logo=flutter&amp;logoColor=white">
  <img alt="Dart 3.14.4" src="https://img.shields.io/badge/Dart-3.14.4-0175C2?style=flat-square&amp;logo=dart&amp;logoColor=white">
  <img alt="Android 7.0+ (API 24+)" src="https://img.shields.io/badge/Android-7.0%2B%20(API%2024%2B)-3DDC84?style=flat-square&amp;logo=android&amp;logoColor=white">
  <img alt="SQLite + Drift" src="https://img.shields.io/badge/SQLite-Drift-003B57?style=flat-square&amp;logo=sqlite&amp;logoColor=white">
  <img alt="Licencia MIT" src="https://img.shields.io/badge/Licencia-MIT-111111?style=flat-square">
</p>

**BLOOM** es un reproductor de música local para Android: ligero, minimalista,
offline-first y con una interfaz blanca donde las portadas son el único
elemento visual con color.

- **Versión:** `1.0.0+1`
- **Plataforma inicial:** Android (probado en Moto G34 5G, Android 15 / API 35)
- **Framework:** Flutter 3.50.4 · Dart 3.14.4
- **Almacenamiento:** SQLite local mediante Drift
- **Reproducción:** `just_audio` + `audio_service` + `audio_session`

BLOOM no usa Internet, no requiere cuenta ni backend y no envía datos a ningún
servidor. Todo lo que muestra (canciones, playlists, historial, estadísticas y
preferencias) vive en el dispositivo.

---

## 1. Objetivo del proyecto

Construir un reproductor musical local sólido, con una arquitectura modular y
escalable, sin funcionalidades ajenas al alcance (streaming, cuentas, nube,
recomendaciones con IA, letras, ecualizador avanzado, redes sociales o pagos).

La primera versión cubre el ciclo completo: descubrir la música del dispositivo
con permiso de audio, indexarla en SQLite, navegar por la biblioteca, crear y
organizar playlists, buscar, reproducir con controles del sistema y continuar la
reproducción en segundo plano.

---

## 2. Funcionalidades implementadas

| Módulo | Qué hace |
|---|---|
| **Inicio** | Saludo con cantidades reales (canciones y playlists), **Más escuchadas** (máx. 6 tarjetas horizontales compactas en 2 columnas × 3 filas, con portada pequeña a la izquierda, título/artista o cantidad de canciones a la derecha y orden por reproducciones válidas reales) y **Mis canciones** (máx. 8, orden alfabético) con **Ver más**. |
| **Música** | Biblioteca completa ordenada por título y artista, lista perezosa (`ListView.builder`), portada, título, artista, reproducción desde la selección y actualización de la biblioteca. |
| **Playlists** | Crear, renombrar, eliminar, añadir/quitar canciones, reproducir en el orden definido, portada compuesta (hasta 4 portadas) y fijar playlists. Máximo **dos** fijadas, garantizado por una transacción en la capa de datos; la tercera se rechaza con un aviso claro y nunca se desfija nada en silencio. |
| **Buscar** | Búsqueda local de canciones (título, artista, álbum) y playlists con *debounce* de 300 ms, historial persistente en SQLite (sin vacías ni duplicados consecutivos), recuperación, borrado individual y limpieza total. |
| **Ajustes** | Tres tarjetas redondeadas independientes (`#F5F5F5`, radio 20, borde `#EEEEEE`, sin sombra) con sus encabezados fuera y encima de cada contenedor: **Biblioteca musical** (estado del permiso de audio, explorar nuevamente, última actualización y canciones indexadas), **Historial** (cantidad de búsquedas y limpieza del historial) y **Acerca de** (logo, nombre, versión instalada y descripción). La repetición y la reproducción aleatoria se controlan desde el reproductor a pantalla completa. |
| **Reproductor completo** | Tarjeta independiente (`#F5F5F5`, esquinas redondeadas) con encabezado **REPRODUCIENDO**, portada (con sustitución neutral de BLOOM si no hay arte real), título, artista, barra de progreso interactiva con tiempos, información técnica verificada y controles: repetir, anterior, reproducir/pausar, siguiente, aleatorio. Debajo, separada, la misma navegación flotante global de BLOOM. |
| **Reproductor compacto** | Píldora de 64 dp encima de la navegación, con portada, título, artista, pausa/play y siguiente; tocarla abre el reproductor completo; se oculta si no hay pista seleccionada. |
| **Navegación** | Overlay flotante transparente sobre el contenido con dos píldoras independientes: Inicio / Música / Playlists / Buscar y Ajustes, sin etiquetas de texto, con estado seleccionado discreto (icono negro + punto), superficie blanca translúcida con desenfoque sutil individual y sombra discreta. El contenido se desplaza por detrás y las listas reservan espacio inferior para que la última fila quede visible. |
| **Segundo plano** | Servicio en primer plano de tipo `mediaPlayback` vía `audio_service`, notificación multimedia con portada, título, artista, progreso y cinco controles (anterior, aleatorio, reproducir/pausar, repetición, siguiente) sincronizados con la app; selector de salida nativo de Android; reproducción con pantalla apagada, en otras apps y tras retirar BLOOM de recientes. |
| **Widget Android** | **BLOOM Player**, widget nativo 2 × 1 con portada, título y artista; superficie blanca horizontal completamente pulsable que abre un reproductor flotante translúcido sobre el escritorio con portada, información, progreso interactivo, calidad técnica y controles Anterior, Reproducir/Pausar y Siguiente. Usa la misma sesión multimedia que la app. |

---

## 3. Tecnologías y dependencias

| Paquete | Versión | Uso |
|---|---|---|
| `flutter_riverpod` | ^3.5.0 | Estado e inyección de dependencias por funcionalidad. |
| `drift` / `drift_flutter` | ^2.36.0 / ^0.3.1 | SQLite tipado, DAOs, consultas reactivas, transacciones y migraciones. |
| `just_audio` | ^0.10.6 | Motor de reproducción, cola, progreso y búsqueda. |
| `audio_service` | ^0.18.19 | Servicio en segundo plano, sesión multimedia, notificación y controles del sistema. |
| `audio_session` | ^0.2.4 | Enfoque de audio, interrupciones y desconexión de auriculares. |
| `lucide_icons_flutter` | ^4.0.5 | Iconografía Lucide. |
| `material_ui` | ^1.1.0 | Biblioteca Material de Flutter 3.50 (`flutter/material.dart` está deprecado en esta versión). |
| `package_info_plus` | ^10.2.2 | Versión instalada mostrada en Ajustes. |
| `path_provider`, `path`, `collection` | — | Rutas, utilidades y colecciones. |

Dependencias de desarrollo: `drift_dev`, `build_runner`, `flutter_lints`,
`flutter_launcher_icons`, `image` y `crypto` (solo para generar y verificar los
recursos de marca).

**Decisiones tecnológicas**

- **Kotlin nativo** se usa únicamente para lo que Dart no ofrece con fiabilidad:
  permisos de audio, consulta a `MediaStore.Audio`, extracción de metadatos
  técnicos reales y portadas embebidas. Se expone mediante el canal
  `com.bloom.bloom/media`.
- **No se usa Go ni Rust.** SQLite, la reproducción y el acceso a archivos se
  resuelven con Dart y Kotlin dentro de una única app Flutter.
- **`audio_metadata_reader` no se usa en producción:** los archivos se exponen
  como `content://` de MediaStore, así que los metadatos técnicos se leen con
  `MediaExtractor`/`MediaMetadataRetriever` y análisis de cabeceras FLAC/WAV en
  Kotlin, detrás de la interfaz `AudioTechnicalMetadataReader`.
- **Sin generación de código para Riverpod:** los proveedores son manuales y
  explícitos para mantener el proyecto pequeño.
- **Drift** sí usa generación de código (`build_runner`); los archivos `.g.dart`
  están versionados y el CI los regenera antes de analizar.

---

## 4. Requisitos

- Flutter **3.50.4** (canal stable) con Dart 3.14.4.
- JDK **21** (el proyecto usa AGP 9.3.1, Gradle 9.5.0 y Kotlin 2.4.20).
- Android SDK con plataforma **API 36** (compileSdk/targetSdk 36, minSdk 24).
- Dispositivo o emulador Android 7.0+ (API 24+). Para permisos de audio se
  aplican las reglas de Android 13+ (ver más abajo).
- `adb` para instalar y probar en dispositivo.

---

## 5. Instalación y ejecución

```bash
flutter pub get
dart run build_runner build
flutter run
```

Compilar e instalar la versión de depuración:

```bash
flutter build apk --debug
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell am start -n com.bloom.bloom/.MainActivity
```

Regenerar y verificar los recursos de marca e iconos de launcher (la fuente de
verdad es `BLOOM.png`; el generador nunca lo modifica):

```bash
dart run tool/generate_brand_assets.dart
dart run flutter_launcher_icons
dart run tool/verify_brand_assets.dart
```

> La build de release usa la firma de depuración del template; no hay
> configuración de firma de producción ni claves en el repositorio.

---

## 6. Arquitectura

Monolito modular organizado por funcionalidades. Cada módulo separa
presentación, dominio y datos, y se comunica con los demás mediante contratos
pequeños. La interfaz nunca ejecuta SQL ni habla directamente con `just_audio`:
consume `PlaybackController` y los repositorios a través de Riverpod.

```
Presentación (widgets + providers)
        │
Dominio (entidades, contratos, reglas: umbral de escucha, popularidad, cola)
        │
Datos (repositorios Drift)  ──  Plataforma (Android nativo vía MethodChannel)
        │
SQLite (Drift)               MediaStore · permisos · metadatos · portadas
```

Reglas aplicadas:

- Repositorios abstractos en `domain/` e implementaciones Drift en `data/`.
- Un único servicio de reproducción (`BloomAudioHandler`) implementa
  `AudioHandler` de `audio_service` y el contrato `PlaybackController`.
- `just_audio` solo se usa dentro de `lib/features/player/data/`.
- Los repositorios no filtran tipos de Drift: la interfaz trabaja con entidades
  de dominio (`Song`, `Playlist`, `TopItem`, `PlaybackState`…).
- Las operaciones asíncronas exponen carga/error/resultado mediante
  `AsyncValue`/estados explícitos.
- Migraciones versionadas en `lib/database/migrations/bloom_migrations.dart`.

Detalle completo en [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).

### Estructura de directorios

```
lib/
  main.dart
  app/                     bloom_app, app_shell, app_router, app_theme, app_providers,
                           app_initializer, app_tabs
  core/                    constants, errors, utils
  database/                bloom_database.dart, tables/, daos/, migrations/
  features/
    home/                  domain (PopularityService, HomeRepository), data, presentation
    music_library/         domain (Song, AudioLibraryScanner), data, presentation
    playlists/             domain, data, presentation
    search/                domain, data, presentation
    settings/              domain, data, presentation
    player/                domain (estado, tracker, formatos, cola), data (handler), presentation
  platform/
    audio_technical_metadata_reader.dart
    android/               bridge/, audio_library/, metadata/
  shared/widgets/          artwork, playlist_cover, song_tile, empty_state
android/app/src/main/kotlin/com/bloom/bloom/
  MainActivity.kt · MediaBridge.kt · MediaStoreScanner.kt
  TechnicalMetadataReader.kt · AlbumArtCache.kt
assets/                    brand/, images/, fonts/ (Inter + OFL)
test/                      helpers/, unit/, database/, widget/, brand/
tool/                      generate_brand_assets.dart, verify_brand_assets.dart
docs/                      ARCHITECTURE, DATABASE, AUDIO_PLAYBACK,
                           ANDROID_INTEGRATION, TESTING, BRAND
.github/workflows/ci.yml
```

---

## 7. Configuración de Android

- `applicationId` / `namespace`: `com.bloom.bloom`.
- `MainActivity` extiende `AudioServiceActivity` para que la notificación
  abra la actividad existente.
- Manifiesto (`android/app/src/main/AndroidManifest.xml`):
  - `READ_MEDIA_AUDIO` (Android 13+, API 33+).
  - `READ_EXTERNAL_STORAGE` con `maxSdkVersion="32"` (Android 12L y anteriores).
  - `WAKE_LOCK`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`.
  - Servicio `com.ryanheise.audioservice.AudioService` con
    `foregroundServiceType="mediaPlayback"` y `MediaButtonReceiver`.
  - **No** se solicita `MANAGE_EXTERNAL_STORAGE` ni acceso a todos los archivos.
- Tema de arranque blanco, también con el sistema en modo oscuro.
- Icono de launcher: fondo blanco `#FFFFFF` + marca oscura `#111111`
  (`assets/brand/bloom_logo_foreground.png` como foreground adaptativo al 44 %
  del lienzo, con margen dentro de la zona segura, y
  `assets/brand/bloom_logo_icon.png` como icono legado al 44 %), más capa
  `<monochrome>` a la misma escala para iconos temáticos de Android 13+.
  El manifiesto usa `android:icon="@mipmap/launcher_icon"` y
  `android:roundIcon="@mipmap/launcher_icon"`; no quedan iconos `ic_launcher`
  de Flutter en `res/`.
- Notificación multimedia: icono pequeño propio monocromático blanco
  `drawable/ic_stat_bloom` (variantes por densidad en `res/drawable-*`),
  configurado con `androidNotificationIcon: 'drawable/ic_stat_bloom'` en
  `AudioServiceConfig`. La portada del álbum sigue viniendo de `artUri`.

Detalle completo en [`docs/ANDROID_INTEGRATION.md`](docs/ANDROID_INTEGRATION.md).

### Android Home Widget

- **Añadir al escritorio:** mantener pulsado el escritorio → **Widgets** → **BLOOM** → **BLOOM Player** (2 × 1) → arrastrar a la pantalla de inicio.
- **Contenido:** solo portada real de la pista (o placeholder de BLOOM), título y artista. Sin controles de reproducción en el widget; sin reproducción muestra **BLOOM / Tu música local**. Toda la superficie es pulsable.
- **Interacción:** pulsar cualquier parte del widget abre **BLOOM Floating Player**, una Activity translúcida nativa sobre el escritorio con chevron de cierre, portada, título, artista, barra de progreso con tiempos, información técnica y controles **Anterior**, **Reproducir/Pausar** y **Siguiente**. La tarjeta se expande desde el rectángulo real del widget, queda ligeramente desplazada hacia abajo y lo cubre temporalmente; al cerrarse (chevron, atrás o toque exterior) se contrae hacia el widget sin pausar la reproducción.
- **Sincronización:** el overlay consulta la única `MediaSession` de `audio_service` mediante `MediaBrowserCompat`/`MediaControllerCompat`; los tres controles ejecutan `transportControls` sobre `BloomAudioHandler`, sin un segundo reproductor ni cola. Flutter publica una instantánea ligera mediante `home_widget` (título, artista, ruta de portada, duración y texto técnico) solo cuando cambian datos visibles del widget; el estado play/pausa no reconstruye el RemoteViews.
- **Limitaciones conocidas:** el launcher del Moto G34 asigna al 2 × 1 un ancho aproximado de 162 dp, por lo que títulos/artistas largos se truncan con ellipsis; si Android fuerza la detención del paquete, el widget conserva la última instantánea y el overlay no puede controlar la sesión; no se usa `SYSTEM_ALERT_WINDOW` ni un servicio adicional; la expansión usa escala/traslación nativa desde `Intent.sourceBounds` (no un Hero Flutter). En API 31+ el PendingIntent de apertura es mutable y explícito hacia la Activity no exportada porque Android descarta `sourceBounds` con `FLAG_IMMUTABLE`.

### Permisos y biblioteca local

1. Al abrir BLOOM se comprueba el permiso de audio; si no está concedido se
   solicita al sistema.
2. Si se deniega, Inicio muestra una explicación y el botón **Conceder
   permiso**. Si queda bloqueado permanentemente, el botón abre los ajustes de
   la app.
3. Con permiso concedido se consulta `MediaStore.Audio` (solo `IS_MUSIC != 0`,
   MIME `audio/*`, tamaño > 0 y `IS_PENDING = 0` en API 29+) y se sincroniza con
   SQLite de forma incremental:
   - canciones nuevas se insertan;
   - las modificadas actualizan metadatos solo si cambió `modifiedAt`/tamaño;
   - las desaparecidas se marcan `is_available = 0` sin borrar estadísticas ni
     pertenencia a playlists;
   - si MediaStore reasigna el `_ID`, se revincula por huella (título, artista,
     duración y tamaño) conservando `id`, reproducciones y playlists.
4. La identidad persistente es `songs.id`; `source_id` y `content_uri` son la
   referencia actual a MediaStore.
5. Los metadatos técnicos (códec, bitrate, frecuencia, profundidad de bits,
   canales) solo se rellenan si se verifican realmente; si no, quedan `NULL` y
   la interfaz omite esos valores.

---

## 8. Base de datos

SQLite mediante Drift, esquema versión **1**, con claves foráneas activas
(`PRAGMA foreign_keys = ON`) e índices para orden, búsqueda y relaciones.

Tablas: `songs`, `playlists`, `playlist_tracks` (tabla intermedia con orden por
`position`), `search_history`, `playback_history` y `app_preferences`
(clave/valor para preferencias y estado mínimo de reproducción).

- Las fechas se guardan como epoch en milisegundos.
- Las operaciones relacionadas usan transacciones (sincronización de escaneo,
  fijado con límite de dos, alta/baja de canciones en playlists, registro de
  reproducción válida).
- Las migraciones futuras se registran paso a paso en `BloomMigrations`.

Detalle completo en [`docs/DATABASE.md`](docs/DATABASE.md).

---

## 9. Reproducción y segundo plano

- Un solo `AudioPlayer` de `just_audio` dentro de `BloomAudioHandler`.
- `AudioService.init` se ejecuta una vez en `main` con el canal
  `com.bloom.bloom.playback` y `androidStopForegroundOnPause: false` para poder
  reanudar desde la notificación en segundo plano.
- La cola, el índice, el origen (`home`, `music`, `playlist`, `search`), la
  repetición y el aleatorio viven en el handler; la interfaz solo lee
  `PlaybackState` y llama a `PlaybackController`.
- El aleatorio se implementa con un orden efectivo propio (la pista actual
  queda primera y el resto se baraja) sin mezclarlo con la repetición.
- `audio_session` configura el uso como música y pausa ante interrupciones y
  `becomingNoisy` (desconexión de auriculares).
- Estadísticas: una reproducción es válida al escuchar **30 s** o el **50 %**
  de una canción corta (≤ 60 s); se cuenta una sola vez por sesión de pista en
  una transacción que marca la sesión en `playback_history` e incrementa
  `songs.play_count`/`last_played_at`.
- Al terminar la cola sin repetición, el reproductor se detiene en estado de
  pausa (no queda "reproduciendo" en el final).
- Se persiste la última cola, pista, posición, origen, repetición y aleatorio
  para restaurar la sesión en pausa al reiniciar la app.

Detalle completo en [`docs/AUDIO_PLAYBACK.md`](docs/AUDIO_PLAYBACK.md).

---

## 10. Recursos gráficos y marca

La única fuente de identidad es **`BLOOM.png`** en la raíz (PNG 1080×1080 RGBA,
marca blanca con fondo transparente y bordes suavizados). El original no se
modifica; el generador lee `BLOOM.png`, comprueba su SHA-256 y escribe copias
exactas y variantes derivadas:

| Recurso | Dimensiones | Uso |
|---|---|---|
| `BLOOM.png` | 1080×1080 RGBA | Original intacto (fuente de verdad). |
| `assets/brand/bloom_logo_original.png` | 1080×1080 RGBA | Copia exacta del original (mismo SHA-256). |
| `assets/brand/bloom_logo.png` | 1080×1080 RGBA | Marca blanca transparente para superficies oscuras. |
| `assets/brand/bloom_logo_dark.png` | 1024×1024 RGBA | Marca `#111111` transparente para superficies claras: Ajustes y README en tema claro. |
| `assets/brand/bloom_logo_foreground.png` | 1024×1024 RGBA | Foreground adaptativo: marca oscura sobre transparente, centrada y dimensionada (44 % del lienzo, dentro de la zona segura). |
| `assets/brand/bloom_logo_icon.png` | 1024×1024 RGBA | Icono legado: fondo blanco `#FFFFFF` + marca oscura al 44 %. |
| `assets/brand/bloom_notification_icon.png` | 512×512 RGBA | Icono monocromático blanco para notificaciones (sin fondo). |
| `android/.../drawable*/ic_stat_bloom.png` | 24–96 px (1×–4×) | Icono pequeño real de la notificación (`drawable/ic_stat_bloom`). |
| `assets/images/cover_placeholder.png` | 600×600 RGBA | Sustitución neutral de portada (marca original en gris `#D4D4D4` sobre `#F5F5F5`). |
| `assets/fonts/Inter-Variable.ttf` + `OFL.txt` | — | Tipografía Inter (SIL OFL 1.1). |

- **Ajustes:** tres tarjetas `#F5F5F5` con radio 20 dp, borde `#EEEEEE`,
  padding interior 16/14 dp y encabezados externos encima de cada tarjeta
  (Biblioteca musical, Historial y Acerca de); el logo de la sección
  Acerca de se muestra con `bloom_logo_dark.png` dentro de un contenedor
  blanco de 52×52 dp, radio 14 dp y borde `#EEEEEE` (sin fondo negro).
- **Launcher Android:** `flutter_launcher_icons` genera `launcher_icon`
  (fondo `#FFFFFF`, foreground oscuro, capa monochrome) y los mipmaps legados.
  Los antiguos `mipmap-*/ic_launcher.png` de Flutter fueron eliminados.
- **Notificación:** `androidNotificationIcon: 'drawable/ic_stat_bloom'`; no se
  usa el icono de launcher ni la portada como icono pequeño.
- **README:** el encabezado usa `<picture>`: `BLOOM.png` en tema oscuro y
  `bloom_logo_dark.png` en tema claro (con `bloom_logo_dark.png` como
  alternativa).

Generación y verificación reproducibles:

```bash
dart run tool/generate_brand_assets.dart   # variantes + drawables de notificación
dart run flutter_launcher_icons            # mipmaps, adaptive y monochrome
dart run tool/verify_brand_assets.dart     # falla con código != 0 si algo no cumple
```

`tool/verify_brand_assets.dart` comprueba integridad SHA-256 del original y de
sus copias, existencia/dimensiones de todos los PNG, píxeles visibles y
transparencia del foreground y del icono de notificación, proporción de la
marca en los iconos de launcher (41–47 % del lienzo en icono legado, foreground
adaptativo y capa monocromática), fondo claro de los iconos de app,
configuración del launcher y manifiesto, ausencia de iconos Flutter obsoletos,
uso del icono oscuro en Ajustes, configuración de `androidNotificationIcon` y
recursos referenciados por el README. El logo oscuro de Ajustes/README, el
icono de notificación y la portada de sustitución conservan su escala. Estas
mismas comprobaciones se ejecutan en las pruebas y en el CI. Detalles en
[`docs/BRAND.md`](docs/BRAND.md).

## 11. Pruebas
## 11. Pruebas

```bash
flutter analyze --fatal-infos
flutter test --coverage
```

La suite cubre tres niveles (156 pruebas automatizadas):

- **Unitarias:** popularidad y límites, umbral de reproducción válida (una vez
  por sesión, canciones cortas, configurable), formatos técnicos sin valores
  inventados, orden de cola/repetición, playlists (orden, nombres) y formateo.
- **Base de datos (SQLite real):** tablas, claves foráneas, cascadas,
  transacciones, migración inicial, persistencia tras cerrar y reabrir, escaneo
  incremental sin duplicados, conservación de estadísticas/playlists al
  actualizar o eliminar archivos, revinculación, límite de dos fijadas, CRUD de
  playlists, búsqueda parametrizada con escape de comodines, historial,
  preferencias y estadísticas.
- **Widgets/integración:** navegación entre las cinco secciones, estados vacíos
  y permisos, escaneo, límite de 8 y de 6, reproductor compacto, reproductor
  completo con sus controles y progreso, transición Hero del reproductor,
  actualización del compacto ante
  cambios externos del motor, playlists de extremo a extremo, búsqueda con
  debounce e historial, Inicio con tarjetas compactas 2×3 (portadas pequeñas,
  geometría, textos truncados, reproducción de canción/playlist y resoluciones),
  ajustes en tarjetas con encabezados externos y sección Acerca de (estructura,
  estilos, historial, permiso bloqueado, explorando, resoluciones
  320×720/360×800/393×852 y fuentes ampliadas) y teclado abierto sin desbordes.
- **Marca y recursos Android** (`test/brand/`): ejecutan el verificador de
  identidad gráfica para impedir regresiones de transparencia, iconos Flutter
  obsoletos, fondo negro del launcher, `roundIcon` ausente, icono de
  notificación ausente o referencias rotas en el README.

Las pruebas de audio real y segundo plano se hicieron en un **Moto G34 5G**
(Android 15 / API 35). Resultados, evidencias y limitaciones en
[`docs/TESTING.md`](docs/TESTING.md).

---

## 12. Integración continua (GitHub Actions)

`.github/workflows/ci.yml` se ejecuta en `push` y `pull_request` hacia `main`
con permisos de solo lectura (`contents: read`):

1. Checkout (`actions/checkout@v4`).
2. Java 21 (`actions/setup-java@v4`).
3. Flutter 3.50.4 stable con caché (`subosito/flutter-action@v2`).
4. `flutter pub get`.
5. `dart run tool/generate_brand_assets.dart` (regenera recursos de marca).
6. `dart run flutter_launcher_icons` (regenera iconos Android).
7. `dart run tool/verify_brand_assets.dart` (falla si la identidad gráfica no
   es válida).
8. `dart run build_runner build`.
9. `dart format --output=none --set-exit-if-changed .`.
10. `flutter analyze --fatal-infos`.
11. `flutter test --coverage`.
12. `flutter build apk --debug`.
13. Publicación del APK de verificación como artefacto temporal.

El workflow no contiene secretos ni claves privadas; el YAML se valida en local
y se comprueba su ejecución tras cada push a `main`.

---

## 13. Limitaciones conocidas

- **Desconexión de auriculares:** la app pausa ante `becomingNoisy` de
  `audio_session`, pero no se pudo verificar físicamente porque no había
  auriculares/Bluetooth conectados y el entorno no permite inyectar ese evento.
- **Pantalla de bloqueo con seguridad:** el dispositivo no tiene bloqueo de
  pantalla configurado; se verificaron controles con pantalla apagada,
  notificación, sesión multimedia y comandos del sistema, no una pantalla de
  bloqueo con PIN.
- **Firma de release:** la build de release usa la firma de depuración; no hay
  configuración de firma de producción.
- **GitHub Actions:** el workflow se valida y ejecuta en local; cualquier
  ejecución remota depende de que GitHub Actions esté habilitado en el
  repositorio.
- **Widget Android / overlay:** el widget nativo está orientado a Android 7.0+
  (API 24+); el launcher del Moto G34 asigna al 2 × 1 aproximadamente
  162 × 77 dp, por lo que textos extensos se truncan. El reproductor flotante
  es una Activity translúcida (no un overlay de sistema) y usa `sourceBounds`
  para expandirse desde el widget; si el launcher no lo proporciona, aplica el
  fallback centrado inferior. Si el sistema o el usuario fuerza la detención
  del paquete, el widget conserva la última instantánea y el overlay no puede
  controlar la sesión.
- Los archivos de prueba usados en el dispositivo (audio de ejemplo) no forman
  parte del repositorio.

---

## 14. Documentación adicional

- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — módulos, contratos y decisiones.
- [`docs/DATABASE.md`](docs/DATABASE.md) — esquema, índices, claves y migraciones.
- [`docs/AUDIO_PLAYBACK.md`](docs/AUDIO_PLAYBACK.md) — reproducción, cola, estadísticas y segundo plano.
- [`docs/ANDROID_INTEGRATION.md`](docs/ANDROID_INTEGRATION.md) — manifiesto, permisos, MediaStore y Kotlin.
- [`docs/TESTING.md`](docs/TESTING.md) — pruebas automatizadas y físicas.
- [`docs/BRAND.md`](docs/BRAND.md) — recursos gráficos y origen.

---

## 15. Licencia

El proyecto se distribuye bajo **MIT License**; consulta [`LICENSE`](LICENSE).
La tipografía Inter se incluye bajo SIL Open Font License 1.1
(`assets/fonts/OFL.txt`). El logotipo original (`BLOOM.png`) forma parte de la
identidad visual del proyecto.
