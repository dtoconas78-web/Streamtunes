import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamtunes_demo/data/carga_remota.dart';
import 'package:streamtunes_demo/data/errores_datos.dart';
import 'package:streamtunes_demo/data/repositorio_entradas.dart';
import 'package:streamtunes_demo/data/repositorio_movimientos.dart';
import 'package:streamtunes_demo/models/cancion.dart';
import 'package:streamtunes_demo/models/entrada.dart';
import 'package:streamtunes_demo/plataforma/plataforma.dart';
import 'package:streamtunes_demo/services/fuente_conectividad.dart';
import 'package:streamtunes_demo/services/observador_memoria.dart';
import 'package:streamtunes_demo/services/toques_notificaciones.dart';
import 'package:streamtunes_demo/viewmodels/entradas_viewmodel.dart';
import 'package:streamtunes_demo/viewmodels/subir_musica_viewmodel.dart';
import 'package:streamtunes_demo/views/widgets/contenido_con_carga.dart';

/// Toques falsos: la prueba "toca" notificaciones y elige con cuál se abrió
/// la app.
class _ToquesFalsos implements FuenteToques {
  _ToquesFalsos({this.inicial});

  final String? inicial;
  final _toques = StreamController<String>.broadcast();

  bool get tieneOyentes => _toques.hasListener;

  void tocar(String payload) => _toques.add(payload);

  @override
  Stream<String> get toques => _toques.stream;

  @override
  Future<String?> payloadInicial() async => inicial;
}

/// Sesión falsa: el rol que la prueba elige.
class _Sesion extends ChangeNotifier {
  bool oyente = false;

  void loguearOyente() {
    oyente = true;
    notifyListeners();
  }
}

void main() {
  group('Notificaciones: responder al toque', () {
    late _Sesion sesion;
    late List<DestinoAviso> abiertos;

    AtencionToques crear(FuenteToques fuente) => AtencionToques(
      fuente: fuente,
      sesion: sesion,
      // "Mis entradas" es del oyente; el resto, en esta prueba, siempre.
      puedeAbrir: (d) => d != DestinoAviso.entradas || sesion.oyente,
      abrir: abiertos.add,
    );

    setUp(() {
      sesion = _Sesion();
      abiertos = [];
    });

    test('cada destino viaja como payload y vuelve igual', () {
      for (final d in DestinoAviso.values) {
        expect(DestinoAviso.dePayload(d.payload), d);
      }
      expect(DestinoAviso.dePayload('cualquier-cosa'), isNull);
      expect(DestinoAviso.dePayload(null), isNull);
    });

    test('con la app abierta, el toque lleva a su pantalla', () async {
      final fuente = _ToquesFalsos();
      final atencion = crear(fuente);
      await atencion.iniciar();

      fuente.tocar(DestinoAviso.ventas.payload);
      await pumpEventQueue();
      expect(abiertos, [DestinoAviso.ventas]);

      fuente.tocar('desconocido'); // se ignora
      await pumpEventQueue();
      expect(abiertos, [DestinoAviso.ventas]);
      await atencion.dispose();
    });

    test(
      'si la notificación abrió la app sin sesión, espera al login',
      () async {
        final atencion = crear(
          _ToquesFalsos(inicial: DestinoAviso.entradas.payload),
        );
        await atencion.iniciar();
        expect(abiertos, isEmpty); // todavía en el login
        expect(atencion.pendiente, DestinoAviso.entradas);

        sesion.loguearOyente();
        expect(abiertos, [DestinoAviso.entradas]);
        expect(atencion.pendiente, isNull);

        // No se vuelve a abrir en cada cambio de sesión.
        sesion.loguearOyente();
        expect(abiertos, [DestinoAviso.entradas]);
        await atencion.dispose();
      },
    );

    test('dispose cancela la suscripción a los toques', () async {
      final fuente = _ToquesFalsos();
      final atencion = crear(fuente);
      await atencion.iniciar();
      expect(fuente.tieneOyentes, isTrue);

      await atencion.dispose();
      expect(fuente.tieneOyentes, isFalse);
    });
  });

  group('Firestore: el repositorio traduce los errores', () {
    test('los códigos conocidos tienen un mensaje para el usuario', () {
      expect(
        mensajeParaError(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'permission-denied',
          ),
        ),
        contains('permiso'),
      );
      expect(mensajeParaCodigo('unavailable'), contains('conexión'));
      // Desconocido o que no es de Firebase: la vista usa su texto genérico.
      expect(mensajeParaCodigo('algo-raro'), isNull);
      expect(mensajeParaError(StateError('x')), isNull);
    });

    testWidgets('la pantalla muestra el mensaje traducido', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ContenidoConCarga(
              estado: EstadoCarga.error,
              hayDatos: false,
              onReintentar: () {},
              politicas: const Politicas(),
              mensajeError: mensajeParaCodigo('permission-denied'),
              child: const SizedBox(),
            ),
          ),
        ),
      );
      expect(find.textContaining('No tenés permiso'), findsOneWidget);
    });
  });

  group('Eventos del sistema', () {
    test('conectividad: hay red si alguna conexión no es "none"', () {
      expect(hayAlgunaRed([ConnectivityResult.none]), isFalse);
      expect(
        hayAlgunaRed([ConnectivityResult.wifi, ConnectivityResult.vpn]),
        isTrue,
      );
      expect(hayAlgunaRed([]), isFalse);
    });

    testWidgets('con poca memoria se libera la caché, y la baja se respeta', (
      tester,
    ) async {
      var liberadas = 0;
      final observador = ObservadorMemoria(liberar: () => liberadas++)
        ..iniciar();

      tester.binding.handleMemoryPressure();
      expect(liberadas, 1);

      observador.dispose();
      tester.binding.handleMemoryPressure();
      expect(liberadas, 1); // ya no escucha
    });
  });

  group('Arquitectura: la lógica vive en el ViewModel', () {
    test('"Mis entradas" llegan ordenadas por fecha desde el ViewModel', () {
      Entrada entrada(String nombre, int dia) => Entrada(
        concierto: nombre,
        lugar: 'Teatro',
        fecha: DateTime(2026, 12, dia),
        precio: 1000,
        cantidad: 1,
      );
      final vm = EntradasViewModel(
        repositorioEntradas: RepositorioEntradasMemoria(
          entradas: [entrada('B', 20), entrada('A', 5), entrada('C', 30)],
          conciertos: [],
        ),
        repositorioMovimientos: RepositorioMovimientosMemoria(movimientos: []),
      );
      expect(vm.entradasPorFecha.map((e) => e.concierto), ['A', 'B', 'C']);
      expect(() => vm.entradasPorFecha.add(entrada('D', 1)), throwsA(anything));
    });

    group('SubirMusicaViewModel', () {
      late List<List<Cancion>> publicadas;
      late List<String?> titulosAlbum;
      late Map<String, List<String>> portadas;

      SubirMusicaViewModel crear() => SubirMusicaViewModel(
        publicar:
            ({
              required List<Cancion> nuevas,
              String? tituloAlbum,
              String? anioAlbum,
              required int colorPortada,
            }) {
              publicadas.add(nuevas);
              titulosAlbum.add(tituloAlbum);
              return tituloAlbum == null ? null : 'album-1';
            },
        asignarPortada: (ids, ruta) async => portadas[ruta] = ids,
        intervalo: const Duration(milliseconds: 10),
        ahora: () => DateTime(2026, 12, 1),
      );

      setUp(() {
        publicadas = [];
        titulosAlbum = [];
        portadas = {};
      });

      DatosPublicacion album(SubirMusicaViewModel vm, int pistas) =>
          DatosPublicacion(
            esAlbum: true,
            titulo: 'Mi disco',
            pistas: [
              for (var i = 0; i < pistas; i++)
                (audio: vm.nuevoAudio(), titulo: 'Tema $i'),
            ],
            colorPortada: 0xFF000000,
            genero: 'Rock',
            publica: true,
            rutaPortada: '/fotos/portada.jpg',
          );

      test('un álbum necesita al menos dos audios; una canción, uno', () {
        expect(
          SubirMusicaViewModel.audiosValidos(esAlbum: true, cantidad: 1),
          isFalse,
        );
        expect(
          SubirMusicaViewModel.audiosValidos(esAlbum: false, cantidad: 1),
          isTrue,
        );
        final vm = crear();
        expect(vm.publicar(album(vm, 1)), isFalse);
        expect(vm.subiendo, isFalse);
        vm.dispose();
      });

      test('los audios simulados respetan los rangos', () {
        final vm = crear();
        for (var i = 0; i < 50; i++) {
          final a = vm.nuevoAudio();
          expect(a.segundos, inInclusiveRange(120, 300));
          expect(a.mb, inInclusiveRange(3, 9));
        }
        vm.dispose();
      });

      testWidgets('sube, se frena en pausa y al terminar publica con la '
          'portada', (tester) async {
        final vm = crear();
        expect(vm.publicar(album(vm, 2)), isTrue);
        expect(vm.subiendo, isTrue);

        await tester.pump(const Duration(milliseconds: 50));
        final antes = vm.progreso;
        expect(antes, greaterThan(0));

        // En segundo plano no avanza.
        vm.pausar();
        await tester.pump(const Duration(milliseconds: 100));
        expect(vm.progreso, antes);

        vm.reanudar();
        await tester.pump(const Duration(milliseconds: 300));
        expect(vm.subiendo, isFalse);
        expect(vm.publicado, 'Álbum "Mi disco" publicado');
        expect(vm.portadaPublicada, isTrue);
        expect(publicadas.single.map((c) => c.titulo), ['Tema 0', 'Tema 1']);
        expect(titulosAlbum.single, 'Mi disco');
        // La portada queda para el álbum y sus canciones.
        expect(portadas['/fotos/portada.jpg'], [
          'album-1',
          ...publicadas.single.map((c) => c.id),
        ]);
        vm.dispose();
      });

      testWidgets('si se cierra la pantalla durante la subida, no publica', (
        tester,
      ) async {
        final vm = crear();
        vm.publicar(album(vm, 2));
        vm.dispose();
        await tester.pump(const Duration(seconds: 1));
        expect(publicadas, isEmpty);
      });
    });
  });
}
