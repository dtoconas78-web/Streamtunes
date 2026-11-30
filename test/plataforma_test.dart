import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamtunes_demo/plataforma/plataforma.dart';
import 'package:streamtunes_demo/services/servicio_conectividad.dart';
import 'package:streamtunes_demo/viewmodels/configuracion_viewmodel.dart';
import 'package:streamtunes_demo/views/screens/comprar_entrada_screen.dart';
import 'package:streamtunes_demo/views/screens/configuracion_screen.dart';
import 'package:streamtunes_demo/views/screens/publicar_concierto_screen.dart';
import 'package:streamtunes_demo/views/widgets/banner_sin_conexion.dart';

import 'dobles_conectividad.dart';

/// Hace que defaultTargetPlatform devuelva [plataforma] durante la prueba y
/// la deja como estaba al terminar, aunque la prueba falle (es global).
void simularPlataforma(TargetPlatform plataforma) {
  debugDefaultTargetPlatformOverride = plataforma;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
}

/// Políticas de prueba: cada texto lo decide la prueba.
class PoliticasDePrueba extends Politicas {
  const PoliticasDePrueba();

  @override
  String get textoComisionFan => 'comisión de prueba (fan)';

  @override
  String get textoComisionArtista => 'comisión de prueba (artista)';

  @override
  String get avisoSinConexion => 'sin conexión de prueba';
}

void main() {
  group('Capacidades: valores por defecto', () {
    // En los tests main() no corre: ningún plugin se inicializa y todas las
    // capacidades quedan en false (las activa lib/inyeccion.dart).
    test('sin plugins inicializados, ninguna capacidad está activa', () {
      const c = Capacidades();
      expect(c.notificacionesDisponibles, isFalse);
      expect(c.notificacionesProgramadas, isFalse);
      expect(c.tareasSegundoPlano, isFalse);
      expect(c.camara, isFalse);
      expect(c.audioEnSegundoPlano, isFalse);
    });
  });

  group('Capacidades: reglas por plataforma', () {
    for (final p in [TargetPlatform.android, TargetPlatform.iOS]) {
      test('en ${p.name} hay cámara y audio en segundo plano', () {
        simularPlataforma(p);
        expect(Capacidades.plataformaConCamara, isTrue);
        expect(Capacidades.plataformaConAudioEnSegundoPlano, isTrue);
      });
    }

    for (final p in [
      TargetPlatform.windows,
      TargetPlatform.linux,
      TargetPlatform.macOS,
    ]) {
      test('en ${p.name} no hay cámara ni audio en segundo plano', () {
        simularPlataforma(p);
        expect(Capacidades.plataformaConCamara, isFalse);
        expect(Capacidades.plataformaConAudioEnSegundoPlano, isFalse);
      });
    }

    test('simularPlataforma deja todo como estaba', () {
      // Corre después de las anteriores: si alguna no hubiera restaurado la
      // plataforma, acá seguiría simulada.
      expect(debugDefaultTargetPlatformOverride, isNull);
    });
  });

  group('Politicas', () {
    test('los avisos no están vacíos', () {
      const p = Politicas();
      expect(p.avisoNotificacionesNoDisponibles, isNotEmpty);
      expect(p.avisoSinConexion, isNotEmpty);
    });
  });

  group('ConfiguracionViewModel', () {
    test('notificaciones parte en false y reproduccionAutomatica en true', () {
      final vm = ConfiguracionViewModel();
      expect(vm.notificaciones, isFalse);
      expect(vm.reproduccionAutomatica, isTrue);
    });

    test('cambiarReproduccionAutomatica(false) actualiza el getter y notifica una vez', () {
      final vm = ConfiguracionViewModel();
      var notificaciones = 0;
      vm.addListener(() => notificaciones++);
      vm.cambiarReproduccionAutomatica(false);
      expect(vm.reproduccionAutomatica, isFalse);
      expect(notificaciones, 1);
    });
  });

  testWidgets('sin notificaciones disponibles, el switch aparece apagado, '
      'deshabilitado y con el aviso', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ConfiguracionScreen()));
    await tester.pumpAndSettle();

    // La pantalla tiene tres switches; el de notificaciones es el del
    // título 'Notificaciones'.
    expect(find.byType(SwitchListTile), findsNWidgets(3));
    final tile = find.ancestor(
      of: find.text('Notificaciones'),
      matching: find.byType(SwitchListTile),
    );
    expect(tile, findsOneWidget);

    final tileWidget = tester.widget<SwitchListTile>(tile);
    expect(tileWidget.value, isFalse); // apagado
    expect(tileWidget.onChanged, isNull); // deshabilitado

    // El subtítulo muestra el aviso de políticas.
    expect(
      find.text(const Politicas().avisoNotificacionesNoDisponibles),
      findsOneWidget,
    );
  });

  group('las pantallas usan las políticas que reciben', () {
    testWidgets('banner sin conexión', (tester) async {
      final fuente = FuenteConectividadFalsa(estado: false);
      final servicio = ServicioConectividad(fuente: fuente);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BannerSinConexion(
              servicio: servicio,
              politicas: const PoliticasDePrueba(),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('sin conexión de prueba'), findsOneWidget);
      servicio.dispose();
      await fuente.cerrar();
    });

    testWidgets('publicar concierto', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: PublicarConciertoScreen(politicas: PoliticasDePrueba()),
        ),
      );
      expect(find.text('comisión de prueba (artista)'), findsOneWidget);
    });

    testWidgets('comprar entrada', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: ComprarEntradaScreen(politicas: PoliticasDePrueba()),
        ),
      );
      await tester.tap(find.byType(ListTile).first);
      await tester.pumpAndSettle();
      expect(find.text('comisión de prueba (fan)'), findsOneWidget);
    });
  });
}
