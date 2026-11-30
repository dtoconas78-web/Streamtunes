import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:streamtunes_demo/data/carga_remota.dart';
import 'package:streamtunes_demo/data/fuente_firestore.dart';
import 'package:streamtunes_demo/data/repositorio_catalogo.dart';
import 'package:streamtunes_demo/models/album.dart';
import 'package:streamtunes_demo/models/cancion.dart';

/// Catálogo en Cloud Firestore (colecciones `canciones` y `albumes`) con
/// snapshots en tiempo real.
///
/// Comportamiento asíncrono de la caché: los getters son SINCROS por contrato
/// y la caché local arranca VACÍA; se llena con el primer snapshot. Mientras
/// tanto [estadoCarga] vale `cargando`, y si el stream falla pasa a `error`
/// (se conserva la última caché válida y se puede [reintentar]); ver
/// CargaRemota. Si una escritura falla se avisa con [alFallarEscritura].
class RepositorioCatalogoFirestore extends RepositorioCatalogo
    with CargaRemota {
  RepositorioCatalogoFirestore({
    required this._fuente,
    this.alFallarEscritura,
  }) {
    suscribir();
  }

  final FuenteFirestore _fuente;

  /// Avisa cuando falla una escritura (la vista muestra el aviso).
  final AlFallarEscritura? alFallarEscritura;

  List<Cancion> _canciones = [];
  List<Album> _albumes = [];

  @override
  void suscribir() {
    escuchar(
      _fuente
          .snapshotsColeccion('canciones')
          .map(
            (docs) => [
              for (final d in docs) Cancion.fromMap(d.datos, id: d.id),
            ],
          ),
      _alCambiarCanciones,
    );
    escuchar(
      _fuente
          .snapshotsColeccion('albumes')
          .map(
            (docs) => [for (final d in docs) Album.fromMap(d.datos, id: d.id)],
          ),
      _alCambiarAlbumes,
    );
  }

  @override
  List<Cancion> get canciones => List.unmodifiable(_canciones);

  @override
  List<Album> get albumes => List.unmodifiable(_albumes);

  // Comparación equivalente a .distinct(): si el snapshot no cambió la caché
  // (incluido el snapshot inicial cuando la colección ya estaba vacía), no se
  // notifica.
  void _alCambiarCanciones(List<Cancion> lista) {
    if (listEquals(_canciones, lista)) return;
    _canciones = lista;
    notifyListeners();
  }

  void _alCambiarAlbumes(List<Album> lista) {
    if (listEquals(_albumes, lista)) return;
    _albumes = lista;
    notifyListeners();
  }

  // ---- Escrituras ----
  // Son async por contrato sync: se disparan con unawaited + try/catch, y el
  // cambio se confirma cuando llega el snapshot (que actualiza la caché y
  // notifica). Los ids son los del modelo (determinísticos). Sin red,
  // Firestore las guarda y las sube cuando vuelve: el Future no termina
  // hasta entonces, por eso no se espera.
  @override
  void agregarCanciones(List<Cancion> nuevas) {
    if (nuevas.isEmpty) return;
    unawaited(
      _setDocs(
        'canciones',
        [for (final c in nuevas) (c.id, c.toMap())],
        operacion: nuevas.length == 1
            ? 'publicar la canción'
            : 'publicar las canciones',
      ),
    );
  }

  @override
  void agregarAlbum(Album album) {
    unawaited(
      _setDocs('albumes', [
        (album.id, album.toMap()),
      ], operacion: 'publicar el álbum'),
    );
  }

  // Los documentos son independientes: se escriben en paralelo.
  Future<void> _setDocs(
    String coleccion,
    List<(String, Map<String, dynamic>)> docs, {
    required String operacion,
  }) async {
    try {
      await Future.wait([
        for (final (id, datos) in docs)
          _fuente.setDocumento(coleccion, id, datos),
      ]);
    } catch (e) {
      ultimoError = e;
      debugPrint(
        'RepositorioCatalogoFirestore: falló la escritura en "$coleccion": $e',
      );
      alFallarEscritura?.call(operacion);
    }
  }
}
