import 'package:flutter/foundation.dart';
import 'package:streamtunes_demo/data/carga_remota.dart';
import 'package:streamtunes_demo/data/repositorio_catalogo.dart';
import 'package:streamtunes_demo/models/album.dart';
import 'package:streamtunes_demo/models/cancion.dart';

// Dueño del catálogo (canciones y álbumes). Los datos viven en el
// [RepositorioCatalogo] inyectado (ver lib/inyeccion.dart): la UI no toca
// datos_ejemplo ni las listas del repo a mano, pasa por acá y las pantallas
// se actualizan solas con ListenableBuilder.
class CatalogoViewModel extends ChangeNotifier {
  CatalogoViewModel({required this._repositorio}) {
    // Reactividad: se reemiten los cambios del repositorio (altas locales en
    // memoria o snapshots remotos de Firestore), una sola suscripción.
    _repositorio.addListener(notifyListeners);
  }

  final RepositorioCatalogo _repositorio;

  /// Estado de la carga de los datos: la vista muestra cargando, los
  /// datos, o el error con "Reintentar".
  EstadoCarga get estadoCarga => _repositorio.estadoCarga;

  /// Qué falló, en palabras del usuario (null = texto genérico).
  String? get mensajeError => _repositorio.mensajeError;

  /// Vuelve a pedir los datos (botón "Reintentar").
  Future<void> reintentar() => _repositorio.reintentar();
  int _contadorAlbumes = 0;

  // Id de álbum único también entre arranques: con Firestore, un id repetido
  // (antes 'album-publicado-1' en cada arranque) PISABA el álbum ya publicado
  // con setDocumento. El timestamp no se repite al reabrir la app y se
  // comprueba contra el catálogo actual por si coincide dentro del mismo run.
  String _nuevoIdAlbum() {
    String id;
    do {
      _contadorAlbumes++;
      id =
          'album-publicado-${DateTime.now().microsecondsSinceEpoch}-'
          '$_contadorAlbumes';
    } while (_repositorio.albumes.any((a) => a.id == id));
    return id;
  }

  // Vistas de solo lectura: para publicar se usa [publicar].
  List<Cancion> get canciones => _repositorio.canciones;
  List<Album> get albumes => _repositorio.albumes;

  /// Canciones cuyo título contiene [texto] (sin distinguir mayúsculas).
  /// Con [texto] vacío devuelve todas.
  List<Cancion> buscarCanciones(String texto) =>
      canciones.where((c) => _coincide(c.titulo, texto)).toList();

  /// Álbumes cuyo título contiene [texto], con el mismo criterio.
  List<Album> buscarAlbumes(String texto) =>
      albumes.where((a) => _coincide(a.titulo, texto)).toList();

  bool _coincide(String titulo, String texto) {
    final buscado = texto.trim().toLowerCase();
    return buscado.isEmpty || titulo.toLowerCase().contains(buscado);
  }

  /// Posiciones en [canciones] de cada id de [cancionIds], en el mismo orden.
  /// Los ids que ya no están en el catálogo se descartan.
  List<int> indicesDe(List<String> cancionIds) =>
      [for (final id in cancionIds) canciones.indexWhere((c) => c.id == id)]
          .where((i) => i >= 0)
          .toList();

  // Publica canciones nuevas (sueltas o como álbum). No se notifica acá: el
  // repo ya notificó y este VM reemite por la suscripción (una notificación
  // por cambio real del repo). Devuelve el id del álbum creado (null si son
  // canciones sueltas), p. ej. para asociarle la foto de portada.
  String? publicar({
    required List<Cancion> nuevas,
    String? tituloAlbum,
    String? anioAlbum,
    required int colorPortada,
  }) {
    _repositorio.agregarCanciones(nuevas);
    if (tituloAlbum == null) return null;
    final idAlbum = _nuevoIdAlbum();
    _repositorio.agregarAlbum(
      Album(
        id: idAlbum,
        titulo: tituloAlbum,
        anio: anioAlbum ?? '',
        colorPortada: colorPortada,
        cancionIds: [for (final c in nuevas) c.id],
      ),
    );
    return idAlbum;
  }

  @override
  void dispose() {
    _repositorio.removeListener(notifyListeners);
    super.dispose();
  }
}
