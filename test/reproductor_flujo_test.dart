import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamtunes_demo/inyeccion.dart';
import 'package:streamtunes_demo/main.dart';
import 'package:streamtunes_demo/views/screens/reproductor_screen.dart';
import 'package:streamtunes_demo/views/widgets/mini_reproductor.dart';

void main() {
  setUp(() {
    authViewModel.logout();
    reproductor.marcarPantallaCompleta(false);
  });

  testWidgets('reproducir una canción y abrir el reproductor grande no falla', (
    tester,
  ) async {
    // Tamaño de teléfono: en la pantalla de prueba por defecto (800x600) los
    // controles del reproductor grande quedan fuera y los tap no tocan nada.
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const MiApp());
    await tester.pump();

    // Entrar como invitado y escuchar.
    await tester.tap(find.text('Entrar como invitado'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    // Tocar la primera canción de Explorar.
    await tester.tap(find.byIcon(Icons.play_circle).first);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(reproductor.hayCancion, isTrue);

    // Abrir el reproductor grande tocando el mini-player.
    await tester.tap(
      find
          .descendant(
            of: find.byType(MiniReproductor),
            matching: find.byType(InkWell),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.byType(ReproductorScreen), findsOneWidget);
    expect(find.text('Reproduciendo'), findsOneWidget);

    // Controles dentro del reproductor grande: siguiente y anterior cambian
    // la canción (al principio, "anterior" vuelve a la de antes y no al
    // inicio de la misma).
    final primera = reproductor.indiceActual;
    await tester.tap(find.byIcon(Icons.skip_next));
    await tester.pump();
    expect(reproductor.indiceActual, isNot(primera));
    await tester.tap(find.byIcon(Icons.skip_previous));
    await tester.pump();
    expect(reproductor.indiceActual, primera);

    // Cerrar el reproductor grande: vuelve el mini-player.
    await tester.tap(find.byIcon(Icons.keyboard_arrow_down));
    await tester.pumpAndSettle();
    expect(find.byType(ReproductorScreen), findsNothing);
    expect(reproductor.pantallaCompletaAbierta, isFalse);

    // Frenar el reloj global para no terminar el test con timers pendientes.
    reproductor.detener();
  });
}
