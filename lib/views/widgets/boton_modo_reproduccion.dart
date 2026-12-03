import 'package:flutter/material.dart';
import 'package:streamtunes_demo/inyeccion.dart';
import 'package:streamtunes_demo/theme/colores.dart';
import 'package:streamtunes_demo/theme/colores_app.dart';
import 'package:streamtunes_demo/viewmodels/reproductor_viewmodel.dart';
import 'package:streamtunes_demo/views/widgets/aviso.dart';
import 'package:streamtunes_demo/views/widgets/modo_reproduccion_ui.dart';

// Botón del modo de reproducción: muestra el modo actual (en orden, aleatoria
// o solo esta canción) con ícono, texto y color distintos, y al tocarlo cicla
// al siguiente modo. Vive aparte para usar el mismo en álbum, playlist y
// reproductor grande.
class BotonModoReproduccion extends StatelessWidget {
  const BotonModoReproduccion({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: reproductor,
      builder: (context, _) {
        final modo = reproductor.modo;
        // "En orden" es el modo neutro (gris); los otros se resaltan.
        final activo = modo != ModoReproduccion.enOrden;
        return OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: activo
                ? colorAcento
                : context.colores.textoSecundario,
            side: BorderSide(
              color: activo ? colorAcento : context.colores.textoSecundario,
            ),
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            shape: const StadiumBorder(),
          ),
          onPressed: () {
            final nuevo = reproductor.alternarModo();
            mostrarAviso(context, 'Modo de reproducción: ${nuevo.etiqueta}');
          },
          // Row propio (en vez de OutlinedButton.icon) para que la etiqueta
          // pueda achicarse con ellipsis si el botón queda en un ancho chico.
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(modo.icono),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  modo.etiqueta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
