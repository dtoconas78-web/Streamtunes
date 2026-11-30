import 'package:flutter/material.dart';
import 'package:streamtunes_demo/inyeccion.dart' as inyeccion;
import 'package:streamtunes_demo/plataforma/plataforma.dart';
import 'package:streamtunes_demo/services/servicio_conectividad.dart';
import 'package:streamtunes_demo/theme/colores.dart';

/// Banner no invasivo de modo sin conexión: una franja arriba de todo que
/// aparece solo cuando el dispositivo se queda sin internet.
class BannerSinConexion extends StatelessWidget {
  const BannerSinConexion({super.key, required this.servicio, this.politicas});

  final ServicioConectividad servicio;

  /// Texto del aviso. Si no se pasa, se usa el de la app; los tests pasan
  /// otro.
  final Politicas? politicas;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: servicio,
      builder: (context, _) {
        if (servicio.estaConectado) return const SizedBox.shrink();
        // Va arriba de todo, fuera de las pantallas: necesita su propio
        // Material (estilo del texto) y dejar libre la barra de estado.
        return Material(
          color: colorAcentoOscuro,
          child: SafeArea(
            bottom: false,
            child: SizedBox(
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 6,
                  horizontal: 12,
                ),
                child: Text(
                  (politicas ?? inyeccion.politicas).avisoSinConexion,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
