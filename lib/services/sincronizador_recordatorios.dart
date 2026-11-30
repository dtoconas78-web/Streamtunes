import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:streamtunes_demo/models/concierto.dart';
import 'package:streamtunes_demo/models/entrada.dart';
import 'package:streamtunes_demo/services/servicio_recordatorios.dart';
import 'package:streamtunes_demo/utils/reloj.dart';

/// Conciertos que deberían tener recordatorio programado: uno por concierto
/// (aunque haya varias entradas) y solo si el momento del aviso todavía no
/// pasó. Función pura: se prueba sin plugin.
List<Concierto> recordatoriosPendientes(
  Iterable<Entrada> entradas,
  DateTime ahora,
) {
  final porId = <int, Concierto>{};
  for (final e in entradas) {
    if (momentoRecordatorio(e.fecha, ahora) == null) continue;
    final concierto = Concierto(
      id: e.conciertoId,
      nombre: e.concierto,
      lugar: e.lugar,
      fecha: e.fecha,
      precio: e.precio,
      disponibles: 0,
    );
    porId[idRecordatorio(concierto)] = concierto;
  }
  return porId.values.toList();
}

/// Mantiene los recordatorios programados de acuerdo con las entradas del
/// usuario y la preferencia de notificaciones.
///
/// Las alarmas viven en el sistema, no en la app: se pierden al apagar y
/// prender las notificaciones (se cancelan todas), no existen en otro
/// celular o tras reinstalar, y quedarían las del usuario anterior al
/// cambiar de cuenta. Por eso, cada vez que cambian las entradas o la
/// preferencia, se cancelan todos y se vuelven a programar los que
/// corresponden. El id es fijo por concierto, así que no se duplican.
class SincronizadorRecordatorios {
  SincronizadorRecordatorios({
    required this._recordatorios,
    required this._entradas,
    required this._activos,
    required this._cambios,
    this._reloj = const RelojDelSistema(),
  }) {
    _cambios.addListener(sincronizar);
  }

  final ServicioRecordatorios _recordatorios;
  final List<Entrada> Function() _entradas;
  final bool Function() _activos;
  final Listenable _cambios;
  final Reloj _reloj;

  // Ids programados la última vez (null = todavía nada o falló): si no
  // cambiaron, no se toca el sistema.
  Set<int>? _programados;
  // Una sincronización a la vez, en orden.
  Future<void> _cola = Future.value();

  /// Pone los recordatorios al día. Nunca lanza.
  Future<void> sincronizar() => _cola = _cola.then((_) => _aplicar());

  Future<void> _aplicar() async {
    final deseados = _activos()
        ? recordatoriosPendientes(_entradas(), _reloj.ahora())
        : const <Concierto>[];
    final ids = {for (final c in deseados) idRecordatorio(c)};
    if (_programados != null && setEquals(ids, _programados)) return;
    try {
      await _recordatorios.cancelarRecordatorios();
      for (final c in deseados) {
        await _recordatorios.programarRecordatorioConcierto(c);
      }
      _programados = ids;
    } catch (e) {
      _programados = null; // se reintenta en el próximo cambio
      debugPrint('No se pudieron actualizar los recordatorios: $e');
    }
  }

  void dispose() => _cambios.removeListener(sincronizar);
}
