import 'package:firebase_core/firebase_core.dart';

/// Traduce un error de la base (FirebaseException con su código) a un
/// mensaje para el usuario. Así el ViewModel y la vista no dependen de
/// Firebase: reciben un texto. Devuelve null si no hay nada más preciso que
/// decir (la vista usa su texto genérico).
String? mensajeParaError(Object? error) {
  if (error is! FirebaseException) return null;
  return mensajeParaCodigo(error.code);
}

/// Mensaje según el código de Firestore (null = usar el genérico).
String? mensajeParaCodigo(String codigo) => switch (codigo) {
  // Reglas de seguridad: no tiene permiso (o las reglas vencieron).
  'permission-denied' =>
    'No tenés permiso para ver estos datos. Probá volver a iniciar sesión.',
  'unauthenticated' => 'Tu sesión venció. Volvé a iniciar sesión.',
  // Sin servidor: con la copia local se ve lo último que se leyó.
  'unavailable' ||
  'deadline-exceeded' => 'No hay conexión con el servidor. Revisá tu conexión.',
  'resource-exhausted' =>
    'El servicio está saturado en este momento. Probá en un rato.',
  'not-found' => 'Los datos que buscás ya no existen.',
  _ => null,
};
