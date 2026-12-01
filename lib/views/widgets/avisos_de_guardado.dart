import 'dart:async';

import 'package:flutter/material.dart';
import 'package:streamtunes_demo/inyeccion.dart' as inyeccion;
import 'package:streamtunes_demo/plataforma/plataforma.dart';
import 'package:streamtunes_demo/views/widgets/aviso.dart';

/// Muestra un aviso cada vez que falla algo que se estaba guardando (ver
/// ErroresDeGuardado). Va una sola vez, arriba de todas las pantallas.
class AvisosDeGuardado extends StatefulWidget {
  const AvisosDeGuardado({
    super.key,
    required this.errores,
    required this.child,
    this.politicas,
  });

  final Stream<String> errores;
  final Widget child;

  /// Texto del aviso. Si no se pasa, se usa el de la app.
  final Politicas? politicas;

  @override
  State<AvisosDeGuardado> createState() => _AvisosDeGuardadoState();
}

class _AvisosDeGuardadoState extends State<AvisosDeGuardado> {
  StreamSubscription<String>? _suscripcion;

  @override
  void initState() {
    super.initState();
    _suscribir();
  }

  // Siempre con onError: un listen sin onError deja el error sin atrapar.
  // Un error del stream no corta los avisos que vengan después.
  void _suscribir() {
    _suscripcion = widget.errores.listen(
      _mostrar,
      onError: (Object e) =>
          debugPrint('AvisosDeGuardado: error en el stream de avisos: $e'),
    );
  }

  @override
  void didUpdateWidget(AvisosDeGuardado anterior) {
    super.didUpdateWidget(anterior);
    // Si cambió el stream, se deja el viejo y se escucha el nuevo.
    if (anterior.errores != widget.errores) {
      unawaited(_suscripcion?.cancel());
      _suscribir();
    }
  }

  void _mostrar(String operacion) {
    if (!mounted) return;
    final pols = widget.politicas ?? inyeccion.politicas;
    mostrarAviso(context, pols.avisoErrorGuardado(operacion));
  }

  @override
  void dispose() {
    unawaited(_suscripcion?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
