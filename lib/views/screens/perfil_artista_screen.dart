import 'package:flutter/material.dart';
import 'package:streamtunes_demo/inyeccion.dart';
import 'package:streamtunes_demo/navigation/navegacion.dart';
import 'package:streamtunes_demo/navigation/rutas.dart';
import 'package:streamtunes_demo/theme/colores.dart';
import 'package:streamtunes_demo/theme/colores_app.dart';
import 'package:streamtunes_demo/utils/tiempo.dart';
import 'package:streamtunes_demo/views/widgets/animaciones.dart';
import 'package:streamtunes_demo/views/widgets/aviso.dart';
import 'package:streamtunes_demo/views/widgets/estado_verificacion_ui.dart';
import 'package:streamtunes_demo/views/widgets/portada.dart';
import 'package:streamtunes_demo/views/widgets/quien_te_banca.dart';
import 'package:streamtunes_demo/views/widgets/selector_foto.dart';
import 'package:streamtunes_demo/views/widgets/tarjeta.dart';
import 'package:streamtunes_demo/views/widgets/tu_musica_en_numeros.dart';

// Perfil del artista con tabs y lista de canciones.
// Es Stateful porque es dueño del TabController de las tabs.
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
            // Encabezado con Flexible y scroll interno para que en pantallas
            // chicas o con texto grande nunca haya overflow vertical; las tabs
            // y el contenido quedan fijos abajo.
            const Flexible(
              child: SingleChildScrollView(child: _EncabezadoPerfil()),
            ),
            const SizedBox(height: 12),
            TabBar(
              controller: _tabController,
              labelColor: colorAcento,
              unselectedLabelColor: context.colores.textoSecundario,
              indicatorColor: colorAcento,
              tabs: const [
                Tab(text: 'Canciones'),
                Tab(text: 'Álbumes'),
                Tab(text: 'Sobre mí'),
              ],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: const [
                  _ListaCanciones(),
                  _ListaAlbumes(),
                  _SobreMi(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Banner, avatar, datos del artista, acciones, métricas y buscador.
class _EncabezadoPerfil extends StatelessWidget {
  const _EncabezadoPerfil();

  @override
  Widget build(BuildContext context) {
    final esArtista = authViewModel.esArtista;
    return Column(
      children: [
        const _Banner(),
        // Avatar y datos superpuestos al banner (margen negativo simulado).
        Transform.translate(
          offset: const Offset(0, -50),
          child: Column(
            children: [
              const _AvatarArtista(),
              const SizedBox(height: 10),
              const _DatosArtista(),
              const SizedBox(height: 12),
              if (!esArtista) const _BotonSeguir(),
              const _AccionesPerfil(),
            ],
          ),
        ),
        // Solo el artista ve sus estadísticas y quiénes lo apoyan.
        if (esArtista) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: TuMusicaEnNumeros(metricas: metricasViewModel),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: QuienTeBanca(
              ventas: ventasViewModel,
              alVerTodo: () => irA(context, Rutas.ventas),
            ),
          ),
        ],
        const _BuscadorDecorativo(),
      ],
    );
  }
}

// Banner con gradiente detrás del avatar.
class _Banner extends StatelessWidget {
  const _Banner();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 140,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [colorAcento, colorAcentoOscuro],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
    );
  }
}

// Foto de perfil del artista (si cargó una). Es la del usuario con sesión:
// un fan que mira este perfil no debe ver su propia foto acá.
class _AvatarArtista extends StatelessWidget {
  const _AvatarArtista();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: context.colores.fondo, width: 4),
      ),
      child: ListenableBuilder(
        listenable: fotoPerfilViewModel,
        builder: (context, _) => AvatarFoto(
          ruta: authViewModel.esArtista ? fotoPerfilViewModel.ruta : null,
        ),
      ),
    );
  }
}

// Nombre, insignia de verificado y país. Se actualiza al editar el perfil.
class _DatosArtista extends StatelessWidget {
  const _DatosArtista();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: perfil,
      builder: (context, _) => Column(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Flexible: el nombre largo no puede empujar un overflow
              // horizontal.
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
              if (perfil.esVerificado) ...[
                const SizedBox(width: 6),
                const Icon(Icons.verified, color: colorVerificado, size: 20),
              ],
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '${perfil.pais}, 8.4K seguidores',
            style: TextStyle(
              fontSize: 13,
              color: context.colores.textoSecundario,
            ),
          ),
        ],
      ),
    );
  }
}

// Botón "Seguir": usa el mismo seguimiento que la pantalla de donación
// (seguir es lo que habilita donar).
class _BotonSeguir extends StatelessWidget {
  const _BotonSeguir();

  void _alternar(BuildContext context) {
    final artistaId = perfil.artista.id;
    seguimientoViewModel.alternar(artistaId);
    mostrarAviso(
      context,
      seguimientoViewModel.sigo(artistaId)
          ? 'Ahora seguís a ${perfil.nombre}. Ya podés donarle.'
          : 'Dejaste de seguir a ${perfil.nombre}',
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: seguimientoViewModel,
      builder: (context, _) {
        final sigo = seguimientoViewModel.sigo(perfil.artista.id);
        final forma = BorderRadius.circular(20);
        // Al seguir, el fondo, el borde y el color del texto cambian suave
        // (AnimatedContainer + AnimatedDefaultTextStyle) en vez de saltar.
        return AnimatedContainer(
          duration: duracionAnimacion,
          curve: curvaAnimacion,
          decoration: BoxDecoration(
            color: sigo ? context.colores.tarjeta : colorAcento,
            borderRadius: forma,
            // Mismo ancho de borde en los dos estados: solo cambia el color,
            // así el botón no se mueve.
            border: Border.all(color: colorAcento),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: forma,
              onTap: () => _alternar(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 10,
                ),
                child: AnimatedDefaultTextStyle(
                  duration: duracionAnimacion,
                  curve: curvaAnimacion,
                  style: TextStyle(
                    color: sigo
                        ? context.colores.texto
                        : context.colores.sobreAcento,
                    fontWeight: FontWeight.w600,
                  ),
                  child: Text(sigo ? 'Siguiendo' : 'Seguir'),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// "Editar perfil" y el estado de verificación (texto, ícono y color cambian
// según el estado).
class _AccionesPerfil extends StatelessWidget {
  const _AccionesPerfil();

  @override
  Widget build(BuildContext context) {
    final estiloCompacto = TextButton.styleFrom(
      visualDensity: VisualDensity.compact,
    );
    return Wrap(
      alignment: WrapAlignment.center,
      children: [
        TextButton.icon(
          style: estiloCompacto,
          onPressed: () => irA(context, Rutas.editarPerfil),
          icon: const Icon(Icons.edit, size: 16, color: colorAcento),
          label: const Text(
            'Editar perfil',
            style: TextStyle(color: colorAcento),
          ),
        ),
        ListenableBuilder(
          listenable: perfil,
          builder: (context, _) {
            final estado = perfil.estadoVerificacion;
            return TextButton.icon(
              style: estiloCompacto,
              onPressed: () => irA(context, Rutas.verificacion),
              icon: Icon(estado.icono, size: 16, color: estado.color),
              label: Text(
                estado.etiqueta,
                style: TextStyle(color: estado.color),
              ),
            );
          },
        ),
      ],
    );
  }
}

// Barra de búsqueda (solo visual, sin lógica).
class _BuscadorDecorativo extends StatelessWidget {
  const _BuscadorDecorativo();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        decoration: BoxDecoration(
          color: context.colores.tarjeta,
          borderRadius: BorderRadius.circular(12),
        ),
        child: TextField(
          enabled: false,
          decoration: InputDecoration(
            hintText: 'Buscar canciones...',
            hintStyle: TextStyle(color: context.colores.textoSecundario),
            prefixIcon: Icon(
              Icons.search,
              color: context.colores.textoSecundario,
            ),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
      ),
    );
  }
}

// Espacio abajo de las listas para que el botón flotante no tape el último
// elemento.
const _paddingListas = EdgeInsets.fromLTRB(16, 16, 16, 88);

// Tab 1: canciones del artista; al tocar una se abren sus estadísticas.
// Escucha al catálogo: al publicar una canción aparece sola.
class _ListaCanciones extends StatelessWidget {
  const _ListaCanciones();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(listenable: catalogo, builder: _construir);
  }

  Widget _construir(BuildContext context, Widget? _) {
    final canciones = catalogo.canciones;
    return ListView.builder(
      padding: _paddingListas,
      itemCount: canciones.length,
      itemBuilder: (context, index) {
        final cancion = canciones[index];
        final duracion = formatoTiempo(cancion.duracionSegundos);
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
              cancion.publica ? duracion : '$duracion, privada',
              style: TextStyle(color: context.colores.textoSecundario),
            ),
            trailing: const Icon(Icons.bar_chart, color: colorAcento),
            onTap: () => irA(context, Rutas.estadisticas, argumentos: cancion),
          ),
        );
      },
    );
  }
}

// Tab 2: álbumes del artista. Escucha al catálogo como la tab 1.
class _ListaAlbumes extends StatelessWidget {
  const _ListaAlbumes();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(listenable: catalogo, builder: _construir);
  }

  Widget _construir(BuildContext context, Widget? _) {
    final albumes = catalogo.albumes;
    return ListView.builder(
      padding: _paddingListas,
      itemCount: albumes.length,
      itemBuilder: (context, index) {
        final album = albumes[index];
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
              style: TextStyle(color: context.colores.textoSecundario),
            ),
            trailing: Icon(
              Icons.chevron_right,
              color: context.colores.textoSecundario,
            ),
            onTap: () => irA(context, Rutas.album, argumentos: album),
          ),
        );
      },
    );
  }
}

// Tab 3: la bio del artista (se actualiza al editar el perfil).
class _SobreMi extends StatelessWidget {
  const _SobreMi();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: ListenableBuilder(
        listenable: perfil,
        builder: (context, _) => Text(
          perfil.bio,
          style: TextStyle(
            color: context.colores.textoSecundario,
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}
