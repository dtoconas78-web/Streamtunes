import 'package:flutter/widgets.dart';

/// Escucha el aviso del sistema "queda poca memoria"
/// ([WidgetsBindingObserver.didHaveMemoryPressure]) y libera la caché de
/// imágenes decodificadas (portadas y fotos de perfil): se vuelven a leer
/// del disco cuando hagan falta.
///
/// Para el ciclo de vida se usa AppLifecycleListener (ver
/// gestor_ciclo_vida.dart); el observer queda para los otros avisos.
class ObservadorMemoria with WidgetsBindingObserver {
  ObservadorMemoria({VoidCallback? liberar})
    : _liberar = liberar ?? _vaciarCacheImagenes;

  final VoidCallback _liberar;
  bool _registrado = false;

  /// Cuántas veces el sistema avisó poca memoria.
  int avisos = 0;

  void iniciar() {
    if (_registrado) return;
    WidgetsBinding.instance.addObserver(this);
    _registrado = true;
  }

  @override
  void didHaveMemoryPressure() {
    avisos++;
    _liberar();
  }

  /// Darse de baja SIEMPRE (como cualquier suscripción).
  void dispose() {
    if (!_registrado) return;
    WidgetsBinding.instance.removeObserver(this);
    _registrado = false;
  }

  static void _vaciarCacheImagenes() {
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
  }
}
