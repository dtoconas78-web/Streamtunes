import 'dart:async';

import 'package:flutter/foundation.dart';

/// A qué parte de la app lleva cada notificación cuando el usuario la toca.
/// Viaja como `payload` (su [name]) y vuelve a la app con el toque.
enum DestinoAviso {
  /// Recordatorio de un concierto: "Mis entradas" (oyente).
  entradas,

  /// Conciertos nuevos publicados: "Comprar entrada" (oyente).
  comprarEntrada,

  /// Donación recibida: "Ventas y donaciones" (artista).
  ventas,

  /// Reproducción en pausa: el reproductor.
  reproductor;

  String get payload => name;

  /// El destino de un payload (null = desconocido: se ignora).
  static DestinoAviso? dePayload(String? payload) =>
      payload == null ? null : DestinoAviso.values.asNameMap()[payload];
}

/// Lo que la app necesita saber de los toques, sin conocer el plugin.
abstract class FuenteToques {
  /// Payloads de las notificaciones que el usuario toca con la app abierta
  /// o en segundo plano.
  Stream<String> get toques;

  /// Payload de la notificación que ABRIÓ la app (estaba cerrada), o null.
  Future<String?> payloadInicial();
}

/// Junta varias fuentes de toques (notificaciones locales y push): los
/// toques de todas van al mismo lugar.
class FuenteToquesCombinada implements FuenteToques {
  FuenteToquesCombinada(this._fuentes);

  final List<FuenteToques> _fuentes;

  @override
  Stream<String> get toques {
    final juntos = StreamController<String>.broadcast();
    final suscripciones = <StreamSubscription<String>>[];
    juntos.onListen = () {
      for (final f in _fuentes) {
        suscripciones.add(
          f.toques.listen(juntos.add, onError: juntos.addError),
        );
      }
    };
    juntos.onCancel = () async {
      for (final s in suscripciones) {
        await s.cancel();
      }
      suscripciones.clear();
    };
    return juntos.stream;
  }

  /// La primera fuente que diga que abrió la app (una sola pudo abrirla).
  /// Si una falla, se siguen consultando las demás.
  @override
  Future<String?> payloadInicial() async {
    for (final f in _fuentes) {
      try {
        final payload = await f.payloadInicial();
        if (payload != null) return payload;
      } catch (e) {
        debugPrint('No se pudo leer la notificación que abrió la app: $e');
      }
    }
    return null;
  }
}

/// Lleva al usuario a la pantalla de la notificación que tocó, tanto con la
/// app abierta ([FuenteToques.toques]) como cuando la notificación la abrió
/// ([FuenteToques.payloadInicial]).
///
/// La app arranca en el login: si el destino todavía no se puede abrir (no
/// hay sesión, o es de otro rol), queda pendiente y se abre cuando cambia la
/// [sesion] y ya se puede.
class AtencionToques {
  AtencionToques({
    required this._fuente,
    required this._sesion,
    required this._puedeAbrir,
    required this._abrir,
  });

  final FuenteToques _fuente;
  final Listenable _sesion;
  final bool Function(DestinoAviso destino) _puedeAbrir;
  final void Function(DestinoAviso destino) _abrir;

  StreamSubscription<String>? _suscripcion;
  DestinoAviso? _pendiente;

  /// Destino que espera a que se pueda abrir (null = ninguno).
  DestinoAviso? get pendiente => _pendiente;

  Future<void> iniciar() async {
    _sesion.addListener(_reintentar);
    _suscripcion = _fuente.toques.listen(
      _atender,
      onError: (Object e) => debugPrint('Toque de notificación con error: $e'),
    );
    try {
      final inicial = await _fuente.payloadInicial();
      if (inicial != null) _atender(inicial);
    } catch (e) {
      debugPrint('No se pudo leer la notificación que abrió la app: $e');
    }
  }

  void _atender(String payload) {
    final destino = DestinoAviso.dePayload(payload);
    if (destino == null) return;
    _pendiente = destino;
    _reintentar();
  }

  void _reintentar() {
    final destino = _pendiente;
    if (destino == null || !_puedeAbrir(destino)) return;
    _pendiente = null;
    _abrir(destino);
  }

  Future<void> dispose() async {
    _sesion.removeListener(_reintentar);
    await _suscripcion?.cancel();
  }
}
