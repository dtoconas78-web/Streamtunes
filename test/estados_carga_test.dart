import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamtunes_demo/data/carga_remota.dart';
import 'package:streamtunes_demo/data/fuente_firestore.dart';
import 'package:streamtunes_demo/data/repositorio_catalogo.dart';
import 'package:streamtunes_demo/data/repositorio_catalogo_firestore.dart';
import 'package:streamtunes_demo/data/repositorio_entradas.dart';
import 'package:streamtunes_demo/data/repositorio_entradas_firestore.dart';
import 'package:streamtunes_demo/data/repositorio_movimientos.dart';
import 'package:streamtunes_demo/data/repositorio_movimientos_firestore.dart';
import 'package:streamtunes_demo/models/cancion.dart';
import 'package:streamtunes_demo/models/concierto.dart';
import 'package:streamtunes_demo/models/movimiento.dart';
import 'package:streamtunes_demo/plataforma/plataforma.dart';
import 'package:streamtunes_demo/services/errores_guardado.dart';
import 'package:streamtunes_demo/viewmodels/catalogo_viewmodel.dart';
import 'package:streamtunes_demo/viewmodels/entradas_viewmodel.dart';
import 'package:streamtunes_demo/views/widgets/avisos_de_guardado.dart';
import 'package:streamtunes_demo/views/widgets/contenido_con_carga.dart';

/// Fuente de Firestore controlada por la prueba: cada colección es un
/// stream que la prueba alimenta o hace fallar; las escrituras pueden
/// fallar y las transacciones pueden no terminar nunca.
class _FuenteControlada implements FuenteFirestore {
  final Map<String, StreamController<List<DocumentoFirestore>>> _ctrls = {};

  /// Cuántas veces se pidió cada colección (para ver los reintentos).
  final Map<String, int> pedidos = {};

  Object? errorAlEscribir;

  StreamController<List<DocumentoFirestore>> ctrl(String coleccion) =>
      _ctrls.putIfAbsent(coleccion, StreamController.broadcast);

  void emitir(String coleccion, [List<DocumentoFirestore> docs = const []]) =>
      ctrl(coleccion).add(docs);

  void fallar(String coleccion) =>
      ctrl(coleccion).addError(StateError('permiso denegado'));

  @override
  Stream<List<DocumentoFirestore>> snapshotsColeccion(String coleccion) {
    pedidos.update(coleccion, (n) => n + 1, ifAbsent: () => 1);
    return ctrl(coleccion).stream;
  }

  @override
  Future<void> setDocumento(
    String coleccion,
    String id,
    Map<String, dynamic> datos,
  ) async {
    if (errorAlEscribir != null) throw errorAlEscribir!;
  }

  @override
  Future<String> agregarDocumento(
    String coleccion,
    Map<String, dynamic> datos,
  ) async {
    if (errorAlEscribir != null) throw errorAlEscribir!;
    return 'nuevo';
  }

  /// Si está, la transacción falla enseguida con este error (sin red).
  Object? errorEnTransaccion;

  // Si no, el servidor no contesta: la transacción no termina nunca.
  @override
  Future<T> runTransaction<T>(
    Future<T> Function(TransaccionFirestore txn) actualizar,
  ) async {
    if (errorEnTransaccion != null) throw errorEnTransaccion!;
    return Completer<T>().future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Cancion _cancion(String id) => Cancion(
  id: id,
  titulo: 'Tema $id',
  duracionSegundos: 180,
  reproducciones: 0,
  tendencia: '+0%',
  lugar: 'Mendoza, AR',
  horarioPico: '20hs',
  colorPortada: 0xFF000000,
);

Concierto _concierto({int disponibles = 10}) => Concierto(
  id: 'k1',
  nombre: 'Show',
  lugar: 'Teatro',
  fecha: DateTime(2027),
  precio: 1000,
  disponibles: disponibles,
);

void main() {
  group('combinarEstados', () {
    test('con que uno falle hay error; si no, con que uno cargue, carga', () {
      const c = EstadoCarga.cargando;
      const l = EstadoCarga.listo;
      const e = EstadoCarga.error;
      expect(combinarEstados([l, c, e]), e);
      expect(combinarEstados([l, c]), c);
      expect(combinarEstados([l, l]), l);
    });
  });

  group('CargaRemota (catálogo en Firestore)', () {
    late _FuenteControlada fuente;
    late RepositorioCatalogoFirestore repo;

    setUp(() {
      fuente = _FuenteControlada();
      repo = RepositorioCatalogoFirestore(fuente: fuente);
    });

    tearDown(() => repo.cerrar());

    test('cargando hasta que responden TODAS las colecciones', () async {
      expect(repo.estadoCarga, EstadoCarga.cargando);
      fuente.emitir('canciones');
      await pumpEventQueue();
      expect(repo.estadoCarga, EstadoCarga.cargando); // falta albumes
      fuente.emitir('albumes');
      await pumpEventQueue();
      expect(repo.estadoCarga, EstadoCarga.listo);
    });

    test('un error deja el estado en error y conserva los datos', () async {
      fuente
        ..emitir('canciones', [
          DocumentoFirestore(id: 'c1', datos: _cancion('c1').toMap()),
        ])
        ..emitir('albumes');
      await pumpEventQueue();

      fuente.fallar('canciones');
      await pumpEventQueue();

      expect(repo.estadoCarga, EstadoCarga.error);
      expect(repo.ultimoError, isA<StateError>());
      expect(repo.canciones.map((c) => c.id), ['c1']);
    });

    test('reintentar vuelve a pedir los datos y sale del error', () async {
      fuente.fallar('canciones');
      await pumpEventQueue();
      expect(repo.estadoCarga, EstadoCarga.error);

      final reintento = repo.reintentar();
      await reintento;
      expect(repo.estadoCarga, EstadoCarga.cargando);
      expect(fuente.pedidos['canciones'], 2);
      expect(fuente.pedidos['albumes'], 2);

      fuente
        ..emitir('canciones')
        ..emitir('albumes');
      await pumpEventQueue();
      expect(repo.estadoCarga, EstadoCarga.listo);
    });

    test('el ViewModel expone el estado y reintenta', () async {
      final vm = CatalogoViewModel(repositorio: repo);
      fuente.fallar('albumes');
      await pumpEventQueue();
      expect(vm.estadoCarga, EstadoCarga.error);

      await vm.reintentar();
      expect(vm.estadoCarga, EstadoCarga.cargando);
    });

    test('en memoria los datos están siempre listos', () {
      expect(RepositorioCatalogoMemoria().estadoCarga, EstadoCarga.listo);
    });
  });

  group('errores al guardar', () {
    test('si falla publicar la canción, se avisa qué falló', () async {
      final fuente = _FuenteControlada()..errorAlEscribir = StateError('no');
      final avisos = <String>[];
      final repo = RepositorioCatalogoFirestore(
        fuente: fuente,
        alFallarEscritura: avisos.add,
      );
      repo.agregarCanciones([_cancion('c1')]);
      await pumpEventQueue();
      expect(avisos, ['publicar la canción']);
      await repo.cerrar();
    });

    test('si falla una donación, el aviso lo dice', () async {
      final fuente = _FuenteControlada()..errorAlEscribir = StateError('no');
      final avisos = <String>[];
      final repo = RepositorioMovimientosFirestore(
        fuente: fuente,
        uidActual: () => 'u1',
        alFallarEscritura: avisos.add,
      );
      repo.registrar(
        Movimiento(
          tipo: TipoMovimiento.donacion,
          detalle: 'Donación',
          monto: 500,
          fecha: DateTime(2026, 12),
        ),
      );
      await pumpEventQueue();
      expect(avisos, ['registrar la donación']);
      await repo.cerrar();
    });

    test('sin falla no se avisa nada', () async {
      final avisos = <String>[];
      final repo = RepositorioCatalogoFirestore(
        fuente: _FuenteControlada(),
        alFallarEscritura: avisos.add,
      );
      repo.agregarCanciones([_cancion('c1')]);
      await pumpEventQueue();
      expect(avisos, isEmpty);
      await repo.cerrar();
    });

    testWidgets('AvisosDeGuardado muestra el aviso', (tester) async {
      final errores = ErroresDeGuardado();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AvisosDeGuardado(
              errores: errores.errores,
              child: const SizedBox(),
            ),
          ),
        ),
      );
      errores.avisar('publicar el álbum');
      await tester.pump();
      expect(
        find.text(const Politicas().avisoErrorGuardado('publicar el álbum')),
        findsOneWidget,
      );
      await errores.cerrar();
    });

    testWidgets('AvisosDeGuardado: un error del stream no corta los avisos', (
      tester,
    ) async {
      final ctrl = StreamController<String>.broadcast();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AvisosDeGuardado(
              errores: ctrl.stream,
              child: const SizedBox(),
            ),
          ),
        ),
      );
      ctrl.addError(StateError('falló el stream'));
      await tester.pump();
      expect(tester.takeException(), isNull);

      ctrl.add('donar');
      // El evento llega en una microtarea; el segundo pump dibuja el aviso.
      await tester.pump();
      await tester.pump();
      expect(
        find.text(const Politicas().avisoErrorGuardado('donar')),
        findsOneWidget,
      );
      await ctrl.close();
    });

    testWidgets('AvisosDeGuardado: si cambia el stream, escucha el nuevo', (
      tester,
    ) async {
      final viejo = StreamController<String>.broadcast();
      final nuevo = StreamController<String>.broadcast();
      Widget armar(Stream<String> errores) => MaterialApp(
        home: Scaffold(
          body: AvisosDeGuardado(errores: errores, child: const SizedBox()),
        ),
      );
      await tester.pumpWidget(armar(viejo.stream));
      await tester.pumpWidget(armar(nuevo.stream));

      expect(viejo.hasListener, isFalse); // se canceló la suscripción vieja
      nuevo.add('publicar');
      // El evento llega en una microtarea; el segundo pump dibuja el aviso.
      await tester.pump();
      await tester.pump();
      expect(
        find.text(const Politicas().avisoErrorGuardado('publicar')),
        findsOneWidget,
      );
      await viejo.close();
      await nuevo.close();
    });
  });

  group('compra con límite de tiempo', () {
    test('si no se confirma a tiempo, no dice que falló', () async {
      final fuente = _FuenteControlada();
      final repo = RepositorioEntradasFirestore(
        fuente: fuente,
        uidActual: () => 'u1',
        limiteCompra: const Duration(milliseconds: 10),
      );
      final vm = EntradasViewModel(
        repositorioEntradas: repo,
        repositorioMovimientos: RepositorioMovimientosMemoria(movimientos: []),
        uidActual: () => 'u1',
      );
      final ok = await vm.comprarAsync(_concierto(), 1);

      expect(ok, isFalse);
      expect(vm.compraSinConfirmar, isTrue);
      expect(vm.ultimoResultadoCompra, ResultadoCompra.sinConfirmar);
      await repo.cerrar();
    });

    test('si falla (sin red), es un error y no "sin entradas"', () async {
      // El repositorio y el ViewModel registran el error con debugPrint. Se
      // captura en vez de imprimirlo, así la salida de `flutter test` queda
      // limpia.
      final logs = <String?>[];
      final debugPrintOriginal = debugPrint;
      debugPrint = (mensaje, {wrapWidth}) => logs.add(mensaje);
      addTearDown(() => debugPrint = debugPrintOriginal);

      final fuente = _FuenteControlada()
        ..errorEnTransaccion = StateError('unavailable');
      final repo = RepositorioEntradasFirestore(
        fuente: fuente,
        uidActual: () => 'u1',
      );
      final vm = EntradasViewModel(
        repositorioEntradas: repo,
        repositorioMovimientos: RepositorioMovimientosMemoria(movimientos: []),
        uidActual: () => 'u1',
      );

      final ok = await vm.comprarAsync(_concierto(), 1);

      expect(ok, isFalse);
      expect(vm.ultimoResultadoCompra, ResultadoCompra.error);
      expect(vm.compraSinConfirmar, isFalse);
      expect(logs, contains('La compra falló: Bad state: unavailable'));
      await repo.cerrar();
    });

    test('sin stock se rechaza (no es un error)', () async {
      final vm = EntradasViewModel(
        repositorioEntradas: RepositorioEntradasMemoria(
          conciertos: [_concierto(disponibles: 0)],
          entradas: [],
        ),
        repositorioMovimientos: RepositorioMovimientosMemoria(movimientos: []),
      );

      final ok = await vm.comprarAsync(_concierto(disponibles: 0), 1);

      expect(ok, isFalse);
      expect(vm.ultimoResultadoCompra, ResultadoCompra.rechazada);
    });
  });

  group('ContenidoConCarga', () {
    Future<void> mostrar(
      WidgetTester tester, {
      required EstadoCarga estado,
      required bool hayDatos,
      VoidCallback? onReintentar,
    }) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ContenidoConCarga(
            estado: estado,
            hayDatos: hayDatos,
            onReintentar: onReintentar ?? () {},
            child: const Text('los datos'),
          ),
        ),
      ),
    );

    testWidgets('cargando sin datos: indicador', (tester) async {
      await mostrar(tester, estado: EstadoCarga.cargando, hayDatos: false);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('los datos'), findsNothing);
    });

    testWidgets('error sin datos: aviso y Reintentar', (tester) async {
      var reintentos = 0;
      await mostrar(
        tester,
        estado: EstadoCarga.error,
        hayDatos: false,
        onReintentar: () => reintentos++,
      );
      expect(find.text(const Politicas().avisoErrorCarga), findsOneWidget);
      await tester.tap(find.text('Reintentar'));
      expect(reintentos, 1);
    });

    testWidgets('error con datos: los datos y la franja', (tester) async {
      await mostrar(tester, estado: EstadoCarga.error, hayDatos: true);
      expect(find.text('los datos'), findsOneWidget);
      expect(
        find.text(const Politicas().avisoErrorActualizacion),
        findsOneWidget,
      );
    });

    testWidgets('listo: solo los datos (aunque estén vacíos)', (tester) async {
      await mostrar(tester, estado: EstadoCarga.listo, hayDatos: false);
      expect(find.text('los datos'), findsOneWidget);
      expect(find.text('Reintentar'), findsNothing);
    });
  });
}
