import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_android/shared_preferences_android.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// Código del error de shared_preferences_android cuando la conexión con el
/// plugin pertenece a un motor de Flutter que ya se cerró.
const String codigoInstanciaPerdida = 'unregistered-instance';

/// [SharedPreferencesAsync] que se recupera si pierde la conexión con el
/// plugin.
///
/// Por qué hace falta: shared_preferences_android elige UNA sola vez a qué
/// motor de Flutter hablarle. Si en ese momento también está vivo el motor
/// de una tarea de workmanager (otro isolate), la app puede quedar atada al
/// de la tarea; cuando la tarea termina y su motor se cierra, todas las
/// lecturas y escrituras fallan con [codigoInstanciaPerdida] hasta que se
/// reinicia la app (se vio en el emulador: no se cargaban las playlists ni
/// se guardaba la configuración).
///
/// Ante ese error (y solo ese) se vuelve a crear la conexión
/// ([reiniciarPlataforma] + [crear]) y se reintenta la operación una vez.
/// Cualquier otro error se deja pasar.
class PreferenciasResistentes implements SharedPreferencesAsync {
  PreferenciasResistentes({required this._crear, this._reiniciarPlataforma})
    : _conexion = _Conexion(_crear());

  final SharedPreferencesAsync Function() _crear;
  final void Function()? _reiniciarPlataforma;

  // SharedPreferencesAsync es inmutable: lo que cambia (la conexión actual)
  // vive en un objeto aparte.
  final _Conexion _conexion;

  /// Cuántas veces se recreó la conexión (para depurar y en las pruebas).
  int get reconexiones => _conexion.reconexiones;

  Future<T> _conReintento<T>(
    Future<T> Function(SharedPreferencesAsync prefs) operacion,
  ) async {
    try {
      return await operacion(_conexion.prefs);
    } on PlatformException catch (e) {
      if (e.code != codigoInstanciaPerdida) rethrow;
      debugPrint(
        'Preferencias: se perdió la conexión con el plugin, se recrea',
      );
      _reiniciarPlataforma?.call();
      _conexion
        ..prefs = _crear()
        ..reconexiones += 1;
      return operacion(_conexion.prefs);
    }
  }

  @override
  Future<Set<String>> getKeys({Set<String>? allowList}) =>
      _conReintento((p) => p.getKeys(allowList: allowList));

  @override
  Future<Map<String, Object?>> getAll({Set<String>? allowList}) =>
      _conReintento((p) => p.getAll(allowList: allowList));

  @override
  Future<bool?> getBool(String key) => _conReintento((p) => p.getBool(key));

  @override
  Future<int?> getInt(String key) => _conReintento((p) => p.getInt(key));

  @override
  Future<double?> getDouble(String key) =>
      _conReintento((p) => p.getDouble(key));

  @override
  Future<String?> getString(String key) =>
      _conReintento((p) => p.getString(key));

  @override
  Future<List<String>?> getStringList(String key) =>
      _conReintento((p) => p.getStringList(key));

  @override
  Future<bool> containsKey(String key) =>
      _conReintento((p) => p.containsKey(key));

  @override
  Future<void> setBool(String key, bool value) =>
      _conReintento((p) => p.setBool(key, value));

  @override
  Future<void> setInt(String key, int value) =>
      _conReintento((p) => p.setInt(key, value));

  @override
  Future<void> setDouble(String key, double value) =>
      _conReintento((p) => p.setDouble(key, value));

  @override
  Future<void> setString(String key, String value) =>
      _conReintento((p) => p.setString(key, value));

  @override
  Future<void> setStringList(String key, List<String> value) =>
      _conReintento((p) => p.setStringList(key, value));

  @override
  Future<void> remove(String key) => _conReintento((p) => p.remove(key));

  @override
  Future<void> clear({Set<String>? allowList}) =>
      _conReintento((p) => p.clear(allowList: allowList));
}

class _Conexion {
  _Conexion(this.prefs);

  SharedPreferencesAsync prefs;
  int reconexiones = 0;
}

/// Vuelve a crear la implementación de Android del plugin, para que elija
/// de nuevo el motor de Flutter (el de la app). En otras plataformas no
/// hace nada.
void reiniciarPlataformaPreferencias() {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  SharedPreferencesAsyncPlatform.instance = SharedPreferencesAsyncAndroid();
}

/// Las preferencias que usa la app (y la tarea de fondo).
SharedPreferencesAsync crearPreferencias() => PreferenciasResistentes(
  crear: SharedPreferencesAsync.new,
  reiniciarPlataforma: reiniciarPlataformaPreferencias,
);
