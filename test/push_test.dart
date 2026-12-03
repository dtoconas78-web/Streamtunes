import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamtunes_demo/data/fuente_firestore.dart';
import 'package:streamtunes_demo/data/repositorio_dispositivos.dart';
import 'package:streamtunes_demo/plataforma/plataforma.dart';
import 'package:streamtunes_demo/services/push/fuente_push.dart';
import 'package:streamtunes_demo/services/push/mensajes_push.dart';
import 'package:streamtunes_demo/services/push/registro_dispositivo.dart';
import 'package:streamtunes_demo/services/toques_notificaciones.dart';
import 'package:streamtunes_demo/utils/reloj.dart';

/// Doble de FCM. Como el real (probado en el emulador), el FID es de la
/// instalación: la baja lo desactiva pero el próximo registro da el mismo.
class _PushFalso implements FuentePush {
  int registros = 0;
  String fid = 'fid-1';
  int bajas = 0;
  bool sinFid = false;
  Object? errorBaja;
  final fids = StreamController<String>.broadcast();
  final mensajes = StreamController<MensajePush>.broadcast();
  final toquesPush = StreamController<String>.broadcast();
  String? inicial;

  @override
  Future<String?> registrar() async {
    if (sinFid) return null;
    registros++;
    return fid;
  }

  @override
  Stream<String> get fidsNuevos => fids.stream;

  @override
  Future<void> darDeBaja() async {
    bajas++;
    if (errorBaja != null) throw errorBaja!;
  }

  @override
  Stream<MensajePush> get mensajesEnPrimerPlano => mensajes.stream;

  @override
  Stream<String> get toques => toquesPush.stream;

  @override
  Future<String?> payloadInicial() async => inicial;
}

class _RepoFalso implements RepositorioDispositivos {
  final Map<String, Dispositivo> guardados = {};
  final List<String> borrados = [];
  int guardadas = 0;
  Object? errorGuardar;
  Object? errorBorrar;

  @override
  Future<void> guardar(Dispositivo dispositivo, DateTime ahora) async {
    if (errorGuardar != null) throw errorGuardar!;
    guardadas++;
    guardados[dispositivo.fid] = dispositivo;
  }

  @override
  Future<void> borrar(String fid) async {
    borrados.add(fid);
    if (errorBorrar != null) throw errorBorrar!;
    guardados.remove(fid);
  }
}

/// La sesión y la preferencia que mira el registro.
class _Estado extends ChangeNotifier {
  String? uid = 'u1';
  String? artistaId;
  bool notificaciones = true;

  void cambiar(void Function(_Estado e) cambio) {
    cambio(this);
    notifyListeners();
  }
}

void main() {
  group('MensajePush', () {
    test('lee el destino de data.destino', () {
      final m = MensajePush.desde(
        titulo: 'Recibiste una donación',
        cuerpo: 'Ana te donó \$500',
        datos: {'destino': 'ventas'},
      );
      expect(m.destino, DestinoAviso.ventas);
      expect(m.vacio, isFalse);
    });

    test('un destino desconocido o ausente queda en null', () {
      expect(MensajePush.desde(datos: {'destino': 'otro'}).destino, isNull);
      expect(MensajePush.desde().destino, isNull);
    });

    test('sin título ni cuerpo está vacío', () {
      expect(MensajePush.desde().vacio, isTrue);
    });
  });

  group('RegistroDispositivo', () {
    late _PushFalso push;
    late _RepoFalso repo;
    late _Estado estado;
    late RegistroDispositivo registro;

    setUp(() {
      push = _PushFalso();
      repo = _RepoFalso();
      estado = _Estado();
      registro = RegistroDispositivo(
        push: push,
        repositorio: repo,
        uid: () => estado.uid,
        artistaId: () => estado.artistaId,
        activo: () => estado.notificaciones,
        cambios: estado,
        plataforma: 'android',
        reloj: RelojFijo(DateTime(2026, 12, 2)),
      );
    });

    tearDown(() => registro.dispose());

    Future<void> cambiar(void Function(_Estado e) cambio) async {
      estado.cambiar(cambio);
      await registro.sincronizar();
    }

    test('con sesión y notificaciones, guarda el FID con el uid', () async {
      await registro.iniciar();

      expect(repo.guardados, {
        'fid-1': const Dispositivo(
          fid: 'fid-1',
          uid: 'u1',
          plataforma: 'android',
        ),
      });
    });

    test('un artista guarda también su artistaId', () async {
      estado.artistaId = 'mateo-cabral';
      await registro.iniciar();

      expect(repo.guardados['fid-1']?.artistaId, 'mateo-cabral');
    });

    test('el invitado (sin uid de Firebase) no se registra', () async {
      estado.uid = null;
      await registro.iniciar();

      expect(push.registros, 0);
      expect(repo.guardados, isEmpty);
    });

    test('con las notificaciones apagadas no se registra', () async {
      estado.notificaciones = false;
      await registro.iniciar();

      expect(push.registros, 0);
      expect(repo.guardados, isEmpty);
    });

    test('si nada cambió, no vuelve a escribir', () async {
      await registro.iniciar();
      await cambiar((_) {});
      await cambiar((_) {});

      expect(repo.guardadas, 1);
    });

    test('al cerrar sesión borra el documento y da de baja el FID', () async {
      await registro.iniciar();
      await cambiar((e) => e.uid = null);

      expect(repo.borrados, ['fid-1']);
      expect(push.bajas, 1);
      expect(registro.registrado, isNull);
    });

    test('otro usuario en el mismo celular vuelve a registrar el mismo FID '
        'a su nombre', () async {
      await registro.iniciar();
      await cambiar((e) => e.uid = null);
      await cambiar((e) => e.uid = 'u2');

      expect(push.registros, 2);
      expect(repo.guardados.keys, ['fid-1']);
      expect(repo.guardados['fid-1']?.uid, 'u2');
    });

    test('si el documento del anterior no se pudo borrar, el nuevo usuario '
        'lo pisa: los avisos del anterior no le llegan', () async {
      await registro.iniciar();
      repo.errorBorrar = StateError('sin red');
      await cambiar((e) => e.uid = null);
      expect(repo.guardados['fid-1']?.uid, 'u1'); // quedó el viejo

      repo.errorBorrar = null;
      await cambiar((e) => e.uid = 'u2');

      expect(repo.guardados['fid-1']?.uid, 'u2');
    });

    test('al apagar las notificaciones se da de baja', () async {
      await registro.iniciar();
      await cambiar((e) => e.notificaciones = false);

      expect(repo.guardados, isEmpty);
      expect(push.bajas, 1);
    });

    test('si falla el borrado del documento, igual da de baja el FID '
        '(la sesión de Firebase puede haberse cerrado antes)', () async {
      await registro.iniciar();
      repo.errorBorrar = StateError('permiso denegado');
      await cambiar((e) => e.uid = null);

      expect(push.bajas, 1);
      expect(registro.registrado, isNull);
    });

    test('si falla la baja en FCM, no lanza', () async {
      await registro.iniciar();
      push.errorBaja = StateError('sin red');

      await expectLater(cambiar((e) => e.uid = null), completes);
      expect(registro.registrado, isNull);
    });

    test('si FCM cambia el FID, reemplaza el documento', () async {
      await registro.iniciar();
      push.fids.add('fid-nuevo');
      await pumpEventQueue();
      await registro.sincronizar();

      expect(repo.borrados, ['fid-1']);
      expect(repo.guardados.keys, ['fid-nuevo']);
    });

    test('si FCM avisa el mismo FID, no hace nada', () async {
      await registro.iniciar();
      push.fids.add('fid-1');
      await pumpEventQueue();
      await registro.sincronizar();

      expect(repo.guardadas, 1);
      expect(repo.borrados, isEmpty);
    });

    test('si falla el guardado, reintenta en el próximo cambio', () async {
      repo.errorGuardar = StateError('sin red');
      await registro.iniciar();
      expect(registro.registrado, isNull);

      repo.errorGuardar = null;
      await cambiar((_) {});

      expect(repo.guardados.keys, ['fid-1']);
    });

    test('sin FID (FCM no respondió) no guarda nada', () async {
      push.sinFid = true;
      await registro.iniciar();

      expect(repo.guardados, isEmpty);
    });
  });

  group('RepositorioDispositivosFirestore', () {
    test(
      'guarda dispositivos/{fid} con uid, artistaId, plataforma y fecha',
      () async {
        final fuente = _FuenteDispositivos();
        final repo = RepositorioDispositivosFirestore(fuente: fuente);

        await repo.guardar(
          const Dispositivo(
            fid: 'fid-1',
            uid: 'u1',
            artistaId: 'mateo-cabral',
            plataforma: 'android',
          ),
          DateTime(2026, 12, 2),
        );

        final datos = fuente.docs['dispositivos/fid-1']!;
        expect(datos['uid'], 'u1');
        expect(datos['artistaId'], 'mateo-cabral');
        expect(datos['plataforma'], 'android');
        expect(datos['actualizado'], isNotNull);
      },
    );

    test('borra el documento del FID', () async {
      final fuente = _FuenteDispositivos()..docs['dispositivos/fid-1'] = {};
      await RepositorioDispositivosFirestore(fuente: fuente).borrar('fid-1');

      expect(fuente.docs, isEmpty);
    });

    test('con una fuente que no sabe borrar, falla claro', () {
      final repo = RepositorioDispositivosFirestore(fuente: _FuenteSinBorrar());

      expect(() => repo.borrar('fid-1'), throwsUnsupportedError);
    });
  });

  group('AtencionMensajesPush', () {
    late _PushFalso push;
    late List<MensajePush> mostrados;
    late bool activo;
    late AtencionMensajesPush atencion;

    setUp(() {
      push = _PushFalso();
      mostrados = [];
      activo = true;
      atencion = AtencionMensajesPush(
        push: push,
        activo: () => activo,
        mostrar: (m) async => mostrados.add(m),
      )..iniciar();
    });

    tearDown(() => atencion.dispose());

    Future<void> llega(MensajePush m) async {
      push.mensajes.add(m);
      await pumpEventQueue();
    }

    test(
      'con la app abierta muestra el push como notificación local',
      () async {
        await llega(
          const MensajePush(
            titulo: 'Nuevo concierto',
            cuerpo: 'Noche de Rock Local',
            destino: DestinoAviso.comprarEntrada,
          ),
        );

        expect(mostrados.single.titulo, 'Nuevo concierto');
      },
    );

    test(
      'las donaciones no se muestran: ya las avisa AvisoDonaciones',
      () async {
        await llega(
          const MensajePush(
            titulo: 'Recibiste una donación',
            cuerpo: 'Ana te donó \$500',
            destino: DestinoAviso.ventas,
          ),
        );

        expect(mostrados, isEmpty);
      },
    );

    test('con las notificaciones apagadas no muestra nada', () async {
      activo = false;
      await llega(const MensajePush(titulo: 'Hola', cuerpo: 'Chau'));

      expect(mostrados, isEmpty);
    });

    test('un mensaje vacío no se muestra', () async {
      await llega(const MensajePush(titulo: '', cuerpo: ''));

      expect(mostrados, isEmpty);
    });

    test('si mostrar falla, no rompe la escucha', () async {
      var intentos = 0;
      await atencion.dispose();
      atencion = AtencionMensajesPush(
        push: push,
        activo: () => true,
        mostrar: (_) async {
          intentos++;
          throw StateError('plugin');
        },
      )..iniciar();

      await llega(const MensajePush(titulo: 'a', cuerpo: 'b'));
      await llega(const MensajePush(titulo: 'c', cuerpo: 'd'));

      expect(intentos, 2);
    });
  });

  group('FuenteToquesCombinada', () {
    test('los toques de las locales y de las push llegan juntos', () async {
      final local = _PushFalso();
      final remota = _PushFalso();
      final recibidos = <String>[];
      final sub = FuenteToquesCombinada([local, remota]).toques
          .listen(recibidos.add);

      local.toquesPush.add('entradas');
      remota.toquesPush.add('ventas');
      await pumpEventQueue();

      expect(recibidos, ['entradas', 'ventas']);
      await sub.cancel();
    });

    test(
      'la notificación que abrió la app sale de la fuente que la tenga',
      () async {
        final local = _PushFalso();
        final remota = _PushFalso()..inicial = 'ventas';

        expect(
          await FuenteToquesCombinada([local, remota]).payloadInicial(),
          'ventas',
        );
      },
    );

    test('si una fuente falla, se consulta la siguiente', () async {
      final remota = _PushFalso()..inicial = 'entradas';

      expect(
        await FuenteToquesCombinada([_ToquesQueFallan(), remota])
            .payloadInicial(),
        'entradas',
      );
    });
  });

  group('Capacidades.plataformaConPush', () {
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('en Android sí', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(Capacidades.plataformaConPush, isTrue);
    });

    test('en iOS todavía no (falta APNs, fase 4)', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(Capacidades.plataformaConPush, isFalse);
    });

    test('la capacidad arranca en false (en los tests main() no corre)', () {
      expect(const Capacidades().notificacionesPush, isFalse);
    });
  });
}

class _ToquesQueFallan implements FuenteToques {
  @override
  Stream<String> get toques => const Stream.empty();

  @override
  Future<String?> payloadInicial() async => throw StateError('plugin');
}

/// Fuente con lo justo para el repositorio de dispositivos.
class _FuenteDispositivos extends _FuenteSinBorrar
    implements BorradorFirestore {
  @override
  Future<void> borrarDocumento(String coleccion, String id) async {
    docs.remove('$coleccion/$id');
  }
}

class _FuenteSinBorrar implements FuenteFirestore {
  final Map<String, Map<String, dynamic>> docs = {};

  @override
  Future<void> setDocumento(
    String coleccion,
    String id,
    Map<String, dynamic> datos,
  ) async {
    docs['$coleccion/$id'] = datos;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
