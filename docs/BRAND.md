# Recursos de marca de BLOOM

## 1. Logo original

- **Archivo original:** `BLOOM.png` en la raíz del repositorio.
- **Formato:** PNG 1080×1080, RGBA de 8 bits, marca **blanca** (`#FFFFFF`) con
  fondo transparente y bordes suavizados (letra "B" estilizada en cinta).
- **Integridad:** se conserva sin modificar en la raíz y se copia byte a byte
  (mismo SHA-256) en `assets/brand/bloom_logo_original.png` y
  `assets/brand/bloom_logo.png`.
- No se generó ni sustituyó por otro logo: los recursos de la app y los iconos
  de launcher se derivan exclusivamente de `BLOOM.png`.

Como la marca es blanca, se usa sobre superficies oscuras para garantizar
contraste:

- En Ajustes se muestra dentro de un contenedor negro `#111111` redondeado de
  52×52 con la marca en blanco.
- El icono de launcher legado tiene fondo `#111111` con la marca blanca.
- El icono adaptativo usa fondo `#111111` y primer plano blanco transparente.

## 2. Recursos generados

| Archivo | Dimensiones | Descripción |
|---|---|---|
| `assets/brand/bloom_logo_original.png` | 1080×1080 RGBA | Copia exacta de `BLOOM.png`. |
| `assets/brand/bloom_logo.png` | 1080×1080 RGBA | Copia de trabajo para la interfaz (marca blanca transparente). |
| `assets/brand/bloom_logo_icon.png` | 1024×1024 RGBA | Icono legado: fondo `#111111` + marca original al 56 %. |
| `assets/brand/bloom_logo_foreground.png` | 1024×1024 RGBA | Primer plano adaptativo: marca original blanca al 55 % sobre transparente. |
| `assets/images/cover_placeholder.png` | 600×600 RGBA | Sustitución neutral de portada: fondo `#F5F5F5` + marca original en `#D4D4D4`. |

Generación reproducible:

```bash
dart run tool/generate_brand_assets.dart   # PNG derivados desde el original
dart run flutter_launcher_icons            # mipmaps y adaptive icons Android
```

`flutter_launcher_icons` (configurado en `pubspec.yaml`) genera
`mipmap-*/launcher_icon.png`, `drawable-*/ic_launcher_foreground.png`,
`mipmap-anydpi-v26/launcher_icon.xml` y `values/colors.xml`
(`ic_launcher_background = #111111`). El manifiesto referencia
`@mipmap/launcher_icon`.

## 3. Tipografía

- **Inter** (variable) — `assets/fonts/Inter-Variable.ttf`, de Google Fonts
  (`ofl/inter/Inter[opsz,wght].ttf`).
- Licencia SIL Open Font License 1.1 en `assets/fonts/OFL.txt`.
- Declarada como familia `Inter` en `pubspec.yaml` y aplicada globalmente en
  `app_theme.dart`.

## 4. Iconografía

- **Lucide** mediante `lucide_icons_flutter` 4.0.5 (iconos regulares):
  Inicio `house`, Música `music2`, Playlists `listMusic`, Buscar `search`,
  Ajustes `settings`, reproductor `play`/`pause`/`skipBack`/`skipForward`/
  `repeat`/`repeat1`/`shuffle`, acciones `plus`, `x`, `moreVertical`,
  `chevronLeft`, `chevronDown`, `pin`/`pinOff`, `history`, `refreshCw`,
  `folderOpen`, `check`, `headphones`.

## 5. Organización

```
BLOOM.png                         Logo original (raíz, intacto)
assets/
  brand/
    bloom_logo_original.png       Copia exacta del original
    bloom_logo.png                Marca blanca transparente para la UI
    bloom_logo_icon.png           Icono legado (fondo negro)
    bloom_logo_foreground.png     Primer plano adaptativo
  fonts/
    Inter-Variable.ttf
    OFL.txt
  images/
    cover_placeholder.png
```

`pubspec.yaml` declara `assets/brand/`, `assets/images/` y la fuente `Inter`.
Los widgets nunca usan rutas arbitrarias: el logo se referencia con
`assets/brand/bloom_logo.png` y la sustitución de portada vive en el widget
compartido `Artwork`.
