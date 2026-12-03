import 'package:flutter/material.dart';
import 'package:streamtunes_demo/inyeccion.dart';
import 'package:streamtunes_demo/navigation/navegacion.dart';
import 'package:streamtunes_demo/theme/colores.dart';
import 'package:streamtunes_demo/theme/colores_app.dart';
import 'package:streamtunes_demo/views/widgets/animaciones.dart';
import 'package:streamtunes_demo/views/widgets/portada.dart';

// Barra chica que acompaña en todas las pantallas mientras haya una canción
// elegida. Tocarla abre el reproductor grande.
class MiniReproductor extends StatelessWidget {
  const MiniReproductor({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([reproductor, perfil]),
      builder: (context, _) {
        final cancion = reproductor.cancion;
        // Se oculta si no hay canción o si ya está abierto el reproductor grande.
        final tecladoAbierto = MediaQuery.of(context).viewInsets.bottom > 0;
        if (cancion == null ||
            reproductor.pantallaCompletaAbierta ||
            tecladoAbierto) {
          return const SizedBox.shrink();
        }
        final progreso = reproductor.total == 0
            ? 0.0
            : reproductor.posicion / reproductor.total;

        return Material(
          color: context.colores.tarjeta,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Línea fina de progreso arriba del mini-player.
                BarraProgresoAnimada(
                  valor: progreso,
                  minHeight: 2,
                  backgroundColor: context.colores.fondo,
                  color: colorAcento,
                ),
                InkWell(
                  onTap: abrirReproductor,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                    child: Row(
                      children: [
                        PortadaCuadrada(
                          color: colorDe(cancion.colorPortada),
                          itemId: cancion.id,
                          tamano: 44,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                cancion.titulo,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                perfil.nombre,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: context.colores.textoSecundario,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Sin tooltip: cuando el mini-player vive fuera del
                        // Navigator (invitado/artista, en el builder de
                        // main.dart) un Tooltip no encuentra el Overlay y
                        // rompe la pantalla.
                        IconButton(
                          icon: IconoAnimado(
                            reproductor.reproduciendo
                                ? Icons.pause
                                : Icons.play_arrow,
                            color: colorAcento,
                            size: 30,
                          ),
                          onPressed: reproductor.alternarPausa,
                        ),
                        IconButton(
                          icon: const Icon(Icons.skip_next, size: 28),
                          onPressed: reproductor.siguiente,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
