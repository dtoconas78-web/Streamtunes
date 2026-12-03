import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:streamtunes_demo/data/repositorio_sesion.dart';
import 'package:streamtunes_demo/models/usuario.dart';
import 'package:streamtunes_demo/viewmodels/auth_viewmodel.dart';

/// Lo que hace falta del proveedor de auth para recordar la sesión. Firebase
/// Auth ya guarda el usuario en el celular; lo implementa
/// FirebaseAuthService. Es aparte de AuthService para que los dobles de los
/// tests no tengan que implementarlo.
abstract class SesionDelProveedor {
  /// El usuario con sesión en el proveedor al arrancar (con el [rol] que
  /// eligió la app), o null si no hay. Espera a que el proveedor termine de
  /// leer lo que tiene guardado.
  Future<Usuario?> usuarioConSesion({required RolUsuario rol});

  /// Uid del usuario con sesión en el proveedor cada vez que cambia (null =
  /// se cerró, por ejemplo porque deshabilitaron la cuenta).
  Stream<String?> get uids;
}

/// Hace que la app recuerde la sesión entre arranques:
/// - Al iniciar sesión (artista u oyente) guarda el uid y el rol; al cerrarla
///   o entrar como invitado, lo borra.
/// - Al arrancar ([restaurar]) vuelve a entrar si el proveedor todavía tiene
///   la sesión de ese mismo uid.
/// - Si el proveedor cierra la sesión por su cuenta, la app también.
class RecordarSesion {
  RecordarSesion({
    required this._auth,
    required this._proveedor,
    required this._repositorio,
    this.espera = const Duration(seconds: 5),
  });

  final AuthViewModel _auth;
  final SesionDelProveedor _proveedor;
  final RepositorioSesion _repositorio;

  /// Cuánto se espera al proveedor al arrancar. Pasado ese tiempo la app
  /// abre en el login (no queda trabada en la pantalla de carga).
  final Duration espera;

  StreamSubscription<String?>? _suscripcion;
  SesionGuardada? _guardada;
  // Una escritura a la vez, en orden (login y logout seguidos).
  Future<void> _cola = Future.value();

  /// Vuelve a entrar con la sesión guardada, si el proveedor la tiene. Nunca
  /// lanza. Se llama una vez al arrancar, antes de [iniciar].
  Future<void> restaurar() async {
    final guardada = await _repositorio.leer();
    _guardada = guardada;
    if (guardada == null || _auth.estaLogueado) return;
    try {
      final usuario = await _proveedor
          .usuarioConSesion(rol: guardada.rol)
          .timeout(espera);
      if (usuario == null || usuario.id != guardada.uid) {
        // El proveedor no tiene esa sesión: lo guardado ya no sirve.
        await _borrar();
        return;
      }
      _auth.login(usuario);
    } on TimeoutException {
      // Se conserva: quizás la próxima vez el proveedor responde a tiempo.
      debugPrint('La sesión no se restauró: el proveedor tardó más de $espera');
    } catch (e) {
      debugPrint('No se pudo restaurar la sesión: $e');
    }
  }

  /// Empieza a seguir los cambios de sesión de la app y del proveedor.
  void iniciar() {
    _auth.addListener(_alCambiarSesion);
    _suscripcion = _proveedor.uids.listen(
      _alCambiarProveedor,
      onError: (Object e) => debugPrint('Error en la sesión del proveedor: $e'),
    );
    _alCambiarSesion();
  }

  void _alCambiarSesion() {
    final usuario = _auth.usuario;
    if (SesionGuardada.seRecuerda(usuario)) {
      final sesion = SesionGuardada(uid: usuario!.id, rol: usuario.rol);
      if (sesion == _guardada) return;
      _guardada = sesion;
      _encolar(() => _repositorio.guardar(sesion));
    } else if (_guardada != null) {
      unawaited(_borrar());
    }
  }

  void _alCambiarProveedor(String? uid) {
    if (uid != null) return;
    // El proveedor cerró la sesión (cuenta deshabilitada, clave cambiada en
    // otro lado...): la app no puede seguir como si nada. El invitado no
    // depende del proveedor.
    if (_auth.esRegistrado) _auth.logout();
  }

  Future<void> _borrar() {
    _guardada = null;
    return _encolar(_repositorio.borrar);
  }

  Future<void> _encolar(Future<void> Function() accion) =>
      _cola = _cola.then((_) => accion());

  /// Espera a que se terminen de guardar los cambios (para los tests).
  @visibleForTesting
  Future<void> get guardado => _cola;

  Future<void> dispose() async {
    _auth.removeListener(_alCambiarSesion);
    await _suscripcion?.cancel();
  }
}
