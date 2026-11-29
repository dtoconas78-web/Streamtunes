import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamtunes_demo/inyeccion.dart';
import 'package:streamtunes_demo/models/cancion.dart';
import 'package:streamtunes_demo/views/screens/perfil_artista_screen.dart';

void main() {
  testWidgets('la lista de canciones se actualiza al publicar una nueva', (
    tester,
  ) async {
    // Pantalla alta para que la lista no quede fuera de la vista.
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: PerfilArtistaScreen()));
    await tester.pump();
    expect(find.text('Canción recién publicada'), findsNothing);

    catalogo.publicar(
      nuevas: const [
        Cancion(
          id: 'recien-publicada',
          titulo: 'Canción recién publicada',
          duracionSegundos: 180,
          reproducciones: 0,
          tendencia: 'Recién publicada',
          lugar: 'Sin datos todavía',
          horarioPico: 'Sin datos todavía',
          colorPortada: 0xFFFF5500,
        ),
      ],
      colorPortada: 0xFFFF5500,
    );
    await tester.pump();

    expect(find.text('Canción recién publicada'), findsOneWidget);
  });
}
