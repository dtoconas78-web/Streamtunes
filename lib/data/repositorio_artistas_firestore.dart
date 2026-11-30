import 'package:flutter/foundation.dart';
import 'package:streamtunes_demo/data/carga_remota.dart';
import 'package:streamtunes_demo/data/fuente_firestore.dart';
import 'package:streamtunes_demo/data/repositorio_artistas.dart';
import 'package:streamtunes_demo/models/artista.dart';

/// Artistas en Cloud Firestore (colección `artistas`) con snapshots en tiempo
/// real. Contrato de solo lectura: los cambios entran por el stream.
///
/// Igual que en el catálogo: la caché arranca vacía y se llena con el primer
/// snapshot ([estadoCarga]: cargando, listo o error, ver CargaRemota); ante
/// error del stream se conserva la última caché válida y se puede
/// [reintentar]; la lectura pública (modo invitado) funciona sin cuenta.
class RepositorioArtistasFirestore extends RepositorioArtistas
    with CargaRemota {
  RepositorioArtistasFirestore({required this._fuente}) {
    suscribir();
  }

  final FuenteFirestore _fuente;

  List<Artista> _artistas = [];

  @override
  void suscribir() {
    escuchar(
      _fuente
          .snapshotsColeccion('artistas')
          .map(
            (docs) => [
              for (final d in docs) Artista.fromMap(d.datos, id: d.id),
            ],
          ),
      _alCambiar,
    );
  }

  @override
  List<Artista> get todos => List.unmodifiable(_artistas);

  @override
  Artista? porId(String id) {
    for (final a in _artistas) {
      if (a.id == id) return a;
    }
    return null;
  }

  // Comparación equivalente a .distinct(): si el snapshot no cambió la caché,
  // no se notifica.
  void _alCambiar(List<Artista> lista) {
    if (listEquals(_artistas, lista)) return;
    _artistas = lista;
    notifyListeners();
  }
}
