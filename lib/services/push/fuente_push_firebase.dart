import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:streamtunes_demo/services/push/fuente_push.dart';

/// [FuentePush] sobre Firebase Cloud Messaging, con el registro por FID
/// (`register()` / `onRegistered`), que reemplaza al token de FCM.
///
/// No hace falta un handler de segundo plano: el servidor manda mensajes con
/// `notification` y, con la app en segundo plano o cerrada, el sistema los
/// muestra solo. El toque vuelve por [toques] o [payloadInicial].
///
/// Como FuenteFirestoreFirebase, no toca `FirebaseMessaging.instance` hasta
/// que se usa: en los tests este objeto existe pero no se llama.
class FuentePushFirebase implements FuentePush {
  FirebaseMessaging get _fcm => FirebaseMessaging.instance;

  /// Cuánto se espera a que FCM confirme el registro.
  static const Duration esperaRegistro = Duration(seconds: 30);

  static MensajePush _convertir(RemoteMessage m) => MensajePush.desde(
    titulo: m.notification?.title,
    cuerpo: m.notification?.body,
    datos: m.data,
  );

  /// El payload es el nombre del destino, igual que en las locales.
  static String? _payload(RemoteMessage m) => m.data['destino'] as String?;

  /// El FID llega por [FirebaseMessaging.onRegistered] cuando termina el
  /// registro: se escucha antes de pedirlo para no perderlo.
  @override
  Future<String?> registrar() async {
    final fid = _fcm.onRegistered.first;
    await _fcm.register();
    try {
      return await fid.timeout(esperaRegistro);
    } on TimeoutException {
      debugPrint('FCM no confirmó el registro en $esperaRegistro');
      return null;
    }
  }

  @override
  Stream<String> get fidsNuevos => _fcm.onRegistered;

  @override
  Future<void> darDeBaja() => _fcm.unregister();

  @override
  Stream<MensajePush> get mensajesEnPrimerPlano =>
      FirebaseMessaging.onMessage.map(_convertir);

  @override
  Stream<String> get toques => FirebaseMessaging.onMessageOpenedApp
      .map(_payload)
      .where((p) => p != null)
      .cast<String>();

  @override
  Future<String?> payloadInicial() async {
    final mensaje = await _fcm.getInitialMessage();
    return mensaje == null ? null : _payload(mensaje);
  }
}
