import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:streamtunes_demo/data/fuente_firestore.dart';

/// Colección con los dispositivos que reciben push. Ver docs/PUSH.md.
const String coleccionDispositivos = 'dispositivos';

/// Un dispositivo que recibe push: a quién pertenece y, si es artista, de
/// qué artista (las donaciones se buscan por `artistaId`, que no siempre es
/// el uid).
class Dispositivo {
  const Dispositivo({
    required this.fid,
    required this.uid,
    this.artistaId,
    required this.plataforma,
  });

  /// FID (Firebase Installation ID): el destino de los push.
  final String fid;
  final String uid;
  final String? artistaId;
  final String plataforma;

  @override
  bool operator ==(Object other) =>
      other is Dispositivo &&
      other.fid == fid &&
      other.uid == uid &&
      other.artistaId == artistaId &&
      other.plataforma == plataforma;

  @override
  int get hashCode => Object.hash(fid, uid, artistaId, plataforma);
}

/// Dónde se guardan los dispositivos que reciben push.
abstract class RepositorioDispositivos {
  Future<void> guardar(Dispositivo dispositivo, DateTime ahora);

  Future<void> borrar(String fid);
}

/// En Firestore: un documento por FID (`dispositivos/{fid}`), así el
/// mismo celular no se duplica. Las reglas solo dejan leerlo y escribirlo
/// a su dueño (firestore.rules).
class RepositorioDispositivosFirestore implements RepositorioDispositivos {
  RepositorioDispositivosFirestore({required this._fuente});

  final FuenteFirestore _fuente;

  @override
  Future<void> guardar(Dispositivo dispositivo, DateTime ahora) {
    return _fuente.setDocumento(coleccionDispositivos, dispositivo.fid, {
      'uid': dispositivo.uid,
      'artistaId': dispositivo.artistaId,
      'plataforma': dispositivo.plataforma,
      'actualizado': Timestamp.fromDate(ahora),
    });
  }

  @override
  Future<void> borrar(String fid) {
    final fuente = _fuente;
    if (fuente is! BorradorFirestore) {
      throw UnsupportedError('La fuente de Firestore no sabe borrar');
    }
    return (fuente as BorradorFirestore).borrarDocumento(
      coleccionDispositivos,
      fid,
    );
  }
}
