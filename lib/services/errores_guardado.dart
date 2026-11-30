import 'dart:async';

/// Junta los errores de las escrituras que no se esperan (publicar una
/// canción, registrar una donación...): los repositorios los anuncian con
/// [avisar] y la vista los muestra (ver AvisosDeGuardado).
///
/// Sin red no hay error: Firestore guarda la escritura y la sube cuando
/// vuelve. Llegan acá los rechazos de verdad (p. ej. las reglas de
/// seguridad).
class ErroresDeGuardado {
  final StreamController<String> _controlador =
      StreamController<String>.broadcast();

  /// Lo que no se pudo hacer (p. ej. "publicar la canción").
  Stream<String> get errores => _controlador.stream;

  void avisar(String operacion) => _controlador.add(operacion);

  Future<void> cerrar() => _controlador.close();
}
