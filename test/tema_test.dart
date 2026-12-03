import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamtunes_demo/data/repositorio_configuracion.dart';
import 'package:streamtunes_demo/inyeccion.dart';
import 'package:streamtunes_demo/main.dart';
import 'package:streamtunes_demo/models/usuario.dart';
import 'package:streamtunes_demo/plataforma/plataforma.dart';
import 'package:streamtunes_demo/theme/colores.dart';
import 'package:streamtunes_demo/theme/colores_app.dart';
import 'package:streamtunes_demo/theme/tema.dart';
import 'package:streamtunes_demo/viewmodels/configuracion_viewmodel.dart';
import 'package:streamtunes_demo/views/screens/configuracion_screen.dart';

import 'dobles_persistencia.dart';

/// Contraste WCAG entre dos colores (1 a 21).
double contraste(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  group('contraste (mínimo 4,5:1 para texto)', () {
    for (final (nombre, c) in [
      ('oscuro', ColoresApp.oscuro),
      ('claro', ColoresApp.claro),
    ]) {
      test(nombre, () {
        for (final (que, texto, fondo) in [
          ('texto sobre fondo', c.texto, c.fondo),
          ('texto sobre tarjeta', c.texto, c.tarjeta),
          ('secundario sobre fondo', c.textoSecundario, c.fondo),
          ('secundario sobre tarjeta', c.textoSecundario, c.tarjeta),
          ('acento (texto) sobre fondo', c.acentoTexto, c.fondo),
          ('acento (texto) sobre tarjeta', c.acentoTexto, c.tarjeta),
          ('sobre el acento', c.sobreAcento, colorAcento),
          ('insignia Agotado', c.sobreAcento, colorAgotado),
        ]) {
          expect(
            contraste(texto, fondo),
            greaterThanOrEqualTo(4.5),
            reason: '$nombre: $que',
          );
        }
      });
    }
  });

  test('cada tema lleva sus colores y su brillo', () {
    expect(temaOscuro.brightness, Brightness.dark);
    expect(temaClaro.brightness, Brightness.light);
    expect(temaOscuro.extension<ColoresApp>(), ColoresApp.oscuro);
    expect(temaClaro.extension<ColoresApp>(), ColoresApp.claro);
    expect(temaClaro.scaffoldBackgroundColor, ColoresApp.claro.fondo);
  });

  test('modoDeTema', () {
    expect(modoDeTema(PreferenciaTema.sistema), ThemeMode.system);
    expect(modoDeTema(PreferenciaTema.claro), ThemeMode.light);
    expect(modoDeTema(PreferenciaTema.oscuro), ThemeMode.dark);
  });

  group('preferencia guardada', () {
    test('por defecto, el del sistema', () async {
      final repo = RepositorioConfiguracionPreferencias(
        prefs: preferenciasEnMemoria(),
      );
      await repo.cargar();
      expect(repo.tema, PreferenciaTema.sistema);
    });

    test('se guarda y se vuelve a leer', () async {
      final prefs = preferenciasEnMemoria();
      await RepositorioConfiguracionPreferencias(prefs: prefs)
          .guardarTema(PreferenciaTema.claro);
      final otra = RepositorioConfiguracionPreferencias(prefs: prefs);
      await otra.cargar();
      expect(otra.tema, PreferenciaTema.claro);
    });

    test('un valor desconocido vuelve al del sistema', () async {
      final repo = RepositorioConfiguracionPreferencias(
        prefs: preferenciasEnMemoria({claveTema: 'violeta'}),
      );
      await repo.cargar();
      expect(repo.tema, PreferenciaTema.sistema);
    });

    test('el ViewModel arranca con lo guardado y guarda los cambios', () async {
      final repo = RepositorioConfiguracionMemoria(
        tema: PreferenciaTema.oscuro,
      );
      final vm = ConfiguracionViewModel(repositorio: repo);
      expect(vm.tema, PreferenciaTema.oscuro);
      var avisos = 0;
      vm.addListener(() => avisos++);
      await vm.cambiarTema(PreferenciaTema.claro);
      expect(vm.tema, PreferenciaTema.claro);
      expect(repo.tema, PreferenciaTema.claro);
      expect(avisos, 1);
      await vm.cambiarTema(PreferenciaTema.claro); // sin cambio, no avisa
      expect(avisos, 1);
    });
  });

  testWidgets('el selector de Configuración cambia el tema', (tester) async {
    final vm = ConfiguracionViewModel();
    await tester.pumpWidget(
      MaterialApp(
        theme: temaOscuro,
        home: ConfiguracionScreen(
          viewModel: vm,
          capacidades: const Capacidades(),
          politicas: const Politicas(),
        ),
      ),
    );
    expect(vm.tema, PreferenciaTema.sistema);
    await tester.scrollUntilVisible(find.text('Claro'), 100);
    await tester.tap(find.text('Claro'));
    await tester.pump();
    expect(vm.tema, PreferenciaTema.claro);
  });

  group('la app sigue el tema', () {
    setUp(() async {
      authViewModel.logout();
      await configuracionViewModel.cambiarTema(PreferenciaTema.sistema);
    });
    tearDown(() async {
      await configuracionViewModel.cambiarTema(PreferenciaTema.sistema);
      reproductor.detener();
    });

    Future<Brightness> brilloDeLaApp(WidgetTester tester) async {
      await tester.pump();
      return Theme.of(tester.element(find.text('StreamTunes'))).brightness;
    }

    testWidgets('con "Sistema", el modo del teléfono', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await tester.pumpWidget(const MiApp());
      expect(await brilloDeLaApp(tester), Brightness.light);

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(await brilloDeLaApp(tester), Brightness.dark);
    });

    testWidgets('un tema fijo le gana al del teléfono', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await tester.pumpWidget(const MiApp());
      await configuracionViewModel.cambiarTema(PreferenciaTema.claro);
      await tester.pumpAndSettle();
      expect(await brilloDeLaApp(tester), Brightness.light);
    });

    testWidgets('las pantallas principales se dibujan en el tema claro', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await configuracionViewModel.cambiarTema(PreferenciaTema.claro);
      await tester.pumpWidget(const MiApp());
      await tester.pump();
      for (final rol in RolUsuario.values) {
        authViewModel.login(
          Usuario(id: 'u-${rol.name}', nombre: 'Ana', email: '', rol: rol),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull, reason: rol.name);
        expect(
          Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
          Brightness.light,
        );
      }
      authViewModel.logout();
      await tester.pump();
    });
  });

  test('las vistas no usan colores fijos que no cambian con el tema', () {
    final prohibidos = RegExp(
      r'\bcolorFondo\b|\bcolorTarjeta\b|Colors\.grey\b',
    );
    final usos = [
      for (final f in Directory('lib/views').listSync(recursive: true))
        if (f is File && f.path.endsWith('.dart'))
          for (final (i, linea) in f.readAsLinesSync().indexed)
            if (prohibidos.hasMatch(linea)) '${f.path}:${i + 1}: $linea',
    ];
    expect(
      usos,
      isEmpty,
      reason:
          'Usá context.colores (theme/colores_app.dart): fondo, tarjeta, '
          'textoSecundario...',
    );
  });
}
