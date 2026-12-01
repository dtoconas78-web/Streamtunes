import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:streamtunes_demo/data/errores_datos.dart';

/// En qué estado están los datos que llegan de afuera (Firestore): los tres
/// estados de un Future, llevados a la pantalla.
enum EstadoCarga {
  /// Todavía no llegó el primer dato.
  cargando,

  /// Los datos llegaron (pueden estar vacíos: "no hay nada" es un dato).
  listo,

  /// La carga falló. Si ya había datos, se conservan los últimos.
  error,
}

/// El peor estado de varios: con que uno falle hay error; con que uno siga
/// cargando, se sigue cargando.
EstadoCarga combinarEstados(Iterable<EstadoCarga> estados) {
  if (estados.contains(EstadoCarga.error)) return EstadoCarga.error;
  if (estados.contains(EstadoCarga.cargando)) return EstadoCarga.cargando;
  return EstadoCarga.listo;
}

/// Estado de carga y reintento para los repositorios que leen snapshots de
/// Firestore. La subclase escucha cada colección con [escuchar] dentro de
/// [suscribir]; el mixin lleva la cuenta de qué colecciones ya respondieron,
/// pasa a [EstadoCarga.error] si alguna falla y vuelve a suscribirse con
/// [reintentar] (un stream de Firestore que dio error ya no emite más).
mixin CargaRemota on ChangeNotifier {
  EstadoCarga _estadoCarga = EstadoCarga.cargando;
  final List<StreamSubscription<Object?>> _suscripciones = [];
  final Set<int> _sinPrimerDato = {};

  /// Último error de lectura o de escritura (los últimos datos válidos se
  /// conservan igual).
  Object? ultimoError;

  EstadoCarga get estadoCarga => _estadoCarga;

  /// El error de carga traducido para el usuario (ver errores_datos.dart):
  /// el repositorio es el que conoce los códigos de Firebase, no la vista.
  String? get mensajeError =>
      _estadoCarga == EstadoCarga.error ? mensajeParaError(ultimoError) : null;

  /// Crea las suscripciones, una por colección, con [escuchar].
  @protected
  void suscribir();

  /// Escucha [stream] y le pasa cada dato a [alCambiar]. Un error del stream
  /// (incluido uno al convertir los documentos) deja el estado en error.
  @protected
  void escuchar<T>(Stream<T> stream, void Function(T dato) alCambiar) {
    final indice = _suscripciones.length;
    _sinPrimerDato.add(indice);
    _suscripciones.add(
      stream.listen(
        (dato) {
          alCambiar(dato);
          _sinPrimerDato.remove(indice);
          if (_sinPrimerDato.isEmpty && _estadoCarga != EstadoCarga.listo) {
            _estadoCarga = EstadoCarga.listo;
            notifyListeners();
          }
        },
        onError: (Object e) {
          ultimoError = e;
          debugPrint(
            '$runtimeType: error de stream '
            '(se conservan los últimos datos válidos): $e',
          );
          if (_estadoCarga != EstadoCarga.error) {
            _estadoCarga = EstadoCarga.error;
            notifyListeners();
          }
        },
      ),
    );
  }

  /// Vuelve a pedir los datos: cancela las suscripciones y las crea de nuevo.
  Future<void> reintentar() async {
    await cerrar();
    _estadoCarga = EstadoCarga.cargando;
    notifyListeners();
    suscribir();
  }

  /// Cancela todas las suscripciones. Hay que esperarla (`await cerrar()`)
  /// para liberar de verdad.
  Future<void> cerrar() async {
    final pendientes = [for (final s in _suscripciones) s.cancel()];
    _suscripciones.clear();
    _sinPrimerDato.clear();
    await Future.wait(pendientes);
  }

  @override
  void dispose() {
    unawaited(cerrar());
    super.dispose();
  }
}

/// Se llama cuando una escritura que no se esperaba (fire-and-forget) falla,
/// con lo que se intentaba hacer (p. ej. "publicar la canción").
typedef AlFallarEscritura = void Function(String operacion);
