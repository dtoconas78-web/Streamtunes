import 'package:flutter/foundation.dart';
import 'package:streamtunes_demo/data/carga_remota.dart';
import 'package:streamtunes_demo/data/services/datos_ejemplo.dart' as datos;
import 'package:streamtunes_demo/models/artista.dart';

/// Contrato del repositorio de artistas (a quiénes se puede seguir y donar).
///
/// Es observable (ChangeNotifier): con backend, los cambios remotos de la
/// colección `artistas` (snapshots) notifican a los listeners. La
/// implementación de demo es en memoria (semilla: data/services/datos_ejemplo.dart).
abstract class RepositorioArtistas extends ChangeNotifier {
  /// Artistas de solo lectura.
  List<Artista> get todos;

  Artista? porId(String id);

  /// Estado de la carga de los datos. En memoria están siempre listos; los
  /// de Firestore lo sobreescriben (ver CargaRemota).
  EstadoCarga get estadoCarga => EstadoCarga.listo;

  /// Mensaje para el usuario del último error de carga (null = ninguno o
  /// sin detalle). Los de Firestore lo sobreescriben (ver CargaRemota).
  String? get mensajeError => null;

  /// Vuelve a pedir los datos (en memoria no hace falta).
  Future<void> reintentar() async {}
}

/// Implementación en memoria: arranca con los datos de ejemplo.
class RepositorioArtistasMemoria extends RepositorioArtistas {
  RepositorioArtistasMemoria({List<Artista>? artistas})
    : _artistas = List.of(artistas ?? datos.artistas);

  final List<Artista> _artistas;

  @override
  List<Artista> get todos => List.unmodifiable(_artistas);

  @override
  Artista? porId(String id) {
    for (final a in _artistas) {
      if (a.id == id) return a;
    }
    return null;
  }
}
