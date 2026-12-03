import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Verifica que el CI (.github/workflows/ci.yml) siga corriendo la
/// validación que pide el equipo antes de cada PR a main. Ver CLAUDE.md.
void main() {
  final ci = File('.github/workflows/ci.yml').readAsStringSync();

  test('corre en cada PR a main y en cada push a main', () {
    expect(ci, contains('pull_request:\n    branches: [main]'));
    expect(ci, contains('push:\n    branches: [main]'));
  });

  test('corre formato, análisis y tests', () {
    expect(
      ci,
      contains('run: dart format --output=none --set-exit-if-changed .'),
    );
    expect(ci, contains('run: flutter analyze'));
    expect(ci, contains('run: flutter test'));
  });

  test('usa una versión fija de Flutter', () {
    expect(
      RegExp(r'flutter-version: \d+\.\d+\.\d+').hasMatch(ci),
      isTrue,
      reason:
          'sin versión fija, una versión nueva de Flutter puede romper '
          'el CI sin que cambie el código',
    );
  });

  test('corre los tests de las Cloud Functions con Node 22', () {
    expect(ci, contains('working-directory: functions'));
    expect(ci, contains('node-version: 22'));
    expect(ci, contains('run: npm ci'));
    expect(ci, contains('run: npm test'));
  });
}
