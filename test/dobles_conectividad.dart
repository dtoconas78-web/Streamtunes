import 'dart:async';

import 'package:streamtunes_demo/services/fuente_conectividad.dart';

// Dobles compartidos por los tests de conectividad (no es un archivo de
// test: no termina en _test.dart, flutter test no lo ejecuta solo).

/// Fuente falsa para tests: no toca el plugin real ni hardware. El controlador
/// es sincrónico para que los eventos lleguen en el mismo instante del emit.
class FuenteConectividadFalsa implements FuenteConectividad {
  FuenteConectividadFalsa({this.estado = true});

  final StreamController<bool> _controlador = StreamController<bool>.broadcast(
    sync: true,
  );
  bool estado;

  @override
  Stream<bool> get cambios => _controlador.stream;

  @override
  Future<bool> get estadoActual async => estado;

  void emitir(bool online) {
    estado = online;
    _controlador.add(online);
  }

  Future<void> cerrar() => _controlador.close();
}
