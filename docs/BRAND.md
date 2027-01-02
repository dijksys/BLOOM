# Identidad gráfica de BLOOM

## 1. Fuente de verdad

- **Archivo original:** `BLOOM.png` en la raíz del repositorio.
- **Formato:** PNG, 1080×1080, RGBA de 8 bits, marca **blanca** (`#FFFFFF`) con
  fondo transparente y bordes suavizados (símbolo "B" estilizado en cinta).
- **SHA-256:**
  `15d7010332ffbaced7bb679eab4bcd5dc318d9b1b00b9f448ddf393983fa0f99`
- **Reglas:** el original no se modifica, no se recorta, no pierde
  transparencia y no se sobrescribe durante la generación. El generador lee
  siempre `BLOOM.png` (no una copia derivada) y comprueba su SHA-256 antes de
  escribir nada.
- `assets/brand/bloom_logo_original.png` y `assets/brand/bloom_logo.png` son
  copias byte a byte del original (mismo SHA-256).

## 2. Variantes generadas y uso

| Recurso | Dimensiones | Fondo | Color de marca | Uso |
|---|---|---|---|---|
| `BLOOM.png` | 1080×1080 RGBA | Transparente | Blanco `#FFFFFF` | Original intacto; README en tema oscuro (`prefers-color-scheme: dark`). |
| `assets/brand/bloom_logo_original.png` | 1080×1080 RGBA | Transparente | Blanco `#FFFFFF` | Copia exacta de integridad del original. |
| `assets/brand/bloom_logo.png` | 1080×1080 RGBA | Transparente | Blanco `#FFFFFF` | Logo blanco para superficies oscuras. |
| `assets/brand/bloom_logo_dark.png` | 1024×1024 RGBA | Transparente | `#111111` | Logo oscuro para superficies claras: Ajustes y README en tema claro. |
| `assets/brand/bloom_logo_foreground.png` | 1024×1024 RGBA | Transparente | `#111111` | Foreground adaptativo Android (capa `foreground` y `monochrome`). Marca centrada al 44 % del lienzo. |
| `assets/brand/bloom_logo_icon.png` | 1024×1024 RGBA | `#FFFFFF` opaco | `#111111` | Icono legado de la app (`flutter_launcher_icons.image_path`). |
| `assets/brand/bloom_notification_icon.png` | 512×512 RGBA | Transparente | Blanco `#FFFFFF` | Variante maestra del icono monocromático de notificación. |
| `android/app/src/main/res/drawable/ic_stat_bloom.png` y `drawable-*dpi/ic_stat_bloom.png` | 96 / 24, 36, 48, 72, 96 px | Transparente | Blanco `#FFFFFF` | Icono pequeño real de la notificación multimedia (`drawable/ic_stat_bloom`). |
| `assets/images/cover_placeholder.png` | 600×600 RGBA | `#F5F5F5` opaco | `#D4D4D4` | Portada neutral de sustitución cuando una pista no tiene arte. |

Resumen de usos para no confundirlos:

| Recurso | Uso |
|---|---|
| Logo blanco (`bloom_logo.png`) | Superficies oscuras |
| Logo oscuro (`bloom_logo_dark.png`) | Superficies claras |
| Launcher (`launcher_icon` / `bloom_logo_icon.png`) | Icono principal Android |
| Foreground (`bloom_logo_foreground.png` / `ic_launcher_foreground`) | Icono adaptativo |
| Monocromático blanco (`bloom_notification_icon.png` / `drawable/ic_stat_bloom`) | Notificación multimedia |
| Portada neutral (`cover_placeholder.png`) | Sustitución de artwork |

**El icono de notificación no es el icono de la aplicación:** es una silueta
monocromática blanca sin fondo, sin recuadro, sin sombras y sin texto, usada
solo como icono pequeño de la notificación. La portada del álbum sigue
mostrándose desde `artUri` del `MediaItem`; no se sustituye por el logo.

## 3. Generador (`tool/generate_brand_assets.dart`)

Problema corregido: la versión anterior derivaba la opacidad de la marca de la
opacidad del fondo (`inkA = background alpha`), por lo que con fondo
transparente el foreground adaptativo se generaba completamente transparente.

Algoritmo actual, con parámetros separados:

- `backgroundRgb` + `backgroundOpacity` (opacidad del fondo, 0 = transparente).
- `inkRgb` + `markOpacity` (color y opacidad de la marca, independientes del
  fondo).
- Máscara de alfa extraída del original (recortada a su caja visible) y
  reescalada con interpolación cúbica conservando proporciones.
- Composición *source-over* por píxel: `outA = sa + da·(1 − sa)`,
  `outRGB = (inkRGB·sa + dstRGB·da·(1 − sa)) / outA`. Con fondo transparente
  (`da = 0`) los píxeles de la marca conservan su alfa suavizado y su color
  (`#111111`, `#FFFFFF`, etc.).
- Posicionamiento centrado; sin deformaciones.

Proporciones usadas: logo oscuro 86 %, foreground adaptativo 44 %, icono
legado 44 %, notificación 84 %, portada neutral 50 % del lado del lienzo
(escalando el lado mayor de la caja original 569×650 px). El foreground y el
icono legado comparten el 44 % para que la marca se vea aproximadamente al 70 %
del área circular segura sin tocar los límites de la máscara; la capa
monocromática usa el mismo foreground y conserva la misma escala. El logo
oscuro, el logo blanco original, el icono de notificación y la portada neutral
no cambiaron de tamaño.

Validaciones del generador:

- Comprueba el SHA-256 del original antes de empezar y que no cambió al
  terminar.
- Rechaza un original ausente, no PNG, con dimensiones distintas de 1080×1080,
  completamente transparente, sin transparencia o con píxeles de color.
- Al finalizar ejecuta `verifyBrandAssets()` y termina con código de error si
  algún recurso no es válido.
- Es idempotente: ejecutarlo repetidamente produce los mismos bytes y nunca
  degrada los recursos.

```bash
dart run tool/generate_brand_assets.dart
dart run flutter_launcher_icons
dart run tool/verify_brand_assets.dart
```

## 4. Icono de launcher Android

Configuración en `pubspec.yaml` (`flutter_launcher_icons` 0.14.4):

```yaml
flutter_launcher_icons:
  android: "launcher_icon"
  ios: false
  image_path: "assets/brand/bloom_logo_icon.png"
  adaptive_icon_background: "#FFFFFF"
  adaptive_icon_foreground: "assets/brand/bloom_logo_foreground.png"
  adaptive_icon_foreground_inset: 0
  adaptive_icon_monochrome: "assets/brand/bloom_logo_foreground.png"
  min_sdk_android: 21
```

Resultado:

- **Fondo adaptativo:** blanco `#FFFFFF` (`values/colors.xml`,
  `ic_launcher_background`).
- **Foreground adaptativo:** marca `#111111` sobre transparente, centrada y al
  44 % del lienzo (la zona segura de Android es 66/108 dp; con `inset: 0%` la
  marca mide ~47,5 dp de alto, aproximadamente el 70 % del área circular
  segura).
- **Monocromático (Android 13+):** `drawable-*/ic_launcher_monochrome.png`
  generado desde el mismo foreground; el launcher lo tiñe según el tema.
- **Icono legado:** `mipmap-*/launcher_icon.png` (48–192 px según densidad) con
  fondo blanco y marca oscura.
- `mipmap-anydpi-v26/launcher_icon.xml` incluye `<background>`,
  `<foreground>` y `<monochrome>`.
- `AndroidManifest.xml` usa `android:icon="@mipmap/launcher_icon"` y
  `android:roundIcon="@mipmap/launcher_icon"`; ambos apuntan a la misma marca
  actual (sin un segundo icono redondo distinto).
- **Limpieza:** se eliminaron los antiguos `mipmap-*/ic_launcher.png` (icono
  azul predeterminado de Flutter). No queda ningún recurso `ic_launcher.png`
  bajo `res/` ni referencia a `@mipmap/ic_launcher`.

### 4.1 Iconografía en el panel de volumen

El panel de volumen del Moto G34 5G es una ventana de `com.android.systemui`
(`VolumeDialogImpl`) con la extensión de volumen múltiple de Motorola. El
icono de nota musical representa el flujo multimedia genérico del sistema y el
botón circular inferior pertenece también a los controles de SystemUI/Motorola
(volumen adicional/efecto del sistema); ninguno es un icono de BLOOM ni se
puede cambiar desde esta aplicación. La identidad de BLOOM se comprueba en el
paquete instalado (`android:icon`/`android:roundIcon` → `launcher_icon`) y en
la notificación/controles multimedia (`drawable/ic_stat_bloom`), donde se
muestra la marca monocromática blanca actual. No se modifica SystemUI ni se
sustituye el indicador genérico de volumen.

## 5. Icono de notificación multimedia

- `AudioServiceConfig` en `lib/app/app_initializer.dart` configura
  `androidNotificationIcon: 'drawable/ic_stat_bloom'`.
- `audio_service` 0.18.19 resuelve el recurso con
  `getIdentifier("ic_stat_bloom", "drawable", packageName)`; el recurso existe
  en `drawable/`, `drawable-mdpi`, `hdpi`, `xhdpi`, `xxhdpi` y `xxxhdpi`.
- Características del PNG: marca blanca (`#FFFFFF`), fondo transparente, sin
  colores adicionales, sin recuadro, sin sombras, sin texto, centrada al 84 %
  del lienzo (tamaños base 24/36/48/72/96 px para 24 dp).
- La notificación conserva título, artista, portada (`artUri`), pausa/play,
  anterior y siguiente; no se modificó `BloomAudioHandler`.

## 6. Ajustes (sección Aplicación)

`lib/features/settings/presentation/settings_page.dart` organiza las tres
secciones existentes en tarjetas privadas `_SettingsSectionCard`: fondo
`BloomColors.subtle` (`#F5F5F5`), radio 20 dp, borde `#EEEEEE` de 1 dp, sin
elevación ni sombra, padding interior 16/14 dp y `ClipRRect` + `Material`
transparente para recortar el ripple. Los encabezados externos
(`_SectionTitle`: **Biblioteca musical**, **Historial** y **Acerca de**) viven
fuera y encima de cada tarjeta, con 8 dp de separación; las filas conservan
`_SettingsRow` con divisores internos y sin divisor en el último elemento. La
sección Acerca de mantiene el logo
`assets/brand/bloom_logo_dark.png` dentro de un contenedor de 52×52 dp con
fondo blanco, radio 14 dp, borde `#EEEEEE`, sin sombra y con padding de 9 dp;
`BoxFit.contain`, nombre BLOOM, versión instalada y descripción sin cambios.

## 7. README (tema claro y oscuro)

El encabezado de `README.md` usa un bloque `<picture>` compatible con GitHub:

- `prefers-color-scheme: dark` → `BLOOM.png` (marca blanca original).
- `prefers-color-scheme: light` → `assets/brand/bloom_logo_dark.png`.
- `<img>` alternativo → `assets/brand/bloom_logo_dark.png` a 160 px de ancho.

Debajo se muestran el nombre BLOOM, la descripción breve y los indicadores
tecnológicos (Flutter, Dart, Android, SQLite/Drift y licencia MIT).

## 8. Verificación (`tool/verify_brand_assets.dart`)

Se ejecuta con `dart run tool/verify_brand_assets.dart` (código de salida ≠ 0
si falla) y también desde `test/brand/` y el CI. Comprueba:

1. `BLOOM.png` existe, mide 1080×1080, es marca blanca con transparencia y su
   SHA-256 coincide con el esperado.
2. `bloom_logo_original.png` y `bloom_logo.png` tienen exactamente el mismo
   SHA-256 que el original.
3. Existen todos los recursos derivados (marca, iconos, notificación, drawables
   Android, mipmaps, XML del launcher).
4. Cada PNG tiene las dimensiones esperadas.
5. `bloom_logo_foreground.png` y los `ic_launcher_foreground.png` /
   `ic_launcher_monochrome.png` tienen píxeles visibles (no son transparentes)
   y conservan fondo transparente.
5b. Proporción de la marca en los iconos de launcher: mide el bounding box de
   los píxeles visibles y exige que el lado mayor esté entre el 41 % y el 47 %
   del lienzo (objetivo 44 %) en `bloom_logo_icon.png`, los
   `mipmap-*/launcher_icon.png`, `bloom_logo_foreground.png`,
   `drawable-*/ic_launcher_foreground.png` y
   `drawable-*/ic_launcher_monochrome.png`. Esta comprobación no se aplica al
   logo oscuro, al logo blanco original, al icono de notificación ni a la
   portada neutral.
6. Los recursos de notificación (marca y `ic_stat_bloom`) tienen píxeles
   blancos visibles y fondo transparente.
7. Los logos oscuros, foreground y notificación conservan transparencia.
8. Los iconos de app (`bloom_logo_icon.png` y `mipmap-*/launcher_icon.png`) son
   opacos, con fondo claro suficiente y marca oscura visible; `colors.xml` fija
   `ic_launcher_background` en `#FFFFFF` o `#F5F5F5`.
9. No existe ningún `ic_launcher.png` obsoleto de Flutter, el manifiesto usa
   `@mipmap/launcher_icon` en `android:icon` y `android:roundIcon`,
   `pubspec.yaml` configura el launcher y `launcher_icon.xml` incluye
   foreground y monochrome.
10. `README.md` contiene el `<picture>` con fuentes claro/oscuro y todos los
    recursos locales referenciados existen; `app_initializer.dart` configura
    `drawable/ic_stat_bloom` y `settings_page.dart` usa `bloom_logo_dark.png`.

## 9. Tipografía e iconografía

- **Inter** variable (`assets/fonts/Inter-Variable.ttf`), licencia SIL OFL 1.1
  en `assets/fonts/OFL.txt`; familia `Inter` aplicada en `app_theme.dart`.
- **Lucide** (`lucide_icons_flutter` 4.0.5): `house`, `music2`, `listMusic`,
  `search`, `settings`, `play`, `pause`, `skipBack`, `skipForward`, `repeat`,
  `repeat1`, `shuffle`, `plus`, `x`, `moreVertical`, `chevronLeft`,
  `chevronDown`, `pin`, `pinOff`, `history`, `refreshCw`, `folderOpen`,
  `check`, `headphones`.
