import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Lee ios/Runner/Info.plist como texto: los tests corren en la compu, no en
/// un iPhone, así que se verifica la configuración declarada.
String _infoPlist() => File('ios/Runner/Info.plist').readAsStringSync();

void main() {
  test('iOS declara el audio en segundo plano (la música sigue al salir de '
      'la app)', () {
    final plist = _infoPlist();
    final modos = RegExp(
      r'<key>UIBackgroundModes</key>\s*<array>(.*?)</array>',
      dotAll: true,
    ).firstMatch(plist);
    expect(modos, isNotNull, reason: 'falta UIBackgroundModes en Info.plist');
    expect(modos!.group(1), contains('<string>audio</string>'));
  });

  test('iOS explica para qué usa la cámara y la galería', () {
    final plist = _infoPlist();
    expect(plist, contains('<key>NSCameraUsageDescription</key>'));
    expect(plist, contains('<key>NSPhotoLibraryUsageDescription</key>'));
  });
}
