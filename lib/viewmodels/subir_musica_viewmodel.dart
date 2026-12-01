import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:streamtunes_demo/models/cancion.dart';
import 'package:streamtunes_demo/services/gestor_ciclo_vida.dart';

/// Un archivo de audio elegido (simulado): duración y peso.
typedef ArchivoAudio = ({String archivo, int segundos, double mb});

/// Lo que el formulario de "Subir música" manda a publicar. Lo arma la vista
/// con lo que escribió el usuario; las reglas las aplica el ViewModel.
class DatosPublicacion {
  const DatosPublicacion({
    required this.esAlbum,
    required this.titulo,
    required this.pistas,
    required this.colorPortada,
    required this.genero,
    required this.publica,
    this.descripcion = '',
    this.anio = '',
    this.rutaPortada,
  });

  final bool esAlbum;

  /// Título de la canción (suelta) o del álbum.
  final String titulo;

  /// Los audios con el título de cada uno (en un álbum).
  final List<({ArchivoAudio audio, String titulo})> pistas;
  final int colorPortada;
  final String genero;
  final bool publica;
  final String descripcion;
  final String anio;

  /// Foto de portada (opcional): queda para el álbum y sus canciones.
  final String? rutaPortada;
}

/// Publica en el catálogo y devuelve el id del álbum creado (si es álbum).
typedef PublicarEnCatalogo = String? Function({
  required List<Cancion> nuevas,
  String? tituloAlbum,
  String? anioAlbum,
  required int colorPortada,
});

/// Asigna la foto de portada a esos ids (álbum y canciones).
typedef AsignarPortada = Future<void> Function(List<String> ids, String ruta);

// Archivo de audio simulado: entre 2 y 5 minutos, y entre 3 y 9 MB.
const _duracionMinimaSimulada = 120; // segundos
const _rangoDuracionSimulada = 180; // segundos
const _pesoMinimoSimuladoMb = 3.0;
const _rangoPesoSimuladoMb = 6.0;

// Subida simulada: la barra avanza [_avancePorTick] cada [intervalo].
const _avancePorTick = 0.05;

/// ViewModel de "Subir música": elige los audios (simulados), valida que
/// alcancen, simula la subida con su progreso (que se frena en segundo plano)
/// y al terminar publica en el catálogo con la portada.
///
/// La vista solo junta lo que escribió el usuario y dibuja el estado.
class SubirMusicaViewModel extends ChangeNotifier {
  SubirMusicaViewModel({
    required this._publicar,
    required this._asignarPortada,
    GestorCicloVida? cicloVida,
    Random? azar,
    this.intervalo = const Duration(milliseconds: 120),
    DateTime Function()? ahora,
  }) : _azar = azar ?? Random(),
       _ahora = ahora ?? DateTime.now {
    // Si hay una subida en curso, su avance se frena al ir a segundo plano y
    // se reanuda al volver (ver gestor_ciclo_vida.dart).
    _darDeBajaCicloVida = cicloVida?.registrar(
      alPausar: pausar,
      alReanudar: reanudar,
    );
  }

  final PublicarEnCatalogo _publicar;
  final AsignarPortada _asignarPortada;
  final Random _azar;
  final DateTime Function() _ahora;
  final Duration intervalo;
  VoidCallback? _darDeBajaCicloVida;

  int _contadorArchivos = 0;
  Timer? _timer;
  DatosPublicacion? _enCurso;
  bool _desechado = false;

  bool _subiendo = false;
  bool get subiendo => _subiendo;

  double _progreso = 0;
  double get progreso => _progreso;

  /// Mensaje de "publicado" cuando terminó (la vista avisa y cierra).
  String? _publicado;
  String? get publicado => _publicado;

  /// true si la portada quedó usada por lo publicado (no hay que borrarla).
  bool get portadaPublicada => _publicado != null && _enCurso == null;

  /// SIMULADO: un archivo con duración y peso al azar. Con el paquete
  /// file_picker, acá se abriría el selector de archivos de audio.
  ArchivoAudio nuevoAudio() {
    _contadorArchivos++;
    return (
      archivo: 'audio_$_contadorArchivos.mp3',
      segundos:
          _duracionMinimaSimulada + _azar.nextInt(_rangoDuracionSimulada + 1),
      mb: _pesoMinimoSimuladoMb + _azar.nextDouble() * _rangoPesoSimuladoMb,
    );
  }

  /// Una canción lleva exactamente un audio; un álbum, al menos dos.
  static bool audiosValidos({required bool esAlbum, required int cantidad}) =>
      esAlbum ? cantidad >= 2 : cantidad == 1;

  /// Empieza la subida. Devuelve false (sin empezar) si los audios no
  /// alcanzan o si ya hay una subida en curso.
  bool publicar(DatosPublicacion datos) {
    if (_subiendo) return false;
    if (!audiosValidos(esAlbum: datos.esAlbum, cantidad: datos.pistas.length)) {
      return false;
    }
    _enCurso = datos;
    _subiendo = true;
    _progreso = 0;
    notifyListeners();
    _iniciarAvance();
    return true;
  }

  /// Frena el avance (la app fue a segundo plano).
  void pausar() {
    _timer?.cancel();
    _timer = null;
  }

  /// Retoma el avance si había una subida en curso.
  void reanudar() {
    if (_subiendo) _iniciarAvance();
  }

  void _iniciarAvance() {
    _timer ??= Timer.periodic(intervalo, (timer) {
      _progreso = min(1, _progreso + _avancePorTick);
      if (_progreso >= 1) {
        timer.cancel();
        _timer = null;
        _terminar();
      }
      if (!_desechado) notifyListeners();
    });
  }

  // Agrega lo subido al catálogo, con la portada si hay.
  void _terminar() {
    final datos = _enCurso;
    if (datos == null) return;
    final marca = _ahora().millisecondsSinceEpoch;
    final nuevas = [
      for (var i = 0; i < datos.pistas.length; i++)
        Cancion(
          id: 'pista-$marca-$i',
          titulo: datos.esAlbum ? datos.pistas[i].titulo : datos.titulo,
          duracionSegundos: datos.pistas[i].audio.segundos,
          reproducciones: 0,
          tendencia: 'Recién publicada',
          lugar: 'Sin datos todavía',
          horarioPico: 'Sin datos todavía',
          colorPortada: datos.colorPortada,
          genero: datos.genero,
          descripcion: datos.descripcion,
          publica: datos.publica,
        ),
    ];
    // El catálogo es el dueño de las listas: publica y notifica solo.
    final idAlbum = _publicar(
      nuevas: nuevas,
      tituloAlbum: datos.esAlbum ? datos.titulo : null,
      anioAlbum: datos.anio,
      colorPortada: datos.colorPortada,
    );
    final ruta = datos.rutaPortada;
    if (ruta != null) {
      unawaited(
        _asignarPortada([?idAlbum, for (final c in nuevas) c.id], ruta),
      );
    }
    _enCurso = null;
    _subiendo = false;
    _publicado = datos.esAlbum
        ? 'Álbum "${datos.titulo}" publicado'
        : '"${datos.titulo}" publicada';
  }

  @override
  void dispose() {
    _desechado = true;
    _timer?.cancel();
    _darDeBajaCicloVida?.call();
    super.dispose();
  }
}
