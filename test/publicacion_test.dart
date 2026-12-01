import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Verifica la configuración de publicación que vive fuera de lib/
/// (manifest, Gradle, pubspec). Ver docs/PUBLICACION.md.
String _leer(String ruta) => File(ruta).readAsStringSync();

void main() {
  test('el nombre visible es StreamTunes en Android, iOS y web', () {
    expect(
      _leer('android/app/src/main/AndroidManifest.xml'),
      contains('android:label="StreamTunes"'),
    );
    expect(
      _leer('ios/Runner/Info.plist'),
      contains(
        '<key>CFBundleDisplayName</key>\n\t<string>StreamTunes</string>',
      ),
    );
    expect(_leer('web/manifest.json'), contains('"name": "StreamTunes"'));
  });

  test('ya no queda la descripción por defecto de Flutter', () {
    for (final ruta in [
      'pubspec.yaml',
      'web/manifest.json',
      'web/index.html',
    ]) {
      expect(
        _leer(ruta),
        isNot(contains('A new Flutter project.')),
        reason: ruta,
      );
    }
  });

  test('el release se firma con key.properties si existe', () {
    final gradle = _leer('android/app/build.gradle.kts');
    expect(gradle, contains('rootProject.file("key.properties")'));
    expect(gradle, contains('create("release")'));
    // La clave nunca va al repo.
    final ignorados = _leer('android/.gitignore');
    expect(ignorados, contains('key.properties'));
    expect(ignorados, contains('**/*.jks'));
  });

  test('Android tiene ícono adaptativo (Android 8+)', () {
    final xml = _leer(
      'android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml',
    );
    expect(xml, contains('<adaptive-icon'));
    expect(
      File(
        'android/app/src/main/res/drawable-xxxhdpi/ic_launcher_foreground.png',
      ).existsSync(),
      isTrue,
    );
  });
}
