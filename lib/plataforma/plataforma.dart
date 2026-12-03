// Capacidades y políticas de la app: un único módulo liviano (sin
// dependencias externas ni canales nativos) que concentra dos preguntas
// distintas: QUÉ está implementado (Capacidades) y QUÉ se le explica al
// usuario (Politicas).

import 'package:flutter/foundation.dart';
import 'package:streamtunes_demo/utils/comision.dart';

/// Disponibilidad objetiva de funcionalidades IMPLEMENTADAS en la aplicación.
///
/// Ojo: esto NO es el permiso que el usuario le concede al sistema operativo
/// (p. ej. POST_NOTIFICATIONS en Android). Son conceptos distintos: la
/// capacidad dice si la app tiene el mecanismo funcionando; el permiso es la
/// autorización del SO, que se pide al activar las notificaciones.
///
/// Por defecto todo es false: lib/inyeccion.dart las activa solo si en
/// main() se inicializaron de verdad el plugin de notificaciones y
/// workmanager (mismo criterio que `firebaseInicializado`). En los tests
/// main() no corre, así que quedan en false.
class Capacidades {
  const Capacidades({
    this.notificacionesDisponibles = false,
    this.notificacionesProgramadas = false,
    this.tareasSegundoPlano = false,
    this.camara = false,
    this.audioEnSegundoPlano = false,
    this.notificacionesPush = false,
  });

  // --- Reglas por plataforma ---
  // Se consultan al arrancar (lib/inyeccion.dart) para decidir qué plugin se
  // inicializa. Usan defaultTargetPlatform y kIsWeb, que existen en todas
  // las plataformas (Platform.isX de dart:io rompe la web). En los tests se
  // simula la plataforma con debugDefaultTargetPlatformOverride.

  /// La plataforma tiene cámara y galería del sistema (image_picker).
  ///
  /// Simplificación: se decide por plataforma. Una tablet sin cámara cae en
  /// el aviso de foto fallida; la respuesta exacta sería preguntarle al
  /// plugin (asíncrona).
  static bool get plataformaConCamara => _esCelular;

  /// La plataforma permite que la música siga sonando con la app en segundo
  /// plano, con notificación y controles (audio_service).
  static bool get plataformaConAudioEnSegundoPlano => _esCelular;

  /// La plataforma recibe push (Firebase Cloud Messaging). Por ahora solo
  /// Android: en iOS falta la clave APNs y el plugin de notificaciones
  /// locales no está configurado (ver docs/PUSH.md, fase 4).
  static bool get plataformaConPush =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static bool get _esCelular =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Hay mecanismo de notificaciones locales (plugin inicializado): habilita
  /// el switch de Configuración.
  final bool notificacionesDisponibles;

  /// Se pueden programar recordatorios (p. ej. del concierto de una entrada
  /// comprada).
  final bool notificacionesProgramadas;

  /// Hay tareas periódicas en segundo plano (workmanager inicializado).
  final bool tareasSegundoPlano;

  /// Se pueden sacar o elegir fotos (cámara/galería: Android e iOS).
  final bool camara;

  /// La música sigue sonando en segundo plano (servicio de audio
  /// inicializado). Sin esto, el reproductor se pausa al salir de la app.
  final bool audioEnSegundoPlano;

  /// Llegan notificaciones push (FCM inicializado). Sin esto, las
  /// donaciones solo se avisan con la app abierta y los conciertos nuevos
  /// con la verificación periódica de workmanager.
  final bool notificacionesPush;
}

/// Mensajes explicativos destinados al usuario (políticas de la app): textos
/// que dicen por qué algo no está disponible o qué significa una opción.
class Politicas {
  const Politicas();

  /// Aviso mostrado en la configuración cuando las notificaciones todavía no
  /// tienen un mecanismo implementado detrás.
  String get avisoNotificacionesNoDisponibles =>
      'Las notificaciones todavía no están disponibles en esta versión';

  /// Aviso mostrado en la configuración cuando el usuario rechazó el
  /// permiso de notificaciones del sistema.
  String get avisoPermisoNotificacionesDenegado =>
      'Sin permiso de notificaciones: activalo en los ajustes del celular';

  /// Explicación de la comisión para el artista (al publicar un concierto y
  /// en Ventas y donaciones).
  String get textoComisionArtista =>
      'StreamTunes se queda con el $porcentajeComision de cada entrada vendida; '
      'el resto es para vos. Las donaciones te llegan completas.';

  /// Explicación para el fan al comprar: paga el precio publicado.
  String get textoComisionFan =>
      'Pagás el precio publicado, sin cargos extra. De cada entrada, '
      'StreamTunes se queda con el $porcentajeComision para mantener la app '
      'gratis y sin publicidad.';

  /// Aviso cuando la cámara/galería no está disponible (escritorio, web).
  String get avisoCamaraNoDisponible =>
      'Las fotos solo se pueden cargar desde el celular';

  /// Mensaje cuando no se pudo obtener la foto (p. ej. sin permiso).
  String get avisoFotoFallida =>
      'No se pudo cargar la foto. Revisá los permisos de cámara y fotos '
      'en los ajustes del celular.';

  /// Aviso mostrado en el banner global cuando el dispositivo no tiene
  /// conexión a internet.
  String get avisoSinConexion =>
      'Sin conexión: algunas funciones necesitan internet';

  /// Cuando los datos de una pantalla no se pudieron cargar y no hay nada
  /// para mostrar.
  String get avisoErrorCarga => 'No se pudieron cargar los datos';

  /// Cuando falló la actualización pero se siguen viendo los últimos datos.
  String get avisoErrorActualizacion =>
      'No se pudo actualizar: estás viendo los últimos datos';

  /// Cuando falló algo que se estaba guardando ([operacion], p. ej.
  /// "publicar la canción").
  String avisoErrorGuardado(String operacion) =>
      'No se pudo $operacion. Probá de nuevo.';

  /// Cuando la compra falló (sin red, permisos): no se hizo.
  String get avisoCompraFallida =>
      'No se pudo hacer la compra. Revisá tu conexión y probá de nuevo.';

  /// Cuando la compra tardó demasiado en confirmarse: puede haberse hecho
  /// igual, así que no se dice que falló.
  String get avisoCompraSinConfirmar =>
      'No pudimos confirmar la compra. Revisá "Mis entradas" en unos minutos '
      'antes de volver a comprar.';
}
