import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:streamtunes_demo/data/repositorio_sesion.dart';
import 'package:streamtunes_demo/models/usuario.dart';
import 'package:streamtunes_demo/services/auth_service.dart';
import 'package:streamtunes_demo/services/recordar_sesion.dart';
import 'package:streamtunes_demo/viewmodels/auth_viewmodel.dart';

import 'dobles_persistencia.dart';

const _fan = Usuario(
  id: 'uid-fan',
  nombre: 'Fan',
  email: 'fan@example.com',
  rol: RolUsuario.oyente,
);
const _artista = Usuario(
  id: 'uid-artista',
  nombre: 'Artista',
  email: 'artista@example.com',
  rol: RolUsuario.artista,
);
const _invitado = Usuario(
  id: 'invitado_1',
  nombre: 'Invitado',
  email: '',
  rol: RolUsuario.invitado,
);

/// El proveedor de auth (Firebase en la app), controlado por el test.
class _ProveedorFalso implements SesionDelProveedor {
  _ProveedorFalso({this.uid, this.respuesta});

  /// Uid con sesión en el proveedor (null = sin sesión).
  String? uid;

  /// Si se pasa, [usuarioConSesion] devuelve esto (para demorar o fallar).
  Future<Usuario?> Function()? respuesta;

  int consultas = 0;
  final cambios = StreamController<String?>.broadcast();

  @override
  Future<Usuario?> usuarioConSesion({required RolUsuario rol}) {
    consultas++;
    final r = respuesta;
    if (r != null) return r();
    final id = uid;
    return Future.value(
      id == null
          ? null
          : Usuario(id: id, nombre: 'N', email: 'e@example.com', rol: rol),
    );
  }

  @override
  Stream<String?> get uids => cambios.stream;
}

void main() {
  late AuthViewModel auth;
  late _ProveedorFalso proveedor;
  late RepositorioSesionMemoria repo;
  late RecordarSesion recordar;

  void armar({SesionGuardada? guardada, _ProveedorFalso? conProveedor}) {
    auth = AuthViewModel(servicio: AuthServiceSimulado());
    proveedor = conProveedor ?? _ProveedorFalso();
    repo = RepositorioSesionMemoria(guardada);
    recordar = RecordarSesion(
      auth: auth,
      proveedor: proveedor,
      repositorio: repo,
      espera: const Duration(milliseconds: 50),
    );
  }

  tearDown(() => recordar.dispose());

  group('restaurar', () {
    test('vuelve a entrar con el rol guardado si el proveedor tiene el '
        'mismo uid', () async {
      armar(
        guardada: const SesionGuardada(uid: 'uid-fan', rol: RolUsuario.oyente),
        conProveedor: _ProveedorFalso(uid: 'uid-fan'),
      );
      await recordar.restaurar();
      expect(auth.usuario?.id, 'uid-fan');
      expect(auth.esOyente, isTrue);
    });

    test('también el artista', () async {
      armar(
        guardada: const SesionGuardada(
          uid: 'uid-artista',
          rol: RolUsuario.artista,
        ),
        conProveedor: _ProveedorFalso(uid: 'uid-artista'),
      );
      await recordar.restaurar();
      expect(auth.esArtista, isTrue);
    });

    test(
      'sin sesión guardada no consulta al proveedor: abre en el login',
      () async {
        armar(conProveedor: _ProveedorFalso(uid: 'uid-fan'));
        await recordar.restaurar();
        expect(auth.estaLogueado, isFalse);
        expect(proveedor.consultas, 0);
      },
    );

    test('si el proveedor ya no tiene la sesión, abre en el login y borra '
        'lo guardado', () async {
      armar(
        guardada: const SesionGuardada(uid: 'uid-fan', rol: RolUsuario.oyente),
      );
      await recordar.restaurar();
      await recordar.guardado;
      expect(auth.estaLogueado, isFalse);
      expect(await repo.leer(), isNull);
    });

    test('si el proveedor tiene OTRO usuario, no entra con él', () async {
      armar(
        guardada: const SesionGuardada(uid: 'uid-fan', rol: RolUsuario.oyente),
        conProveedor: _ProveedorFalso(uid: 'uid-otro'),
      );
      await recordar.restaurar();
      await recordar.guardado;
      expect(auth.estaLogueado, isFalse);
      expect(await repo.leer(), isNull);
    });

    test('si el proveedor tarda demasiado, abre en el login y conserva lo '
        'guardado para la próxima', () async {
      const guardada = SesionGuardada(uid: 'uid-fan', rol: RolUsuario.oyente);
      armar(
        guardada: guardada,
        conProveedor: _ProveedorFalso(
          respuesta: () => Completer<Usuario?>().future,
        ),
      );
      await recordar.restaurar();
      expect(auth.estaLogueado, isFalse);
      expect(await repo.leer(), guardada);
    });

    test('si el proveedor falla, abre en el login sin romper', () async {
      armar(
        guardada: const SesionGuardada(uid: 'uid-fan', rol: RolUsuario.oyente),
        conProveedor: _ProveedorFalso(
          respuesta: () => Future<Usuario?>.error(StateError('sin red')),
        ),
      );
      await recordar.restaurar();
      expect(auth.estaLogueado, isFalse);
    });
  });

  group('recordar', () {
    test('al entrar guarda uid y rol; al salir lo borra', () async {
      armar();
      recordar.iniciar();
      auth.login(_artista);
      await recordar.guardado;
      expect(
        await repo.leer(),
        const SesionGuardada(uid: 'uid-artista', rol: RolUsuario.artista),
      );

      auth.logout();
      await recordar.guardado;
      expect(await repo.leer(), isNull);
    });

    test('el invitado no se recuerda, y borra la sesión anterior', () async {
      armar(
        guardada: const SesionGuardada(uid: 'uid-fan', rol: RolUsuario.oyente),
        conProveedor: _ProveedorFalso(uid: 'uid-fan'),
      );
      await recordar.restaurar();
      recordar.iniciar();
      expect(auth.esOyente, isTrue);

      auth.login(_invitado);
      await recordar.guardado;
      expect(await repo.leer(), isNull);
    });

    test('después de restaurar no vuelve a escribir lo mismo', () async {
      const guardada = SesionGuardada(uid: 'uid-fan', rol: RolUsuario.oyente);
      armar(
        guardada: guardada,
        conProveedor: _ProveedorFalso(uid: 'uid-fan'),
      );
      await recordar.restaurar();
      await repo.borrar(); // si escribiera, volvería a aparecer
      recordar.iniciar();
      await recordar.guardado;
      expect(await repo.leer(), isNull);
    });

    test('si el proveedor cierra la sesión, la app también', () async {
      armar(conProveedor: _ProveedorFalso(uid: 'uid-fan'));
      recordar.iniciar();
      auth.login(_fan);
      proveedor.cambios.add(null);
      await pumpEventQueue();
      expect(auth.estaLogueado, isFalse);
      await recordar.guardado;
      expect(await repo.leer(), isNull);
    });

    test('el invitado no depende del proveedor: sigue adentro', () async {
      armar();
      recordar.iniciar();
      auth.login(_invitado);
      proveedor.cambios.add(null);
      await pumpEventQueue();
      expect(auth.esInvitado, isTrue);
    });

    test('un uid nuevo del proveedor no cierra nada', () async {
      armar();
      recordar.iniciar();
      auth.login(_fan);
      proveedor.cambios.add('uid-fan');
      await pumpEventQueue();
      expect(auth.esOyente, isTrue);
    });
  });

  group('RepositorioSesionPreferencias', () {
    test('guarda, lee y borra', () async {
      final repo = RepositorioSesionPreferencias(
        prefs: preferenciasEnMemoria(),
      );
      const sesion = SesionGuardada(uid: 'u1', rol: RolUsuario.artista);
      expect(await repo.leer(), isNull);
      await repo.guardar(sesion);
      expect(await repo.leer(), sesion);
      await repo.borrar();
      expect(await repo.leer(), isNull);
    });

    test('un rol desconocido o de invitado no se restaura', () async {
      for (final rol in ['desconocido', 'invitado']) {
        final repo = RepositorioSesionPreferencias(
          prefs: preferenciasEnMemoria({
            claveSesionUid: 'u1',
            claveSesionRol: rol,
          }),
        );
        expect(await repo.leer(), isNull, reason: rol);
      }
    });

    test('sin uid no hay sesión', () async {
      final repo = RepositorioSesionPreferencias(
        prefs: preferenciasEnMemoria({claveSesionRol: 'oyente'}),
      );
      expect(await repo.leer(), isNull);
    });
  });

  test('SesionGuardada.seRecuerda: solo artista y oyente', () {
    expect(SesionGuardada.seRecuerda(_fan), isTrue);
    expect(SesionGuardada.seRecuerda(_artista), isTrue);
    expect(SesionGuardada.seRecuerda(_invitado), isFalse);
    expect(SesionGuardada.seRecuerda(null), isFalse);
  });
}
