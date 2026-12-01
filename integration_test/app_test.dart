// Prueba de integración: corre la app real (main()) en un dispositivo o
// emulador, con sus plugins de verdad (Firebase, notificaciones, workmanager,
// audio, SQLite). Los tests de test/ no pueden: corren en la compu, sin
// plugins.
//
// Correr con el teléfono conectado (ver docs/PUBLICACION.md):
//   flutter test integration_test -d <id del dispositivo>

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:streamtunes_demo/main.dart' as app;
import 'package:streamtunes_demo/views/widgets/mini_reproductor.dart';

/// Avanza frames hasta que aparezca [buscado] o se cumpla [limite].
///
/// No usa pumpAndSettle: con streams de Firestore y animaciones en curso la
/// app puede no quedar nunca "quieta".
Future<void> esperarA(
  WidgetTester tester,
  Finder buscado, {
  Duration limite = const Duration(seconds: 30),
}) async {
  final fin = DateTime.now().add(limite);
  while (DateTime.now().isBefore(fin)) {
    await tester.pump(const Duration(milliseconds: 200));
    if (buscado.evaluate().isNotEmpty) return;
  }
  fail('No apareció $buscado en ${limite.inSeconds} s');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('la app arranca en el dispositivo y el invitado escucha '
      'una canción', (tester) async {
    await app.main();

    // Arranque completo: Firebase, SQLite, notificaciones, workmanager y
    // audio se inicializaron sin romper, y se ve el login.
    await esperarA(tester, find.text('Entrar como invitado'));
    expect(find.text('Continuar con Google'), findsOneWidget);

    // El invitado es una cuenta local: no escribe nada en Firebase.
    await tester.tap(find.text('Entrar como invitado'));
    await esperarA(tester, find.text('Explorar'));
    expect(find.text('Crear cuenta gratis'), findsOneWidget);

    // El catálogo llega (de Firestore) y una canción se puede reproducir:
    // aparece el mini reproductor con el botón de pausa.
    final cancion = find.byIcon(Icons.play_circle);
    await esperarA(tester, cancion);
    await tester.tap(cancion.first);
    await esperarA(tester, find.byType(MiniReproductor));
    await esperarA(tester, find.byIcon(Icons.pause));
    expect(tester.takeException(), isNull);

    // Se pausa desde el mini reproductor.
    await tester.tap(
      find.descendant(
        of: find.byType(MiniReproductor),
        matching: find.byIcon(Icons.pause),
      ),
    );
    await esperarA(tester, find.byIcon(Icons.play_arrow));
  });
}
