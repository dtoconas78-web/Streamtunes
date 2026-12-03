import 'dart:async';

import 'package:flutter/material.dart';
import 'package:streamtunes_demo/inyeccion.dart';
import 'package:streamtunes_demo/navigation/rutas.dart';
import 'package:streamtunes_demo/theme/colores.dart';
import 'package:streamtunes_demo/theme/colores_app.dart';
import 'package:streamtunes_demo/utils/tiempo.dart';
import 'package:streamtunes_demo/views/widgets/boton_perfil.dart';
import 'package:streamtunes_demo/views/widgets/contenido_con_carga.dart';
import 'package:streamtunes_demo/views/widgets/portada.dart';

// Buscar: filtra en vivo canciones y álbumes del catálogo por texto.
class BuscarScreen extends StatefulWidget {
  const BuscarScreen({super.key});

  @override
  State<BuscarScreen> createState() => _BuscarScreenState();
}

class _BuscarScreenState extends State<BuscarScreen> {
  String _busqueda = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Buscar'),
        actions: [const BotonPerfil()],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              autofocus: true,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Canciones, álbumes...',
                prefixIcon: Icon(
                  Icons.search,
                  color: context.colores.textoSecundario,
                ),
                filled: true,
                fillColor: context.colores.tarjeta,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (texto) => setState(() => _busqueda = texto),
            ),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: catalogo,
              builder: (context, _) => ContenidoConCarga(
                estado: catalogo.estadoCarga,
                mensajeError: catalogo.mensajeError,
                hayDatos:
                    catalogo.canciones.isNotEmpty ||
                    catalogo.albumes.isNotEmpty,
                onReintentar: () => unawaited(catalogo.reintentar()),
                child: Builder(
                  builder: (context) {
                    final canciones = catalogo.buscarCanciones(_busqueda);
                    final albumes = catalogo.buscarAlbumes(_busqueda);
                    if (canciones.isEmpty && albumes.isEmpty) {
                      return Center(
                        child: Text(
                          'Sin resultados',
                          style: TextStyle(
                            color: context.colores.textoSecundario,
                          ),
                        ),
                      );
                    }
                    return ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        if (albumes.isNotEmpty) ...[
                          const Padding(
                            padding: EdgeInsets.fromLTRB(0, 8, 0, 4),
                            child: Text(
                              'Álbumes',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          for (final album in albumes)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: PortadaCuadrada(
                                color: colorDe(album.colorPortada),
                                itemId: album.id,
                                tamano: 48,
                                icono: Icons.album,
                              ),
                              title: Text(album.titulo),
                              subtitle: Text(
                                '${album.cancionIds.length} canciones · ${album.anio}',
                                style: TextStyle(
                                  color: context.colores.textoSecundario,
                                  fontSize: 12,
                                ),
                              ),
                              trailing: Icon(
                                Icons.chevron_right,
                                color: context.colores.textoSecundario,
                              ),
                              onTap: () =>
                                  irA(context, Rutas.album, argumentos: album),
                            ),
                        ],
                        if (canciones.isNotEmpty) ...[
                          const Padding(
                            padding: EdgeInsets.fromLTRB(0, 12, 0, 4),
                            child: Text(
                              'Canciones',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          for (final cancion in canciones)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: PortadaCuadrada(
                                color: colorDe(cancion.colorPortada),
                                itemId: cancion.id,
                                tamano: 48,
                              ),
                              title: Text(cancion.titulo),
                              subtitle: Text(
                                formatoTiempo(cancion.duracionSegundos),
                                style: TextStyle(
                                  color: context.colores.textoSecundario,
                                ),
                              ),
                              trailing: const Icon(
                                Icons.play_circle,
                                color: colorAcento,
                              ),
                              onTap: () {
                                final indice = catalogo.canciones.indexWhere(
                                  (c) => c.id == cancion.id,
                                );
                                if (indice >= 0) reproductor.reproducir(indice);
                              },
                            ),
                        ],
                        const SizedBox(height: 24),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
