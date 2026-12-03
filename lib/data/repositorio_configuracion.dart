import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Clave de la preferencia "notificaciones activadas". Es por DISPOSITIVO
/// (como el permiso del sistema), no por usuario. La lee también la tarea en
/// segundo plano (tareas_segundo_plano_workmanager.dart).
const String claveNotificacionesActivas = 'streamtunes.config.notificaciones';

/// Clave del tema elegido. Es por DISPOSITIVO, como las notificaciones.
const String claveTema = 'streamtunes.config.tema';

/// Tema de la app: el del sistema (por defecto), o uno fijo.
enum PreferenciaTema { sistema, claro, oscuro }

/// Preferencias de configuración que se guardan.
abstract class RepositorioConfiguracion {
  /// Lee lo guardado (una vez al arrancar, antes de crear el ViewModel).
  Future<void> cargar();

  bool get notificaciones;
  Future<void> guardarNotificaciones(bool activas);

  PreferenciaTema get tema;
  Future<void> guardarTema(PreferenciaTema tema);
}

/// En memoria (tests, o sin guardado local).
class RepositorioConfiguracionMemoria implements RepositorioConfiguracion {
  RepositorioConfiguracionMemoria({
    this._notificaciones = false,
    this._tema = PreferenciaTema.sistema,
  });

  bool _notificaciones;
  PreferenciaTema _tema;

  @override
  Future<void> cargar() async {}

  @override
  bool get notificaciones => _notificaciones;

  @override
  Future<void> guardarNotificaciones(bool activas) async {
    _notificaciones = activas;
  }

  @override
  PreferenciaTema get tema => _tema;

  @override
  Future<void> guardarTema(PreferenciaTema tema) async {
    _tema = tema;
  }
}

/// Guardada en el celular con [SharedPreferencesAsync]. Como la lectura es
/// asíncrona, [cargar] deja el valor en memoria y [notificaciones] lo
/// devuelve sin esperar.
class RepositorioConfiguracionPreferencias implements RepositorioConfiguracion {
  RepositorioConfiguracionPreferencias({required this._prefs});

  final SharedPreferencesAsync _prefs;
  bool _notificaciones = false;
  PreferenciaTema _tema = PreferenciaTema.sistema;

  @override
  Future<void> cargar() async {
    try {
      _notificaciones =
          await _prefs.getBool(claveNotificacionesActivas) ?? false;
    } catch (e) {
      debugPrint('No se pudo leer la preferencia de notificaciones: $e');
    }
    try {
      _tema =
          PreferenciaTema.values.asNameMap()[await _prefs.getString(
            claveTema,
          )] ??
          PreferenciaTema.sistema;
    } catch (e) {
      debugPrint('No se pudo leer el tema: $e');
    }
  }

  @override
  bool get notificaciones => _notificaciones;

  @override
  Future<void> guardarNotificaciones(bool activas) async {
    _notificaciones = activas;
    try {
      await _prefs.setBool(claveNotificacionesActivas, activas);
    } catch (e) {
      debugPrint('No se pudo guardar la preferencia de notificaciones: $e');
    }
  }

  @override
  PreferenciaTema get tema => _tema;

  @override
  Future<void> guardarTema(PreferenciaTema tema) async {
    _tema = tema;
    try {
      await _prefs.setString(claveTema, tema.name);
    } catch (e) {
      debugPrint('No se pudo guardar el tema: $e');
    }
  }
}
