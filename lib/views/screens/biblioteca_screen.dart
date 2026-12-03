import 'package:flutter/material.dart';
import 'package:streamtunes_demo/inyeccion.dart';
import 'package:streamtunes_demo/navigation/rutas.dart';
import 'package:streamtunes_demo/theme/colores.dart';
import 'package:streamtunes_demo/theme/colores_app.dart';
import 'package:streamtunes_demo/utils/formularios.dart';
import 'package:streamtunes_demo/views/widgets/boton_perfil.dart';
import 'package:streamtunes_demo/views/widgets/portada.dart';
import 'package:streamtunes_demo/views/widgets/tarjeta.dart';

// Mi biblioteca del oyente: playlists propias, artistas que sigo, entradas
// compradas, donaciones y álbumes. Todo se actualiza solo con los viewmodels.
class BibliotecaScreen extends StatelessWidget {
  const BibliotecaScreen({super.key});

  // Diálogo para crear una playlist nueva y abrirla enseguida.
  Future<void> _crearPlaylist(BuildContext context) async {
    final nombre = await showDialog<String>(
      context: context,
      builder: (ctx) => _DialogoNuevaPlaylist(
        alAceptar: (v) => Navigator.pop(ctx, v),
        alCancelar: () => Navigator.pop(ctx),
      ),
    );
    if (nombre == null || nombre.trim().isEmpty || !context.mounted) return;
    final playlist = playlistsViewModel.crear(nombre);
    irA(context, Rutas.playlist, argumentos: playlist);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Biblioteca'),
        actions: [const BotonPerfil()],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([
          playlistsViewModel,
          seguimientoViewModel,
          entradasViewModel,
          catalogo,
        ]),
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Mis playlists',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colorAcento,
                    side: const BorderSide(color: colorAcento),
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                  ),
                  onPressed: () => _crearPlaylist(context),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Crear playlist'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (playlistsViewModel.playlists.isEmpty)
              Text(
                'Todavía no creaste ninguna playlist. Tocá "Crear playlist" para armar la tuya.',
                style: TextStyle(
                  color: context.colores.textoSecundario,
                  fontSize: 13,
                ),
              )
            else
              for (final playlist in playlistsViewModel.playlists)
                Tarjeta(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const PortadaCuadrada(
                      color: colorAcento,
                      icono: Icons.queue_music,
                    ),
                    title: Text(playlist.nombre),
                    subtitle: Text(
                      '${playlist.cantidad} ${playlist.cantidad == 1 ? 'canción' : 'canciones'}',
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
                        irA(context, Rutas.playlist, argumentos: playlist),
                  ),
                ),
            const SizedBox(height: 20),
            const Text(
              'Artistas que sigo',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (seguimientoViewModel.seguidos.isEmpty)
              Text(
                'Todavía no seguís a nadie. Seguí a un artista para poder donarle (pantalla Donar).',
                style: TextStyle(
                  color: context.colores.textoSecundario,
                  fontSize: 13,
                ),
              )
            else
              for (final artista in seguimientoViewModel.seguidos)
                Tarjeta(
                  child: ListTile(
                    leading: const PortadaCuadrada(
                      color: colorAcento,
                      icono: Icons.person,
                    ),
                    title: Text(artista.nombre),
                    subtitle: Text(
                      'Le podés donar directo',
                      style: TextStyle(
                        color: context.colores.textoSecundario,
                        fontSize: 12,
                      ),
                    ),
                    trailing: const Icon(
                      Icons.volunteer_activism,
                      color: colorAcento,
                    ),
                    onTap: () => irA(context, Rutas.donar),
                  ),
                ),
            const SizedBox(height: 20),
            Tarjeta(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: const PortadaCuadrada(
                  color: colorAcento,
                  icono: Icons.confirmation_number,
                ),
                title: const Text('Mis entradas'),
                subtitle: Text(
                  '${entradasViewModel.entradasCompradas.length} comprada(s)',
                  style: TextStyle(
                    color: context.colores.textoSecundario,
                    fontSize: 12,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right,
                  color: context.colores.textoSecundario,
                ),
                onTap: () => irA(context, Rutas.entradas),
              ),
            ),
            Tarjeta(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: const PortadaCuadrada(
                  color: colorAcento,
                  icono: Icons.volunteer_activism,
                ),
                title: const Text('Donar al artista'),
                subtitle: Text(
                  '100% va directo al artista que seguís',
                  style: TextStyle(
                    color: context.colores.textoSecundario,
                    fontSize: 12,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right,
                  color: context.colores.textoSecundario,
                ),
                onTap: () => irA(context, Rutas.donar),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Álbumes que sigo',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (seguimientoViewModel.albumesSeguidos.isEmpty)
              Text(
                'Tocá el corazón en un álbum para seguirlo y verlo acá.',
                style: TextStyle(
                  color: context.colores.textoSecundario,
                  fontSize: 13,
                ),
              )
            else
              for (final album in seguimientoViewModel.albumesSeguidos)
                Tarjeta(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: PortadaCuadrada(
                      color: colorDe(album.colorPortada),
                      itemId: album.id,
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
                    trailing: const Icon(
                      Icons.favorite,
                      color: colorAcento,
                      size: 20,
                    ),
                    onTap: () => irA(context, Rutas.album, argumentos: album),
                  ),
                ),
            const SizedBox(height: 20),
            const Text(
              'Todos los álbumes',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            for (final album in catalogo.albumes)
              Tarjeta(
                child: ListTile(
                  leading: PortadaCuadrada(
                    color: colorDe(album.colorPortada),
                    itemId: album.id,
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
                  onTap: () => irA(context, Rutas.album, argumentos: album),
                ),
              ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

// Diálogo "Nueva playlist". El TextEditingController vive acá (no en el
// llamador) para no hacer dispose() mientras el diálogo todavía está montado
// durante la animación de cierre: eso rompía el árbol de widgets con
// "_dependents.isEmpty" al tocar "Crear".
class _DialogoNuevaPlaylist extends StatefulWidget {
  final void Function(String nombre) alAceptar;
  final VoidCallback alCancelar;

  const _DialogoNuevaPlaylist({
    required this.alAceptar,
    required this.alCancelar,
  });

  @override
  State<_DialogoNuevaPlaylist> createState() => _DialogoNuevaPlaylistState();
}

class _DialogoNuevaPlaylistState extends State<_DialogoNuevaPlaylist> {
  final _controlador = TextEditingController();

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: context.colores.tarjeta,
      title: const Text('Nueva playlist'),
      content: TextField(
        controller: _controlador,
        autofocus: true,
        maxLength: 40,
        textCapitalization: TextCapitalization.sentences,
        decoration: decoracionFormulario('Nombre de la playlist'),
        onSubmitted: widget.alAceptar,
      ),
      actions: [
        TextButton(
          onPressed: widget.alCancelar,
          child: Text(
            'Cancelar',
            style: TextStyle(color: context.colores.textoSecundario),
          ),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: colorAcento,
            foregroundColor: Colors.black,
          ),
          onPressed: () => widget.alAceptar(_controlador.text),
          child: const Text('Crear'),
        ),
      ],
    );
  }
}
