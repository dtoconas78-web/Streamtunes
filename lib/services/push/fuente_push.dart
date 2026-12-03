import 'package:streamtunes_demo/services/toques_notificaciones.dart';

/// Un mensaje push recibido, sin depender del plugin.
///
/// El servidor lo manda con `notification` (título y cuerpo) y con
/// `data.destino`: el [DestinoAviso] al que lleva el toque. Ver
/// docs/PUSH.md.
class MensajePush {
  const MensajePush({required this.titulo, required this.cuerpo, this.destino});

  /// Arma el mensaje desde lo que entrega FCM. Sin título ni cuerpo queda
  /// vacío (la app no lo muestra).
  factory MensajePush.desde({
    String? titulo,
    String? cuerpo,
    Map<String, dynamic> datos = const {},
  }) => MensajePush(
    titulo: titulo ?? '',
    cuerpo: cuerpo ?? '',
    destino: DestinoAviso.dePayload(datos['destino'] as String?),
  );

  final String titulo;
  final String cuerpo;

  /// A dónde lleva el toque (null = a ningún lado en particular).
  final DestinoAviso? destino;

  bool get vacio => titulo.isEmpty && cuerpo.isEmpty;
}

/// Lo que la app necesita del push (Firebase Cloud Messaging), sin conocer
/// el plugin: así los tests usan un doble.
///
/// También es una [FuenteToques]: los toques de las notificaciones push
/// (app en segundo plano o cerrada, las muestra el sistema) llevan al mismo
/// lugar que los de las locales.
abstract class FuentePush implements FuenteToques {
  /// Registra este dispositivo en FCM y devuelve su FID (Firebase
  /// Installation ID), el destino al que el servidor le manda los push. Null
  /// si FCM no lo pudo dar.
  Future<String?> registrar();

  /// FIDs nuevos: FCM avisa cada vez que registra el dispositivo, y el FID
  /// puede cambiar.
  Stream<String> get fidsNuevos;

  /// Da de baja el dispositivo en FCM: los mensajes a su FID ya no llegan.
  /// El FID es de la instalación y no cambia: el próximo [registrar] lo
  /// vuelve a activar.
  Future<void> darDeBaja();

  /// Mensajes que llegan con la app abierta. En Android el sistema no los
  /// muestra: los tiene que mostrar la app.
  Stream<MensajePush> get mensajesEnPrimerPlano;
}
