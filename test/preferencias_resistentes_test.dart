import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamtunes_demo/services/preferencias_resistentes.dart';

/// Preferencias falsas: guardan en un mapa y pueden fallar con el error que
/// la prueba elija (el de "conexión perdida" u otro).
class _PrefsFalsas implements SharedPreferencesAsync {
  _PrefsFalsas(this.datos, {this.error});

  final Map<String, Object?> datos;
  final Object? error;

  @override
  Future<String?> getString(String key) async {
    if (error != null) throw error!;
    return datos[key] as String?;
  }

  @override
  Future<void> setString(String key, String value) async {
    if (error != null) throw error!;
    datos[key] = value;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _perdida = PlatformException(
  code: codigoInstanciaPerdida,
  message: 'SharedPreferencesAsyncApi has not been registered.',
);

void main() {
  test('si se pierde la conexión, la recrea y reintenta una vez', () async {
    final datos = <String, Object?>{'ciudad': 'Mendoza'};
    var creadas = 0;
    var reinicios = 0;
    final prefs = PreferenciasResistentes(
      // La primera conexión quedó atada a un motor que ya se cerró.
      crear: () => creadas++ == 0
          ? _PrefsFalsas(datos, error: _perdida)
          : _PrefsFalsas(datos),
      reiniciarPlataforma: () => reinicios++,
    );

    expect(await prefs.getString('ciudad'), 'Mendoza');
    expect(prefs.reconexiones, 1);
    expect(reinicios, 1);

    // La conexión nueva sigue sirviendo, sin volver a recrearla.
    await prefs.setString('ciudad', 'San Juan');
    expect(datos['ciudad'], 'San Juan');
    expect(prefs.reconexiones, 1);
  });

  test('cualquier otro error se deja pasar, sin reintentar', () async {
    final prefs = PreferenciasResistentes(
      crear: () => _PrefsFalsas({}, error: StateError('disco lleno')),
    );

    expect(() => prefs.getString('x'), throwsStateError);
    expect(prefs.reconexiones, 0);
  });

  test('si la conexión nueva también falla, el error llega', () async {
    final prefs = PreferenciasResistentes(
      crear: () => _PrefsFalsas({}, error: _perdida),
    );

    await expectLater(prefs.getString('x'), throwsA(isA<PlatformException>()));
    expect(prefs.reconexiones, 1); // un solo reintento
  });
}
