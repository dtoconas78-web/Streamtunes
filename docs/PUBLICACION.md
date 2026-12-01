# Publicación

Pasos para generar la versión que se sube a Play Store y App Store, y para
probarla en un teléfono. Lo que ya está hecho en el código:

- Nombre visible "StreamTunes" (Android, iOS y web) y descripción en
  `pubspec.yaml`.
- Íconos desde el logo, en `tool/generar_iconos.py`. Incluyen el ícono
  adaptativo de Android 8+.
- Firma de release en `android/app/build.gradle.kts`: usa
  `android/key.properties` si existe y, si no, la clave de debug.
- Prueba de integración en `integration_test/app_test.dart`.

Falta que lo hagan ustedes: **crear la clave** y **cambiar el identificador**
`com.example`. Las tiendas no aceptan apps con ese prefijo.

## 1. Clave de publicación (Android)

Se crea **una sola vez** y se guarda para siempre. Si se pierde, no se puede
publicar ninguna actualización de la app.

```sh
keytool -genkeypair -v -keystore android/streamtunes-release.jks \
  -storetype JKS -keyalg RSA -keysize 2048 -validity 10000 \
  -alias streamtunes
```

Después, crear `android/key.properties`:

```properties
storePassword=<la contraseña del keystore>
keyPassword=<la contraseña de la clave>
keyAlias=streamtunes
storeFile=streamtunes-release.jks
```

`storeFile` es relativo a `android/`. Git ignora los dos archivos
(`android/.gitignore`: `key.properties` y `**/*.jks`). Compártanlos por un
canal privado, nunca en el repo.

### Huella SHA-1 en Firebase

Google Sign-In solo funciona con las huellas registradas. Copien el SHA-1:

```sh
keytool -list -v -keystore android/streamtunes-release.jks -alias streamtunes
```

Agréguenlo en la consola de Firebase: Configuración del proyecto → app
Android → "Agregar huella digital".

## 2. Compilar

```sh
flutter build appbundle --release   # para Play Store (.aab)
flutter build apk --release         # para instalar a mano (.apk)
```

Para revisar con qué clave quedó firmado:

```sh
$ANDROID_HOME/build-tools/<versión>/apksigner verify --print-certs \
  build/app/outputs/flutter-apk/app-release.apk
```

Antes de cada publicación, suban la versión en `pubspec.yaml`
(`version: 1.0.1+2`). El número después del `+` tiene que crecer siempre.

## 3. Probar en un teléfono

1. Activar las opciones de desarrollador y la depuración USB en el teléfono, y
   conectarlo.
2. `flutter devices` muestra su id.
3. Prueba automática (arranca la app real, entra como invitado y reproduce
   una canción):

   ```sh
   flutter test integration_test -d <id>
   ```

4. Prueba manual, con `flutter run --release -d <id>`. Revisar lo que el
   emulador no prueba bien:
   - Sacar una foto con la cámara (perfil y portada).
   - Que la música siga con la pantalla apagada y se controle desde la
     notificación.
   - Que llegue el recordatorio de un concierto con el ahorro de batería
     activado.
   - Login con Google con la versión firmada (necesita el SHA-1 del paso 1).

## 4. Cambiar el identificador `com.example`

El identificador está atado a Firebase. Cambiarlo sin estos pasos rompe
Firebase y el login con Google en Android.

1. Elegir el id definitivo (por ejemplo `ar.edu.itu.streamtunes`). No se
   puede cambiar después de publicar.
2. En la consola de Firebase, agregar una app Android con ese id y el SHA-1
   del paso 1, y una app iOS con el mismo id como bundle id.
3. Reemplazar `android/app/google-services.json` por el nuevo. Está fuera de
   Git.
4. Regenerar `lib/firebase_options.dart`. Es un archivo protegido:
   ```sh
   git update-index --no-skip-worktree lib/firebase_options.dart
   flutterfire configure
   git update-index --skip-worktree lib/firebase_options.dart
   ```
5. Cambiar el id en el código:
   - `android/app/build.gradle.kts`: `applicationId` y `namespace`.
   - Mover `MainActivity.kt` a la carpeta del paquete nuevo y cambiar su
     `package`.
   - `lib/services/audio/motor_audio_service.dart`:
     `androidNotificationChannelId`.
   - iOS: `PRODUCT_BUNDLE_IDENTIFIER` en Xcode (Runner → Signing &
     Capabilities).
6. Probar el login con Google y una compra en el teléfono antes de publicar.

## Íconos

Si cambia el logo (`assets/images/streamtunes_logo.jpg`):

```sh
python3 tool/generar_iconos.py   # necesita Pillow
```
