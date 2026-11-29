import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamtunes_demo/inyeccion.dart';
import 'package:streamtunes_demo/views/screens/album_screen.dart';

void main() {
  testWidgets('el álbum muestra el nombre actual del artista, no uno fijo', (
    tester,
  ) async {
    final original = perfil.nombre;
    addTearDown(
      () =>
          perfil.guardar(nombre: original, pais: perfil.pais, bio: perfil.bio),
    );
    perfil.guardar(
      nombre: 'Nombre Editado',
      pais: perfil.pais,
      bio: perfil.bio,
    );

    await tester.pumpWidget(
      MaterialApp(home: AlbumScreen(album: catalogo.albumes.first)),
    );

    expect(find.text('Nombre Editado'), findsOneWidget);
    expect(find.text(original), findsNothing);
  });
}
