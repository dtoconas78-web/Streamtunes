import 'package:flutter/material.dart';
import 'package:streamtunes_demo/inyeccion.dart';
import 'package:streamtunes_demo/models/album.dart';
import 'package:streamtunes_demo/theme/colores.dart';
import 'package:streamtunes_demo/theme/colores_app.dart';
import 'package:streamtunes_demo/utils/tiempo.dart';
import 'package:streamtunes_demo/views/widgets/animaciones.dart';
import 'package:streamtunes_demo/views/widgets/aviso.dart';
import 'package:streamtunes_demo/views/widgets/boton_modo_reproduccion.dart';
import 'package:streamtunes_demo/views/widgets/portada.dart';

// Pantalla Detalle de álbum: portada, datos, lista de canciones y el
// corazón para seguirlo (al seguirlo aparece en la Biblioteca).
class AlbumScreen extends StatelessWidget {
  final Album album;

  const AlbumScreen({super.key, required this.album});

  @override
  Widget build(BuildContext context) {
    final indices = catalogo.indicesDe(album.cancionIds);
    return Scaffold(
      appBar: AppBar(
        title: Text(album.titulo),
        actions: [
          // Corazón: seguir/dejar de seguir el álbum. Al seguirlo, aparece
          // en "Álbumes que sigo" de la Biblioteca.
          ListenableBuilder(
            listenable: seguimientoViewModel,
            builder: (context, _) {
              final sigo = seguimientoViewModel.sigoAlbum(album.id);
              return IconButton(
                icon: IconoAnimado(
                  sigo ? Icons.favorite : Icons.favorite_border,
                  color: sigo ? colorAcento : context.colores.textoSecundario,
                ),
                tooltip: sigo ? 'Dejar de seguir álbum' : 'Seguir álbum',
                onPressed: () {
                  seguimientoViewModel.alternarAlbum(album.id);
                  mostrarAviso(
                    context,
                    seguimientoViewModel.sigoAlbum(album.id)
                        ? 'Álbum "${album.titulo}" agregado a tu Biblioteca'
                        : 'Dejaste de seguir "${album.titulo}"',
                  );
                },
              );
            },
          ),
        ],
      ),
      // ListenableBuilder: resalta la canción que está sonando.
      body: ListenableBuilder(
        listenable: reproductor,
        builder: (context, _) {
          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Center(
                child: PortadaCuadrada(
                  color: colorDe(album.colorPortada),
                  itemId: album.id,
                  tamano: 180,
                  radio: 16,
                  icono: Icons.album,
                  tamanoIcono: 72,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                album.titulo,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                perfil.nombre,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: context.colores.textoSecundario,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${album.anio}, ${album.cancionIds.length} canciones',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: context.colores.textoSecundario,
                ),
              ),
              const SizedBox(height: 16),
              // Reproducir el álbum completo como cola + modo de reproducción
              // (en orden / aleatoria / solo esta canción) al lado. Wrap en vez
              // de Row: en pantallas angostas los botones se acomodan en otra
              // fila en vez de empujar un overflow horizontal.
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colorAcento,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 28,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Reproducir'),
                    onPressed: indices.isEmpty
                        ? null
                        : () => reproductor.reproducirCola(indices),
                  ),
                  const BotonModoReproduccion(),
                ],
              ),
              const SizedBox(height: 16),
              for (int i = 0; i < album.cancionIds.length; i++)
                _FilaCancionAlbum(
                  numero: i + 1,
                  id: album.cancionIds[i],
                  onTap: indices.isEmpty
                      ? null
                      : () => reproductor.reproducirCola(indices, inicio: i),
                ),
            ],
          );
        },
      ),
    );
  }
}

// Una fila de la lista de canciones del álbum.
class _FilaCancionAlbum extends StatelessWidget {
  final int numero;
  final String id; // id de la canción en el catálogo
  final VoidCallback? onTap;

  const _FilaCancionAlbum({required this.numero, required this.id, this.onTap});

  @override
  Widget build(BuildContext context) {
    // Resolvemos el id a la posición actual del catálogo.
    final indice = catalogo.canciones.indexWhere((c) => c.id == id);
    if (indice < 0) return const SizedBox.shrink();
    final cancion = catalogo.canciones[indice];
    final sonando = reproductor.indiceActual == indice;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: SizedBox(
        width: 28,
        child: Center(
          child: Text(
            '$numero',
            style: TextStyle(
              color: sonando ? colorAcento : context.colores.textoSecundario,
            ),
          ),
        ),
      ),
      title: Text(
        cancion.titulo,
        style: TextStyle(
          color: sonando ? colorAcento : context.colores.texto,
          fontWeight: sonando ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      trailing: sonando
          ? const Icon(Icons.graphic_eq, color: colorAcento)
          : Text(
              formatoTiempo(cancion.duracionSegundos),
              style: TextStyle(color: context.colores.textoSecundario),
            ),
      // Reproduce el álbum desde esta canción (cola del álbum).
      onTap: onTap,
    );
  }
}
