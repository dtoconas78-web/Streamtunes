import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamtunes_demo/models/usuario.dart';

/// Claves de la sesión guardada en el celular.
const String claveSesionUid = 'streamtunes.sesion.uid';
const String claveSesionRol = 'streamtunes.sesion.rol';

/// Lo que la app necesita recordar de la sesión, además de lo que ya guarda
/// Firebase Auth: el rol que eligió el usuario al entrar (Firebase no lo
/// conoce). Nada de contraseñas ni tokens.
@immutable
class SesionGuardada {
  const SesionGuardada({required this.uid, required this.rol});

  final String uid;
  final RolUsuario rol;

  /// Solo se recuerdan las cuentas registradas: el invitado es local y
  /// vuelve a empezar en el login.
  static bool seRecuerda(Usuario? usuario) =>
      usuario != null &&
      usuario.id.isNotEmpty &&
      (usuario.rol == RolUsuario.artista || usuario.rol == RolUsuario.oyente);

  @override
  bool operator ==(Object other) =>
      other is SesionGuardada && other.uid == uid && other.rol == rol;

  @override
  int get hashCode => Object.hash(uid, rol);

  @override
  String toString() => 'SesionGuardada($uid, ${rol.name})';
}

/// Dónde se guarda la sesión de la app.
abstract class RepositorioSesion {
  /// La sesión guardada, o null si no hay (o lo guardado no sirve).
  Future<SesionGuardada?> leer();

  Future<void> guardar(SesionGuardada sesion);

  Future<void> borrar();
}

/// En memoria (tests).
class RepositorioSesionMemoria implements RepositorioSesion {
  RepositorioSesionMemoria([this._sesion]);

  SesionGuardada? _sesion;

  @override
  Future<SesionGuardada?> leer() async => _sesion;

  @override
  Future<void> guardar(SesionGuardada sesion) async => _sesion = sesion;

  @override
  Future<void> borrar() async => _sesion = null;
}

/// En el celular, con [SharedPreferencesAsync]. Nunca lanza: si no se puede
/// leer o guardar, la app abre en el login, como antes.
class RepositorioSesionPreferencias implements RepositorioSesion {
  RepositorioSesionPreferencias({required this._prefs});

  final SharedPreferencesAsync _prefs;

  @override
  Future<SesionGuardada?> leer() async {
    try {
      final uid = await _prefs.getString(claveSesionUid);
      final rol = RolUsuario.values
          .asNameMap()[await _prefs.getString(claveSesionRol)];
      if (uid == null || uid.isEmpty || rol == null) return null;
      final sesion = SesionGuardada(uid: uid, rol: rol);
      // Un invitado guardado (no debería pasar) no se restaura.
      if (rol == RolUsuario.invitado) return null;
      return sesion;
    } catch (e) {
      debugPrint('No se pudo leer la sesión guardada: $e');
      return null;
    }
  }

  @override
  Future<void> guardar(SesionGuardada sesion) async {
    try {
      await _prefs.setString(claveSesionUid, sesion.uid);
      await _prefs.setString(claveSesionRol, sesion.rol.name);
    } catch (e) {
      debugPrint('No se pudo guardar la sesión: $e');
    }
  }

  @override
  Future<void> borrar() async {
    try {
      await _prefs.remove(claveSesionUid);
      await _prefs.remove(claveSesionRol);
    } catch (e) {
      debugPrint('No se pudo borrar la sesión guardada: $e');
    }
  }
}
