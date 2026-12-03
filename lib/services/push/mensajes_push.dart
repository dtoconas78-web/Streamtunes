import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:streamtunes_demo/services/push/fuente_push.dart';
import 'package:streamtunes_demo/services/toques_notificaciones.dart';

/// Muestra una notificación local (la implementa
/// ServicioNotificacionesLocal.mostrarAvisoPush).
typedef MostrarAvisoPush = Future<void> Function(MensajePush mensaje);

/// Muestra los push que llegan con la app abierta. Con la app en segundo
/// plano o cerrada los muestra el sistema y esto no interviene.
///
/// Las donaciones no se muestran acá: con la app abierta ya las avisa
/// AvisoDonaciones (services/aviso_donaciones.dart), y saldrían dos veces.
class AtencionMensajesPush {
  AtencionMensajesPush({
    required this._push,
    required this._activo,
    required this._mostrar,
  });

  /// Destinos que con la app abierta ya avisa otra parte de la app.
  static const Set<DestinoAviso> avisadosPorLaApp = {DestinoAviso.ventas};

  final FuentePush _push;
  final bool Function() _activo;
  final MostrarAvisoPush _mostrar;

  StreamSubscription<MensajePush>? _suscripcion;

  void iniciar() {
    _suscripcion ??= _push.mensajesEnPrimerPlano.listen(
      (mensaje) => unawaited(_atender(mensaje)),
      onError: (Object e) => debugPrint('Push con error: $e'),
    );
  }

  Future<void> _atender(MensajePush mensaje) async {
    if (!_activo() || mensaje.vacio) return;
    if (avisadosPorLaApp.contains(mensaje.destino)) return;
    try {
      await _mostrar(mensaje);
    } catch (e) {
      debugPrint('No se pudo mostrar el push: $e');
    }
  }

  Future<void> dispose() async {
    await _suscripcion?.cancel();
    _suscripcion = null;
  }
}
