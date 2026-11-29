import 'package:flutter/material.dart';
import 'package:streamtunes_demo/inyeccion.dart';
import 'package:streamtunes_demo/navigation/navegacion.dart';
import 'package:streamtunes_demo/navigation/rutas.dart';
import 'package:streamtunes_demo/theme/colores.dart';
import 'package:streamtunes_demo/utils/tiempo.dart';
import 'package:streamtunes_demo/views/widgets/estado_verificacion_ui.dart';
import 'package:streamtunes_demo/views/widgets/portada.dart';
import 'package:streamtunes_demo/views/widgets/quien_te_banca.dart';
import 'package:streamtunes_demo/views/widgets/selector_foto.dart';
import 'package:streamtunes_demo/views/widgets/tarjeta.dart';
import 'package:streamtunes_demo/views/widgets/tu_musica_en_numeros.dart';

// Perfil del artista con tabs y lista de canciones.
// Es Stateful porque el botón "Seguir" cambia de estado al tocarlo.
class PerfilArtistaScreen extends StatefulWidget {
  const PerfilArtistaScreen({super.key});

  @override
  State<PerfilArtistaScreen> createState() => _PerfilArtistaScreenState();
}

class _PerfilArtistaScreenState extends State<PerfilArtistaScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Perfil'),
        actions: [
          IconButton(
            icon: const Icon(Icons.event),
            tooltip: 'Publicar concierto',
            onPressed: () => irA(context, Rutas.publicarConcierto),
          ),
          IconButton(
            icon: const Icon(Icons.attach_money),
            tooltip: 'Ventas y donaciones',
            onPressed: () => irA(context, Rutas.ventas),
          ),
          const IconButton(
            icon: Icon(Icons.logout, color: colorAcento),
            tooltip: 'Cerrar sesión',
            onPressed: cerrarSesion,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: colorAcento,
        foregroundColor: Colors.black,
        icon: const Icon(Icons.upload),
        label: const Text('Subir música'),
        // Al volver no hace falta setState: el catálogo notifica solo.
        onPressed: () => irA(context, Rutas.subirMusica),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Encabezado (banner + avatar + datos + búsqueda): con Flexible y
            // scroll interno para que en pantallas chicas o con texto grande
            // nunca haya overflow vertical; las tabs y el contenido quedan
            // fijos abajo.
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    // Banner con gradiente detrás del avatar.
                    Container(
                      width: double.infinity,
                      height: 140,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [colorAcento, colorAcentoOscuro],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                    ),
                    // Avatar superpuesto al banner (con margen negativo simulado).
                    Transform.translate(
                      offset: const Offset(0, -50),
                      child: Column(
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: colorFondo, width: 4),
                            ),
                            // Foto de perfil del artista (si cargó una). Es
                            // la del usuario con sesión: un fan que mira este
                            // perfil no debe ver su propia foto acá.
                            child: ListenableBuilder(
                              listenable: fotoPerfilViewModel,
                              builder: (context, _) => AvatarFoto(
                                ruta: authViewModel.esArtista
                                    ? fotoPerfilViewModel.ruta
                                    : null,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          // Se actualiza solo cuando se edita el perfil.
                          ListenableBuilder(
                            listenable: perfil,
                            builder: (context, _) => Column(
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // Flexible: el nombre largo no puede
                                    // empujar un overflow horizontal.
                                    Flexible(
                                      child: Text(
                                        perfil.nombre,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    // La insignia aparece solo si el perfil está verificado.
                                    if (perfil.esVerificado) ...[
                                      const SizedBox(width: 6),
                                      const Icon(
                                        Icons.verified,
                                        color: colorVerificado,
                                        size: 20,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${perfil.pais}, 8.4K seguidores',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (!authViewModel.esArtista)
                            // Botón "Seguir": usa el mismo seguimiento que la pantalla
                            // de donación (seguir es lo que habilita donar).
                            ListenableBuilder(
                              listenable: seguimientoViewModel,
                              builder: (context, _) {
                                final sigo = seguimientoViewModel.sigo(
                                  perfil.artista.id,
                                );
                                return ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: sigo
                                        ? colorTarjeta
                                        : colorAcento,
                                    foregroundColor: sigo
                                        ? Colors.white
                                        : Colors.black,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20),
                                      side: sigo
                                          ? const BorderSide(color: colorAcento)
                                          : BorderSide.none,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 28,
                                      vertical: 10,
                                    ),
                                  ),
                                  onPressed: () {
                                    seguimientoViewModel.alternar(
                                      perfil.artista.id,
                                    );
                                    ScaffoldMessenger.of(context)
                                        .hideCurrentSnackBar();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          seguimientoViewModel.sigo(
                                                perfil.artista.id,
                                              )
                                              ? 'Ahora seguís a Mateo Cabral. Ya podés donarle.'
                                              : 'Dejaste de seguir a Mateo Cabral',
                                        ),
                                      ),
                                    );
                                  },
                                  child: Text(sigo ? 'Siguiendo' : 'Seguir'),
                                );
                              },
                            ),
                          Wrap(
                            alignment: WrapAlignment.center,
                            children: [
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                ),
                                onPressed: () =>
                                    irA(context, Rutas.editarPerfil),
                                icon: const Icon(
                                  Icons.edit,
                                  size: 16,
                                  color: colorAcento,
                                ),
                                label: const Text(
                                  'Editar perfil',
                                  style: TextStyle(color: colorAcento),
                                ),
                              ),
                              // El texto, ícono y color cambian según el estado.
                              ListenableBuilder(
                                listenable: perfil,
                                builder: (context, _) => TextButton.icon(
                                  style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  onPressed: () =>
                                      irA(context, Rutas.verificacion),
                                  icon: Icon(
                                    perfil.estadoVerificacion.icono,
                                    size: 16,
                                    color: perfil.estadoVerificacion.color,
                                  ),
                                  label: Text(
                                    perfil.estadoVerificacion.etiqueta,
                                    style: TextStyle(
                                      color: perfil.estadoVerificacion.color,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    // Solo el artista ve sus estadísticas y quiénes lo apoyan.
                    if (authViewModel.esArtista)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                        child: TuMusicaEnNumeros(metricas: metricasViewModel),
                      ),
                    if (authViewModel.esArtista)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                        child: QuienTeBanca(
                          ventas: ventasViewModel,
                          alVerTodo: () => irA(context, Rutas.ventas),
                        ),
                      ),
                    // Barra de búsqueda (solo visual, sin lógica).
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Container(
                        decoration: BoxDecoration(
                          color: colorTarjeta,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const TextField(
                          enabled: false,
                          decoration: InputDecoration(
                            hintText: 'Buscar canciones...',
                            hintStyle: TextStyle(color: Colors.grey),
                            prefixIcon: Icon(Icons.search, color: Colors.grey),
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ),
                    ),
                    // Cierro el encabezado scrollable (children + Column +
                    // SingleChildScrollView + Flexible): abajo quedan fijos el TabBar
                    // y el contenido de las tabs, sin overflow vertical.
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            // Tabs: Canciones / Álbumes / Sobre mí.
            TabBar(
              controller: _tabController,
              labelColor: colorAcento,
              unselectedLabelColor: Colors.grey,
              indicatorColor: colorAcento,
              tabs: const [
                Tab(text: 'Canciones'),
                Tab(text: 'Álbumes'),
                Tab(text: 'Sobre mí'),
              ],
            ),
            // Contenido de cada tab.
            Expanded(
              child: ListenableBuilder(
                listenable: catalogo,
                builder: (context, _) => TabBarView(
                  controller: _tabController,
                  children: [
                    // Tab 1: lista de canciones.
                    ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                      itemCount: catalogo.canciones.length,
                      itemBuilder: (context, index) {
                        final cancion = catalogo.canciones[index];
                        // Tarjeta estándar con borde de acento.
                        return Tarjeta(
                          bordeAcento: true,
                          child: ListTile(
                            leading: PortadaCuadrada(
                              color: colorDe(cancion.colorPortada),
                              itemId: cancion.id,
                              tamano: 44,
                            ),
                            title: Text(cancion.titulo),
                            subtitle: Text(
                              cancion.publica
                                  ? formatoTiempo(cancion.duracionSegundos)
                                  : '${formatoTiempo(cancion.duracionSegundos)}, privada',
                              style: const TextStyle(color: Colors.grey),
                            ),
                            trailing: const Icon(
                              Icons.bar_chart,
                              color: colorAcento,
                            ),
                            onTap: () => irA(
                              context,
                              Rutas.estadisticas,
                              argumentos: cancion,
                            ),
                          ),
                        );
                      },
                    ),
                    // Tab 2: lista de álbumes.
                    ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                      itemCount: catalogo.albumes.length,
                      itemBuilder: (context, index) {
                        final album = catalogo.albumes[index];
                        return Tarjeta(
                          bordeAcento: true,
                          child: ListTile(
                            leading: PortadaCuadrada(
                              color: colorDe(album.colorPortada),
                              itemId: album.id,
                              tamano: 44,
                              icono: Icons.album,
                            ),
                            title: Text(album.titulo),
                            subtitle: Text(
                              '${album.cancionIds.length} canciones, ${album.anio}',
                              style: const TextStyle(color: Colors.grey),
                            ),
                            trailing: const Icon(
                              Icons.chevron_right,
                              color: Colors.grey,
                            ),
                            onTap: () =>
                                irA(context, Rutas.album, argumentos: album),
                          ),
                        );
                      },
                    ),
                    // Tab 3: Sobre mí (se actualiza al editar el perfil).
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: ListenableBuilder(
                        listenable: perfil,
                        builder: (context, _) => Text(
                          perfil.bio,
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
