import 'package:flutter/material.dart';
import 'package:streamtunes_demo/data/carga_remota.dart';
import 'package:streamtunes_demo/inyeccion.dart' as inyeccion;
import 'package:streamtunes_demo/plataforma/plataforma.dart';
import 'package:streamtunes_demo/theme/colores.dart';
import 'package:streamtunes_demo/theme/colores_app.dart';

/// Muestra [child] según el estado de carga de los datos (el estado de un
/// Future llevado a la pantalla):
///
/// - cargando y sin datos: un indicador de progreso.
/// - error y sin datos: el aviso y el botón "Reintentar".
/// - error con datos: los datos, con una franja arriba para reintentar.
/// - si no: los datos.
///
/// [hayDatos] dice si ya hay algo para mostrar (p. ej. de la caché).
class ContenidoConCarga extends StatelessWidget {
  const ContenidoConCarga({
    super.key,
    required this.estado,
    required this.hayDatos,
    required this.onReintentar,
    required this.child,
    this.politicas,
    this.mensajeError,
  });

  final EstadoCarga estado;
  final bool hayDatos;
  final VoidCallback onReintentar;
  final Widget child;

  /// Textos de los avisos. Si no se pasa, se usa el de la app.
  final Politicas? politicas;

  /// Qué falló, ya traducido por el repositorio (null = texto genérico).
  final String? mensajeError;

  @override
  Widget build(BuildContext context) {
    final pols = politicas ?? inyeccion.politicas;
    if (!hayDatos && estado == EstadoCarga.cargando) {
      return const Center(child: CircularProgressIndicator(color: colorAcento));
    }
    if (!hayDatos && estado == EstadoCarga.error) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off,
                size: 48,
                color: context.colores.textoSecundario,
              ),
              const SizedBox(height: 12),
              Text(
                mensajeError ?? pols.avisoErrorCarga,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: onReintentar,
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }
    if (estado == EstadoCarga.error) {
      return Column(
        children: [
          Material(
            color: colorAcentoOscuro,
            child: Padding(
              padding: const EdgeInsets.only(left: 16, right: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      mensajeError ?? pols.avisoErrorActualizacion,
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                  TextButton(
                    onPressed: onReintentar,
                    child: const Text(
                      'Reintentar',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(child: child),
        ],
      );
    }
    return child;
  }
}
