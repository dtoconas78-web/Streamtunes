import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:streamtunes_demo/data/repositorio_dispositivos.dart';
import 'package:streamtunes_demo/services/push/fuente_push.dart';
import 'package:streamtunes_demo/utils/reloj.dart';

/// Mantiene registrado este dispositivo para recibir push, de acuerdo con la
/// sesión y la preferencia de notificaciones.
///
/// - Con sesión de Firebase y las notificaciones activas, guarda su FID en
///   `dispositivos/{fid}` con el uid y, si es artista, su `artistaId`.
/// - Al cerrar sesión o apagar las notificaciones, borra ese documento y da
///   de baja el dispositivo en FCM. La baja es lo que garantiza que no
///   lleguen más avisos (por ejemplo, las donaciones del artista anterior en
///   un celular compartido): el borrado del documento puede fallar si la
///   sesión de Firebase ya se cerró. El FID es de la instalación y no
///   cambia: si después entra otro usuario, su registro pisa ese documento
///   (`dispositivos/{fid}`), así el dispositivo queda a nombre del nuevo.
/// - El invitado no tiene uid de Firebase ([uid] da null): no se registra.
/// - Si FCM cambia el FID, se reemplaza el documento.
class RegistroDispositivo {
  RegistroDispositivo({
    required this._push,
    required this._repositorio,
    required this._uid,
    required this._artistaId,
    required this._activo,
    required this._cambios,
    required this._plataforma,
    this._reloj = const RelojDelSistema(),
  });

  final FuentePush _push;
  final RepositorioDispositivos _repositorio;
  final String? Function() _uid;
  final String? Function() _artistaId;
  final bool Function() _activo;
  final Listenable _cambios;
  final String _plataforma;
  final Reloj _reloj;

  String? _fid;
  // Lo último que quedó guardado (null = nada registrado).
  Dispositivo? _registrado;
  StreamSubscription<String>? _suscripcion;
  // Una sincronización a la vez, en orden.
  Future<void> _cola = Future.value();

  /// Lo que quedó registrado (null = nada). Para los tests.
  @visibleForTesting
  Dispositivo? get registrado => _registrado;

  /// Empieza a seguir la sesión, la preferencia y los cambios de FID.
  Future<void> iniciar() {
    _cambios.addListener(_alCambiar);
    _suscripcion = _push.fidsNuevos.listen((fid) {
      if (fid == _fid) return;
      _fid = fid;
      _alCambiar();
    });
    return sincronizar();
  }

  void _alCambiar() => unawaited(sincronizar());

  /// Pone el registro al día. Nunca lanza.
  Future<void> sincronizar() => _cola = _cola.then((_) => _aplicar());

  Future<void> _aplicar() async {
    final uid = _uid();
    if (!_activo() || uid == null || uid.isEmpty) {
      await _darDeBaja();
      return;
    }
    try {
      final fid = _fid ??= await _push.registrar();
      if (fid == null) return;
      final deseado = Dispositivo(
        fid: fid,
        uid: uid,
        artistaId: _artistaId(),
        plataforma: _plataforma,
      );
      if (deseado == _registrado) return;
      final anterior = _registrado;
      if (anterior != null && anterior.fid != fid) {
        await _borrarDocumento(anterior.fid);
      }
      await _repositorio.guardar(deseado, _reloj.ahora());
      _registrado = deseado;
    } catch (e) {
      // Se reintenta en el próximo cambio (sesión, preferencia o FID).
      debugPrint('No se pudo registrar el dispositivo para push: $e');
    }
  }

  Future<void> _darDeBaja() async {
    final anterior = _registrado;
    if (anterior == null) return;
    _registrado = null;
    _fid = null;
    await _borrarDocumento(anterior.fid);
    try {
      await _push.darDeBaja();
    } catch (e) {
      debugPrint('No se pudo dar de baja el dispositivo en FCM: $e');
    }
  }

  Future<void> _borrarDocumento(String fid) async {
    try {
      await _repositorio.borrar(fid);
    } catch (e) {
      debugPrint('No se pudo borrar el dispositivo de push: $e');
    }
  }

  Future<void> dispose() async {
    _cambios.removeListener(_alCambiar);
    await _suscripcion?.cancel();
  }
}
