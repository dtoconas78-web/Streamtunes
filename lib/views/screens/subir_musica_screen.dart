import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:streamtunes_demo/inyeccion.dart';
import 'package:streamtunes_demo/theme/colores.dart';
import 'package:streamtunes_demo/theme/colores_app.dart';
import 'package:streamtunes_demo/utils/constantes.dart';
import 'package:streamtunes_demo/utils/formularios.dart';
import 'package:streamtunes_demo/viewmodels/foto_viewmodel.dart';
import 'package:streamtunes_demo/viewmodels/subir_musica_viewmodel.dart';
import 'package:streamtunes_demo/views/widgets/animaciones.dart';
import 'package:streamtunes_demo/views/widgets/aviso.dart';
import 'package:streamtunes_demo/views/widgets/boton_principal.dart';
import 'package:streamtunes_demo/views/widgets/seccion_audio.dart';
import 'package:streamtunes_demo/views/widgets/selector_foto.dart';
import 'package:streamtunes_demo/views/widgets/texto_error_campo.dart';

// Pantalla Subir música: una canción suelta o un álbum.
class SubirMusicaScreen extends StatefulWidget {
  const SubirMusicaScreen({super.key});

  @override
  State<SubirMusicaScreen> createState() => _SubirMusicaScreenState();
}

class _SubirMusicaScreenState extends State<SubirMusicaScreen> {
  final _formKey = GlobalKey<FormState>();
  final _tituloCtrl = TextEditingController();
  final _anioCtrl = TextEditingController(text: DateTime.now().year.toString());
  final _descripcionCtrl = TextEditingController();
  final List<PistaBorrador> _pistas = [];

  // Estado del formulario (lo que el usuario va eligiendo).
  bool _esAlbum = false;
  Color _colorPortada = coloresPortada.first;
  String _genero = generos.first;
  bool _publica = true;
  bool _errorAudio = false; // muestra el error si falta audio

  // La subida y la publicación las maneja el ViewModel (también frena la
  // subida en segundo plano, ver SubirMusicaViewModel).
  late final SubirMusicaViewModel _vm;

  // Foto de portada opcional (cámara o galería). Si no se publica, el
  // archivo se borra al salir de la pantalla.
  late final FotoViewModel _portada = FotoViewModel(
    fuente: fuenteFotos,
    almacen: almacenFotos,
    prefijo: 'portada',
  );

  @override
  void initState() {
    super.initState();
    _vm = SubirMusicaViewModel(
      publicar: catalogo.publicar,
      asignarPortada: repositorioPortadas.asignar,
      cicloVida: gestorCicloVida,
    )..addListener(_alCambiarSubida);
  }

  @override
  void dispose() {
    _vm
      ..removeListener(_alCambiarSubida)
      ..dispose();
    if (!_vm.portadaPublicada) unawaited(_portada.descartar());
    _portada.dispose();
    _tituloCtrl.dispose();
    _anioCtrl.dispose();
    _descripcionCtrl.dispose();
    for (final pista in _pistas) {
      pista.titulo.dispose();
    }
    super.dispose();
  }

  // Cuando terminó de publicar: avisa y vuelve al perfil.
  void _alCambiarSubida() {
    final mensaje = _vm.publicado;
    if (mensaje == null || !mounted) return;
    mostrarAviso(context, mensaje);
    Navigator.pop(context);
  }

  // Libera el controlador después del próximo frame, cuando el campo
  // de texto ya salió de pantalla.
  void _descartar(PistaBorrador pista) {
    WidgetsBinding.instance.addPostFrameCallback((_) => pista.titulo.dispose());
  }

  void _cambiarModo(bool esAlbum) {
    if (esAlbum == _esAlbum) return;
    final descartadas = List<PistaBorrador>.from(_pistas);
    setState(() {
      _esAlbum = esAlbum;
      // Al cambiar de modo se vacía la lista de audios para no mezclarlos.
      _pistas.clear();
      _errorAudio = false;
    });
    for (final pista in descartadas) {
      _descartar(pista);
    }
  }

  void _agregarPista() {
    final audio = _vm.nuevoAudio();
    setState(() {
      _pistas.add(
        PistaBorrador(
          archivo: audio.archivo,
          segundos: audio.segundos,
          mb: audio.mb,
        ),
      );
      _errorAudio = false;
    });
  }

  void _quitarPista(int indice) {
    final pista = _pistas[indice];
    setState(() => _pistas.removeAt(indice));
    _descartar(pista);
  }

  void _publicar() {
    final formularioOk = _formKey.currentState!.validate();
    final audioOk = SubirMusicaViewModel.audiosValidos(
      esAlbum: _esAlbum,
      cantidad: _pistas.length,
    );
    setState(() => _errorAudio = !audioOk);
    if (!formularioOk || !audioOk) return;
    _vm.publicar(
      DatosPublicacion(
        esAlbum: _esAlbum,
        titulo: _tituloCtrl.text.trim(),
        pistas: [
          for (final p in _pistas)
            (
              audio: (archivo: p.archivo, segundos: p.segundos, mb: p.mb),
              titulo: p.titulo.text.trim(),
            ),
        ],
        colorPortada: _colorPortada.toARGB32(),
        genero: _genero,
        publica: _publica,
        descripcion: _descripcionCtrl.text.trim(),
        anio: _anioCtrl.text.trim(),
        rutaPortada: _portada.ruta,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // No deja salir de la pantalla mientras se está subiendo.
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) => _formulario(context),
    );
  }

  Widget _formulario(BuildContext context) {
    final subiendo = _vm.subiendo;
    return PopScope(
      canPop: !subiendo,
      child: Scaffold(
        appBar: AppBar(title: const Text('Subir música')),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            // Mientras sube, no se puede tocar nada del formulario.
            child: AbsorbPointer(
              absorbing: subiendo,
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SelectorTipo(esAlbum: _esAlbum, onCambiar: _cambiarModo),
                    const SizedBox(height: 28),

                    _TituloSeccion(_esAlbum ? 'Canciones del álbum' : 'Audio'),
                    _esAlbum
                        ? AudioAlbum(
                            pistas: _pistas,
                            onAgregar: _agregarPista,
                            onQuitar: _quitarPista,
                          )
                        : AudioCancion(
                            pista: _pistas.isEmpty ? null : _pistas.first,
                            onSeleccionar: _agregarPista,
                            onQuitar: () => _quitarPista(0),
                          ),
                    if (_errorAudio)
                      TextoErrorCampo(
                        _esAlbum
                            ? 'Sumá al menos 2 canciones'
                            : 'Seleccioná el archivo de audio',
                      ),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'MP3, WAV o FLAC. Hasta $maxMbPorArchivo MB y $maxMinutosPorCancion minutos por canción.',
                        style: TextStyle(
                          fontSize: 12,
                          color: context.colores.textoSecundario,
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),

                    const _TituloSeccion('Portada'),
                    _SelectorColorPortada(
                      seleccionado: _colorPortada,
                      onElegir: (color) =>
                          setState(() => _colorPortada = color),
                    ),
                    const SizedBox(height: 12),
                    // Foto de portada opcional: si hay, reemplaza al color.
                    _FotoPortada(portada: _portada),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'La foto es opcional: sin foto se usa el color. Se ve en este celular.',
                        style: TextStyle(
                          fontSize: 12,
                          color: context.colores.textoSecundario,
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),

                    const _TituloSeccion('Datos'),
                    TextFormField(
                      controller: _tituloCtrl,
                      maxLength: 60,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: decoracionFormulario(
                        _esAlbum ? 'Título del álbum' : 'Título de la canción',
                      ),
                      validator: (valor) =>
                          (valor == null || valor.trim().isEmpty)
                          ? 'Escribí un título'
                          : null,
                    ),
                    if (_esAlbum) ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _anioCtrl,
                        maxLength: 4,
                        keyboardType: TextInputType.number,
                        decoration: decoracionFormulario('Año')
                            .copyWith(counterText: ''),
                        validator: validarAnioAlbum,
                      ),
                    ],
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: _genero,
                      dropdownColor: context.colores.tarjeta,
                      decoration: decoracionFormulario('Género'),
                      items: [
                        for (final genero in generos)
                          DropdownMenuItem(value: genero, child: Text(genero)),
                      ],
                      onChanged: (valor) {
                        if (valor != null) setState(() => _genero = valor);
                      },
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: _descripcionCtrl,
                      maxLength: 300,
                      maxLines: 3,
                      decoration: decoracionFormulario(
                        'Descripción (opcional)',
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: colorAcento,
                      title: const Text('Pública'),
                      subtitle: Text(
                        _publica
                            ? 'Cualquiera puede escucharla'
                            : 'Solo vos la vas a ver',
                        style: TextStyle(
                          fontSize: 12,
                          color: context.colores.textoSecundario,
                        ),
                      ),
                      value: _publica,
                      onChanged: (valor) => setState(() => _publica = valor),
                    ),
                    const SizedBox(height: 16),

                    // Mientras sube muestra el progreso; si no, el botón.
                    // Son dos widgets fijos y de ancho parecido: se cruzan
                    // con AnimatedCrossFade.
                    AnimatedCrossFade(
                      duration: duracionAnimacion,
                      sizeCurve: curvaAnimacion,
                      crossFadeState: subiendo
                          ? CrossFadeState.showSecond
                          : CrossFadeState.showFirst,
                      firstChild: BotonPrincipal(
                        texto: 'Publicar',
                        onPressed: _publicar,
                      ),
                      secondChild: _ProgresoSubida(progreso: _vm.progreso),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TituloSeccion extends StatelessWidget {
  const _TituloSeccion(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        texto,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
    );
  }
}

// Elige entre subir una canción suelta o un álbum.
class _SelectorTipo extends StatelessWidget {
  const _SelectorTipo({required this.esAlbum, required this.onCambiar});

  final bool esAlbum;
  final ValueChanged<bool> onCambiar;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<bool>(
        segments: const [
          ButtonSegment(
            value: false,
            label: Text('Canción'),
            icon: Icon(Icons.music_note),
          ),
          ButtonSegment(
            value: true,
            label: Text('Álbum'),
            icon: Icon(Icons.album),
          ),
        ],
        selected: {esAlbum},
        onSelectionChanged: (seleccion) => onCambiar(seleccion.first),
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: colorAcento,
          selectedForegroundColor: Colors.black,
        ),
      ),
    );
  }
}

// Muestras de color para la portada; la elegida lleva borde y tilde.
class _SelectorColorPortada extends StatelessWidget {
  const _SelectorColorPortada({
    required this.seleccionado,
    required this.onElegir,
  });

  final Color seleccionado;
  final ValueChanged<Color> onElegir;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (final color in coloresPortada)
          GestureDetector(
            onTap: () => onElegir(color),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: seleccionado == color
                      ? context.colores.texto
                      : Colors.transparent,
                  width: 3,
                ),
              ),
              child: seleccionado == color
                  ? const Icon(Icons.check, color: Colors.black)
                  : null,
            ),
          ),
      ],
    );
  }
}

// Miniatura de la foto de portada (si hay) y el botón para elegirla.
class _FotoPortada extends StatelessWidget {
  const _FotoPortada({required this.portada});

  final FotoViewModel portada;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: portada,
      builder: (context, _) {
        final ruta = portada.ruta;
        return Row(
          children: [
            if (ruta != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(
                  File(ruta),
                  width: 56,
                  height: 56,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: colorAcento,
                  side: const BorderSide(color: colorAcento),
                ),
                icon: portada.cargando
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add_a_photo),
                label: Text(
                  ruta == null ? 'Agregar foto de portada' : 'Cambiar foto',
                ),
                onPressed: portada.cargando
                    ? null
                    : () => unawaited(
                        cambiarFoto(
                          context,
                          portada,
                          titulo: 'Foto de portada',
                        ),
                      ),
              ),
            ),
          ],
        );
      },
    );
  }
}

// Barra y porcentaje mientras se "sube" la música.
class _ProgresoSubida extends StatelessWidget {
  const _ProgresoSubida({required this.progreso});

  /// Entre 0 y 1.
  final double progreso;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Avanza suave entre cada salto del 5% (ver animaciones.dart).
        BarraProgresoAnimada(
          valor: progreso,
          minHeight: 6,
          color: colorAcento,
          backgroundColor: context.colores.tarjeta,
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            'Subiendo... ${(progreso * 100).round()}%',
            style: TextStyle(color: context.colores.textoSecundario),
          ),
        ),
      ],
    );
  }
}
