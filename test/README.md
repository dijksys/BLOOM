# Pruebas de BLOOM

```bash
flutter test --coverage
```

- `test/unit/`: reglas de dominio puras (popularidad, umbral de reproducción,
  formatos técnicos, orden de cola, playlists y formateo).
- `test/database/`: repositorios Drift contra SQLite real (en memoria y archivo),
  escaneo incremental, estadísticas, búsqueda, historial, preferencias y
  persistencia tras cerrar la conexión.
- `test/widget/`: interfaz completa con base de datos real y reproductor
  simulado (`FakePlaybackController`) a 360×800 lógicos (Moto G34).

Las pruebas físicas de audio y segundo plano se ejecutan en el dispositivo
Android; ver `docs/TESTING.md`.
