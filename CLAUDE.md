# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

# StreamTunes

App Flutter (MVVM) de música para artistas independientes. Las capas, las
convenciones de código y la organización de los tests están en `README.md`;
no se repiten acá. Firebase: `docs/FIREBASE.md`. Publicación:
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

## Comandos

```sh
flutter pub get
flutter run                          # Android/iOS/web: con Firebase
flutter run -d linux                 # sin Firebase: modo demo (ver Arquitectura)

flutter test                                     # todos
flutter test test/entradas_viewmodel_test.dart   # un archivo
flutter test test/estados_carga_test.dart --plain-name "sin red"   # por nombre
flutter test integration_test -d <id>            # en emulador o teléfono

flutter build apk --release          # firma: docs/PUBLICACION.md
python3 tool/generar_iconos.py       # íconos desde el logo (Pillow)
python3 tool/generar_audios_demo.py  # audios de demo de assets/audio/

cd functions && npm install && npm test   # Cloud Functions (Node 22)
```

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

## Arquitectura: lo que cruza archivos

- **Dos modos según `firebaseInicializado`** (`services/firebase_inicial.dart`).
  Si Firebase arranca, los repositorios son `*Firestore` y el auth es real. Si
  no (tests, Linux/Windows, sin configurar), todo queda en memoria con la
  semilla de `data/services/datos_ejemplo.dart` y el auth es simulado. Los
  tests siempre corren en el segundo modo y nunca tocan Firebase.
- **`lib/inyeccion.dart` es el único lugar que elige implementaciones.** Son
  globales top-level, y por eso lazy: se crean en el primer acceso. El orden de
  los `inicializar*()` en `main()` importa. Por ejemplo, `capacidades` se
  evalúa después de inicializar notificaciones, workmanager, cámara y audio.
  En los tests `main()` no corre y todas las `Capacidades` quedan en `false`.
- **Los repositorios de Firestore no usan `cloud_firestore` directo.** Pasan
  por la abstracción `FuenteFirestore` (`data/fuente_firestore.dart`), y los
  tests la reemplazan por dobles (p. ej. `_FuenteControlada` en
  `test/estados_carga_test.dart`). Las escrituras que fallan se anuncian en
  `ErroresDeGuardado` y la vista las muestra con `AvisosDeGuardado`
  (`main.dart`).
- **Datos por usuario.** Playlists (SQLite), seguidos y "me gusta"
  (`SharedPreferencesAsync`), ciudad y foto de perfil se vinculan al usuario
  con sesión mediante `_vincularAlUsuario` en `inyeccion.dart`. Como invitado
  o sin sesión quedan vacíos y no se guarda nada. El id del invitado
  (`invitado_N`) es local: nunca es un uid de Firebase. Por eso
  `_uidSesionValida()`, que los repositorios reciben como `uidActual`,
  devuelve `null` para el invitado.
- **Reproducción.** `ControladorReproduccion`
  (`viewmodels/reproductor_viewmodel.dart`) es la fuente de verdad: cola,
  modos, posición y conteo de 30 s. `services/audio/sincronizador_audio.dart`
  hace que el motor (`just_audio` + `audio_service`) lo siga, y le devuelve las
  órdenes de la notificación y los auriculares. Sin audio (tests), la app
  funciona igual, sin sonido.
- **Métricas.** Una reproducción contada va a una cola SQLite local y
  `RegistroReproducciones` (`services/sincronizacion_metricas.dart`) la sube a
  `metricas/{cancionId}` con `FieldValue.increment`. Se sube al arrancar, al
  iniciar sesión, al ir a segundo plano y desde workmanager.
- **Segundo plano.** `callbackDispatcher`
  (`services/tareas_segundo_plano_workmanager.dart`) corre en otro isolate,
  incluso con la app cerrada. No puede usar nada de `inyeccion.dart`:
  inicializa ahí mismo Firebase, preferencias y notificaciones.
- **Push** (`services/push/`, `docs/PUSH.md`). Solo Android y con
  Firebase. `RegistroDispositivo` guarda el FID en `dispositivos/{fid}` según
  la sesión y la preferencia de notificaciones, y lo da de baja al cerrar
  sesión. Las reglas de esa colección están en `firestore.rules` (versionado,
  pero se publica a mano). El servidor es `functions/` (Cloud Functions en
  JavaScript): avisa las donaciones al artista. Se publica con
  `deploy --only functions`, nunca con un `deploy` sin `--only`.
- **Pantalla inicial por rol** (`MiApp` en `main.dart`): sin sesión,
  `LoginScreen`; invitado, `ExplorarScreen`; artista, `PerfilArtistaScreen`;
  oyente, `OyenteShell`.
- **Tema claro y oscuro** (`theme/`). `temaClaro` y `temaOscuro` salen de la
  misma receta. En las vistas, los colores que cambian con el tema se leen
  con `context.colores` (`ColoresApp`: `fondo`, `tarjeta`, `texto`,
  `textoSecundario`, `acentoTexto`, `sobreAcento`). `colorFondo`,
  `colorTarjeta` y `Colors.grey` están prohibidos en `lib/views/`, y un test
  de `test/tema_test.dart` lo verifica. El tema se elige en Configuración
  (Sistema, Claro u Oscuro) y se guarda por teléfono.
- **Sesión recordada** (`services/recordar_sesion.dart`). Firebase Auth ya
  guarda el usuario en el celular, pero no el rol, que se elige en cada
  login. `RecordarSesion` guarda uid y rol (`RepositorioSesion`, en
  `SharedPreferencesAsync`) y `inicializarSesion()` los restaura al arrancar,
  antes de lo que sigue a la sesión. El invitado no se recuerda. En el modo
  demo y en los tests la app abre siempre en el login.

## CI

`.github/workflows/ci.yml` corre la validación del paso 3 en cada PR a `main`
y en cada push a `main`, y en otro job los tests de `functions/` con Node
22. Flutter está fijado en 3.47.2. Si el equipo
actualiza Flutter, cambiá la versión ahí también.

`integration_test/` no corre en CI: necesita un dispositivo o emulador.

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
- Persistencia en tests: SQLite en memoria con `sqflite_common_ffi` e
  `InMemorySharedPreferencesAsync` (`test/dobles_persistencia.dart`).
- Si `flutter analyze` dice que no existe `package:integration_test`, el
  `pubspec.lock` quedó desincronizado al cambiar de rama. Se arregla con
  `git checkout -- pubspec.lock && flutter pub get`.
