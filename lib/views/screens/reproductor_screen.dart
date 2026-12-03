import 'dart:async';

import 'package:flutter/material.dart';
import 'package:streamtunes_demo/inyeccion.dart';
import 'package:streamtunes_demo/theme/colores.dart';
import 'package:streamtunes_demo/theme/colores_app.dart';
import 'package:streamtunes_demo/utils/tiempo.dart';
import 'package:streamtunes_demo/viewmodels/reproductor_viewmodel.dart';
import 'package:streamtunes_demo/views/widgets/animaciones.dart';
import 'package:streamtunes_demo/views/widgets/aviso.dart';
import 'package:streamtunes_demo/views/widgets/hoja_donacion.dart';
import 'package:streamtunes_demo/views/widgets/modo_reproduccion_ui.dart';
import 'package:streamtunes_demo/views/widgets/portada.dart';
import 'package:streamtunes_demo/views/widgets/requiere_registro.dart';

// Pantalla Reproductor: portada, controles y barra de progreso.
// No guarda estado propio: lee_todo del controlador global.
class ReproductorScreen extends StatelessWidget {
  const ReproductorScreen({super.key});

  void _avisar(BuildContext context, String mensaje) {
    mostrarAviso(context, mensaje);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([reproductor, perfil]),
      builder: (context, _) {
        final cancion = reproductor.cancion;
        if (cancion == null) return const Scaffold();
        final total = reproductor.total;
        final posicion = reproductor.posicion;
        final leGusta = reproductor.leGusta;

        return Scaffold(
          appBar: AppBar(
            // Flecha hacia abajo: cierra el reproductor y vuelve a donde estabas.
            // La música sigue sonando en el mini-player.
            leading: IconButton(
              icon: const Icon(Icons.keyboard_arrow_down, size: 30),
              tooltip: 'Cerrar',
              onPressed: () => Navigator.pop(context),
            ),
            title: const Text('Reproduciendo'),
            centerTitle: true,
            actions: [
              IconButton(
                icon: const Icon(Icons.share, color: colorAcento),
                tooltip: 'Compartir',
                onPressed: () =>
                    _avisar(context, 'Compartiendo "${cancion.titulo}"...'),
              ),
            ],
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: Column(
                children: [
                  // Portada grande: es lo más importante de la pantalla.
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 320),
                      child: AspectRatio(
                        aspectRatio: 1,
                        // Foto de portada si hay; si no, el color.
                        child: LayoutBuilder(
                          builder: (context, medidas) => PortadaCuadrada(
                            color: colorDe(cancion.colorPortada),
                            itemId: cancion.id,
                            tamano: medidas.maxWidth,
                            radio: 20,
                            tamanoIcono: 96,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  // Título, artista y botón de "me gusta".
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              cancion.titulo,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              perfil.nombre,
                              style: TextStyle(
                                fontSize: 14,
                                color: context.colores.textoSecundario,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: IconoAnimado(
                          leGusta ? Icons.favorite : Icons.favorite_border,
                          color: colorAcento,
                          size: 28,
                        ),
                        tooltip: leGusta ? 'Quitar de guardados' : 'Guardar',
                        onPressed: () {
                          // Guardar es solo para cuentas registradas.
                          if (authViewModel.esInvitado) {
                            unawaited(
                              mostrarDialogoRegistro(
                                context,
                                'guardar canciones',
                              ),
                            );
                          } else {
                            reproductor.alternarMeGusta();
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Barra de progreso: se puede arrastrar para saltar a otro momento.
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: colorAcento,
                      inactiveTrackColor: context.colores.tarjeta,
                      thumbColor: colorAcento,
                      overlayColor: colorAcento.withValues(alpha: 0.2),
                      trackHeight: 4,
                    ),
                    child: Slider(
                      min: 0,
                      max: total.toDouble(),
                      value: posicion.clamp(0, total).toDouble(),
                      onChanged: (valor) => reproductor.saltarA(valor.round()),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          formatoTiempo(posicion),
                          style: TextStyle(
                            fontSize: 12,
                            color: context.colores.textoSecundario,
                          ),
                        ),
                        Text(
                          formatoTiempo(total),
                          style: TextStyle(
                            fontSize: 12,
                            color: context.colores.textoSecundario,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Controles: anterior, play/pausa, siguiente.
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        iconSize: 40,
                        icon: const Icon(Icons.skip_previous),
                        tooltip: 'Anterior',
                        onPressed: reproductor.anterior,
                      ),
                      const SizedBox(width: 20),
                      Container(
                        decoration: const BoxDecoration(
                          color: colorAcento,
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          iconSize: 44,
                          padding: const EdgeInsets.all(14),
                          color: Colors.black,
                          icon: IconoAnimado(
                            reproductor.reproduciendo
                                ? Icons.pause
                                : Icons.play_arrow,
                          ),
                          tooltip: reproductor.reproduciendo
                              ? 'Pausar'
                              : 'Reproducir',
                          onPressed: reproductor.alternarPausa,
                        ),
                      ),
                      const SizedBox(width: 20),
                      IconButton(
                        iconSize: 40,
                        icon: const Icon(Icons.skip_next),
                        tooltip: 'Siguiente',
                        onPressed: reproductor.siguiente,
                      ),
                      const SizedBox(width: 12),
                      // Modo de la cola: en orden, aleatoria o solo esta canción.
                      IconButton(
                        iconSize: 26,
                        icon: Icon(reproductor.modo.icono),
                        color: reproductor.modo != ModoReproduccion.enOrden
                            ? colorAcento
                            : context.colores.textoSecundario,
                        tooltip: 'Modo: ${reproductor.modo.etiqueta}',
                        onPressed: reproductor.alternarModo,
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  // Apoyo directo al artista sin dejar de escuchar: la hoja de
                  // donación se abre acá mismo (el pago real se conecta en
                  // la fase 2).
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colorAcento,
                        side: const BorderSide(color: colorAcento),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      icon: const Icon(Icons.volunteer_activism),
                      label: Text('Apoyar a ${perfil.artista.nombre}'),
                      onPressed: () {
                        // Donar es solo para cuentas registradas.
                        if (authViewModel.esInvitado) {
                          unawaited(
                            mostrarDialogoRegistro(
                              context,
                              'apoyar al artista',
                            ),
                          );
                        } else {
                          unawaited(_apoyar(context));
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // Regla de la app: solo se le dona a un artista que seguís. Si todavía
  // no lo sigue, se le ofrece seguirlo y donar en un paso.
  Future<void> _apoyar(BuildContext context) async {
    final artista = perfil.artista;
    if (!seguimientoViewModel.sigo(artista.id)) {
      final seguir = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('Seguí a ${artista.nombre}'),
          content: const Text(
            'Para donarle a un artista primero tenés que seguirlo.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Seguir y donar'),
            ),
          ],
        ),
      );
      if (seguir != true || !context.mounted) return;
      seguimientoViewModel.seguir(artista.id);
    }
    await abrirDonacion(context, artista);
  }
}
