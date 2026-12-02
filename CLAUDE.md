# StreamTunes: guía para Claude

App Flutter (MVVM) de música para artistas independientes. La arquitectura,
las convenciones de código y la organización de los tests están en
`README.md`; no se repiten acá. Firebase: `docs/FIREBASE.md`. Publicación:
`docs/PUBLICACION.md`.

## Reglas que no se rompen

- **Archivos protegidos.**
  - `lib/firebase_options.dart` está versionado pero bloqueado con
    `git update-index --skip-worktree`. No lo edites ni lo incluyas en un
    commit. Antes de pegar un contenido nuevo, bloquealo con ese comando. Para
    regenerarlo, seguí `docs/PUBLICACION.md`, sección 4.
  - `android/app/google-services.json` queda fuera de Git (está en
    `.gitignore`). Nunca `git add -f`.
- **Secretos.** Nunca commitear `android/key.properties`, `*.jks`,
  `google-services.json`, `docs/local/` ni ninguna `apiKey`.
- **Firestore del Compañero 2.** Las colecciones de playlists y de artistas
  seguidos son del Compañero 2 (rama `feat/firestore-usuario`). No crees ni
  modifiques repositorios de Firestore para esas colecciones, ni escribas en
  ellas.
- **Datos reales de Firebase.** No borres ni modifiques documentos sin que te
  lo pidan. Antes de borrar uno, revisá qué lo referencia (por ejemplo, una
  canción en `albumes.cancionIds` y en `metricas/{cancionId}`).

## Flujo de trabajo

1. Rama nueva desde `main` (`feat/`, `fix/`, `test/`, `chore/`). Nunca
   commitear en `main`.
2. Cada cambio con sus tests.
3. Validación antes del PR. Es la misma que corre el CI, y tiene que pasar
   entera:
   ```sh
   dart format --output=none --set-exit-if-changed .
   flutter analyze   # 0 issues, también infos
   flutter test
   ```
4. Commit con título breve en español, por ejemplo "iOS: la música sigue
   sonando en segundo plano".
5. Preguntar antes de hacer push y abrir el PR, y otra vez antes del merge.
   El merge se hace con `gh pr merge <N> --merge --delete-branch`.

## CI

`.github/workflows/ci.yml` corre la validación del paso 3 en cada PR a `main`
y en cada push a `main`. Flutter está fijado en 3.47.2. Si el equipo
actualiza Flutter, cambiá la versión ahí también.

`integration_test/` no corre en CI: necesita un dispositivo o emulador
(`flutter test integration_test -d <id>`).

## Tests: lo que no es obvio

- `test/flutter_test_config.dart` manda los `debugPrint` a `printOnFailure`.
  Los logs de errores simulados solo se ven si la prueba falla. Para
  verificar que algo se registró, capturá `debugPrint` dentro de un `test` y
  restauralo con `addTearDown` (ver `test/estados_carga_test.dart`). En un
  `testWidgets` no se puede: el binding verifica al final que `debugPrint` no
  haya cambiado.
- La pantalla de prueba por defecto es de 800x600. Si un `tap()` avisa
  "derived an Offset ... that would not hit test", el toque no llegó y el
  test no prueba lo que dice. Usá un tamaño de teléfono:
  ```dart
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  ```
- Los tests que arrancan `MiApp` usan los singletons de `lib/inyeccion.dart`.
  Limpiá el estado en `setUp` (por ejemplo, `authViewModel.logout()`) y
  llamá `reproductor.detener()` al final para no dejar timers pendientes.
- Si `flutter analyze` dice que no existe `package:integration_test`, el
  `pubspec.lock` quedó desincronizado al cambiar de rama. Se arregla con
  `git checkout -- pubspec.lock && flutter pub get`.
