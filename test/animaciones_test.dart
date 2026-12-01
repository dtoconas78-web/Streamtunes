import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamtunes_demo/views/screens/subir_musica_screen.dart';
import 'package:streamtunes_demo/views/widgets/animaciones.dart';

Widget _envolver(Widget hijo) => MaterialApp(
  home: Scaffold(body: Center(child: hijo)),
);

void main() {
  test('duración y curva dentro de lo recomendado (200-400 ms)', () {
    expect(duracionAnimacion.inMilliseconds, inInclusiveRange(200, 400));
    expect(curvaAnimacion, Curves.easeInOut);
  });

  testWidgets('NumeroAnimado: cada valor nuevo entra con transición', (
    tester,
  ) async {
    await tester.pumpWidget(
      _envolver(const NumeroAnimado(valor: 1000, texto: '1.000')),
    );
    await tester.pumpWidget(
      _envolver(const NumeroAnimado(valor: 1007, texto: '1.007')),
    );

    // A mitad de la transición se ven los dos: el viejo sale, el nuevo entra.
    await tester.pump(duracionAnimacion ~/ 2);
    expect(find.text('1.000'), findsOneWidget);
    expect(find.text('1.007'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('1.000'), findsNothing);
    expect(find.text('1.007'), findsOneWidget);
  });

  testWidgets('NumeroAnimado: la Key distinta es lo que dispara la animación', (
    tester,
  ) async {
    await tester.pumpWidget(
      _envolver(const NumeroAnimado(valor: 1, texto: 'uno')),
    );
    // Mismo valor (misma Key), otro texto: se reemplaza sin transición.
    await tester.pumpWidget(
      _envolver(const NumeroAnimado(valor: 1, texto: 'otro')),
    );
    await tester.pump(duracionAnimacion ~/ 2);
    expect(find.text('uno'), findsNothing);
    expect(find.text('otro'), findsOneWidget);
  });

  testWidgets('IconoAnimado: el corazón cambia con escala, no de golpe', (
    tester,
  ) async {
    await tester.pumpWidget(
      _envolver(const IconoAnimado(Icons.favorite_border)),
    );
    await tester.pumpWidget(_envolver(const IconoAnimado(Icons.favorite)));

    await tester.pump(duracionAnimacion ~/ 2);
    expect(find.byIcon(Icons.favorite_border), findsOneWidget);
    expect(find.byIcon(Icons.favorite), findsOneWidget);
    final escala = tester.widget<ScaleTransition>(
      find.ancestor(
        of: find.byIcon(Icons.favorite),
        matching: find.byType(ScaleTransition),
      ),
    );
    expect(escala.scale.value, inExclusiveRange(0, 1));

    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.favorite_border), findsNothing);
    expect(find.byIcon(Icons.favorite), findsOneWidget);
  });

  testWidgets('BarraProgresoAnimada: avanza suave hasta el valor nuevo', (
    tester,
  ) async {
    double valorBarra() => tester
        .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
        .value!;

    await tester.pumpWidget(_envolver(const BarraProgresoAnimada(valor: 0)));
    expect(valorBarra(), 0);

    await tester.pumpWidget(_envolver(const BarraProgresoAnimada(valor: 1)));
    await tester.pump(duracionAnimacion ~/ 2);
    expect(valorBarra(), inExclusiveRange(0, 1));

    await tester.pumpAndSettle();
    expect(valorBarra(), 1);
  });

  testWidgets('BarraProgresoAnimada: valores fuera de rango se recortan', (
    tester,
  ) async {
    await tester.pumpWidget(_envolver(const BarraProgresoAnimada(valor: 3)));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      1,
    );
  });

  testWidgets('Subir música: el botón y el progreso se cruzan con '
      'AnimatedCrossFade', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SubirMusicaScreen()));
    final cruce = tester.widget<AnimatedCrossFade>(
      find.byType(AnimatedCrossFade),
    );
    // Sin subida en curso se muestra el botón "Publicar".
    expect(cruce.crossFadeState, CrossFadeState.showFirst);
    expect(cruce.duration, duracionAnimacion);
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
  });
}
