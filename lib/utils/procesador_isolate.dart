import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:streamtunes_demo/models/metricas_cancion.dart';
import 'package:streamtunes_demo/models/movimiento.dart';
import 'package:streamtunes_demo/models/resumen_movimientos.dart';

/// Umbral de uso: recién conviene mandar el cómputo a un isolate aparte
/// cuando el lote es grande (más de [umbralIsolate] elementos) o cuando la
/// operación tarda más de un frame (~16 ms) y trabaría la UI. Abajo de eso,
/// llamar directo a la función es más barato que crear el isolate.
const int umbralIsolate = 200;

/// Si la plataforma tiene isolates. En la web no hay: `Isolate.run` falla.
const bool hayIsolates = !kIsWeb;

/// Ejecuta [tarea] en un isolate aparte y devuelve su resultado.
///
/// La tarea corre en otro hilo: no toca la UI y no bloquea el frame.
/// Ojo: solo se pueden mandar datos "sendable" (objetos planos como los
/// modelos de lib/models); no se pueden capturar servicios con estado.
///
/// En la web no hay isolates: la tarea corre directo en el hilo principal
/// (igual que haría `compute`). Funciona, pero no evita trabar la UI.
/// [conIsolate] permite probar ese camino en los tests.
Future<T> computarEnIsolate<T>(
  T Function() tarea, {
  bool conIsolate = hayIsolates,
}) async {
  if (!conIsolate) return tarea();
  return Isolate.run(tarea);
}

/// [resumirMovimientos] en un isolate aparte. Es una función de nivel
/// superior a propósito: la clausura solo captura [movimientos] (si se
/// armara dentro del ViewModel podría arrastrar el ViewModel entero).
/// Usar cuando `movimientos.length >= umbralIsolate`.
Future<ResumenMovimientos> resumirMovimientosEnIsolate(
  List<Movimiento> movimientos,
) => computarEnIsolate(() => resumirMovimientos(movimientos));

/// Resumen de métricas ([resumirMetricas]) corriendo en un isolate aparte
/// si hay muchas canciones (>= [umbralIsolate]); si no, directo.
Future<ResumenMetricas> resumirMetricasAdaptativo(
  List<MetricasCancion> metricas,
) => metricas.length >= umbralIsolate
    ? computarEnIsolate(() => resumirMetricas(metricas))
    : Future.value(resumirMetricas(metricas));
