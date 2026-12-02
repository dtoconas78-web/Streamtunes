import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:streamtunes_demo/models/concierto.dart';
import 'package:streamtunes_demo/services/push/fuente_push.dart';
import 'package:streamtunes_demo/services/servicio_recordatorios.dart';
import 'package:streamtunes_demo/services/toques_notificaciones.dart';
import 'package:streamtunes_demo/utils/formatos.dart';
import 'package:streamtunes_demo/utils/reloj.dart';
import 'package:timezone/timezone.dart' as tz;

/// Servicio de notificaciones locales de la app.
///
/// Caso fijo: avisar con una notificación fija que la reproducción quedó en
/// pausa porque la app se fue a segundo plano (así se ve desde la bandeja de
/// notificaciones). La interfaz existe para poder inyectar un falso en los
/// tests sin tocar el plugin real.
///
/// Las notificaciones que el usuario activa en Configuración (permiso,
/// recordatorios de conciertos y novedades) están en el contrato
/// [ServicioRecordatorios], que la implementación real también cumple.
abstract class ServicioNotificaciones {
  /// Inicializa el plugin (hay que llamarlo una vez al arrancar la app).
  Future<void> inicializar();

  /// Muestra la notificación fija de "reproduciendo en pausa".
  Future<void> mostrarReproduccionEnPausa(String tituloCancion);

  /// Oculta la notificación de reproducción.
  Future<void> ocultarReproduccion();
}

/// Implementación real con flutter_local_notifications (Android).
///
/// Cada notificación lleva un payload ([DestinoAviso]) y los toques se
/// convierten en un Stream ([toques]); quien lo escucha decide a dónde ir.
class ServicioNotificacionesLocal
    implements ServicioNotificaciones, ServicioRecordatorios, FuenteToques {
  ServicioNotificacionesLocal({
    FlutterLocalNotificationsPlugin? plugin,
    this._reloj = const RelojDelSistema(),
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  // "Ahora" para decidir si el recordatorio ya pasó (inyectable en tests).
  final Reloj _reloj;

  static const int _idReproduccion = 1;
  static const int _idNovedades = 2;
  // Donaciones: ids rotativos 3..99 para que varias seguidas no se pisen.
  static const int _idDonacionBase = 3;
  int _contadorDonaciones = 0;
  // Push con la app abierta: ids rotativos 100..999 (los recordatorios usan
  // desde 1000).
  static const int _idPushBase = 100;
  int _contadorPush = 0;
  static const String _canalId = 'reproduccion_segundo_plano';
  bool _inicializado = false;

  // Del callback del plugin al Stream (broadcast: lo escucha la app).
  final StreamController<String> _toques = StreamController<String>.broadcast();

  @override
  Stream<String> get toques => _toques.stream;

  /// Si la app estaba cerrada y la abrió una notificación, su payload.
  @override
  Future<String?> payloadInicial() async {
    await inicializar();
    final detalles = await _plugin.getNotificationAppLaunchDetails();
    if (!(detalles?.didNotificationLaunchApp ?? false)) return null;
    return detalles!.notificationResponse?.payload;
  }

  static const AndroidNotificationDetails
  _canalRecordatorios = AndroidNotificationDetails(
    'recordatorios_conciertos',
    'Recordatorios de conciertos',
    channelDescription:
        'Aviso el día anterior a un concierto para el que compraste entrada',
    importance: Importance.high,
    priority: Priority.high,
  );

  static const AndroidNotificationDetails _canalNovedades =
      AndroidNotificationDetails(
        'novedades_conciertos',
        'Nuevos conciertos',
        channelDescription: 'Aviso cuando se publican conciertos nuevos',
      );

  static const AndroidNotificationDetails _canalDonaciones =
      AndroidNotificationDetails(
        'donaciones_recibidas',
        'Donaciones recibidas',
        channelDescription: 'Aviso al artista cuando un fan le dona',
        importance: Importance.high,
        priority: Priority.high,
      );

  /// Canal por defecto de los push que no dicen otro (meta-data
  /// `default_notification_channel_id` en AndroidManifest.xml).
  static const String canalAvisosPush = 'avisos_push';

  static const AndroidNotificationDetails _canalPush =
      AndroidNotificationDetails(
        canalAvisosPush,
        'Avisos de StreamTunes',
        channelDescription: 'Avisos que manda StreamTunes',
        importance: Importance.high,
        priority: Priority.high,
      );

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> inicializar() async {
    if (_inicializado) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      // El usuario tocó una notificación con la app abierta o en segundo
      // plano (si la abrió estando cerrada, ver [payloadInicial]).
      onDidReceiveNotificationResponse: (respuesta) {
        final payload = respuesta.payload;
        if (payload != null) _toques.add(payload);
      },
    );
    _inicializado = true;
  }

  @override
  Future<void> mostrarReproduccionEnPausa(String tituloCancion) async {
    await inicializar();
    await _plugin.show(
      id: _idReproduccion,
      title: 'StreamTunes',
      body: 'En pausa: $tituloCancion',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _canalId,
          'Reproducción en segundo plano',
          channelDescription: 'Aviso de que la música quedó pausada al mandar la app a segundo plano',
          ongoing: true,
          autoCancel: false,
        ),
      ),
      payload: DestinoAviso.reproductor.payload,
    );
  }

  @override
  Future<void> ocultarReproduccion() => _plugin.cancel(id: _idReproduccion);

  // ---- ServicioRecordatorios ----

  /// En Android 13+ muestra el diálogo del sistema; en versiones anteriores
  /// el permiso se concede al instalar y se informa si están habilitadas.
  @override
  Future<bool> solicitarPermisos() async {
    await inicializar();
    final android = _android;
    if (android == null) return false; // plataforma sin soporte
    final concedido = await android.requestNotificationsPermission();
    return concedido ?? await android.areNotificationsEnabled() ?? false;
  }

  /// Usa el modo INEXACTO (inexactAllowWhileIdle): para un recordatorio del
  /// día anterior alcanza, y no hace falta el permiso SCHEDULE_EXACT_ALARM.
  /// La fecha se pasa como instante UTC (TZDateTime.from), así no hace falta
  /// conocer la zona horaria del dispositivo.
  @override
  Future<void> programarRecordatorioConcierto(Concierto concierto) async {
    final momento = momentoRecordatorio(concierto.fecha, _reloj.ahora());
    if (momento == null) return;
    await inicializar();
    await _plugin.zonedSchedule(
      id: idRecordatorio(concierto),
      title: 'Mañana: ${concierto.nombre}',
      body: 'Tenés entrada para ${concierto.lugar}',
      scheduledDate: tz.TZDateTime.from(momento, tz.UTC),
      notificationDetails: const NotificationDetails(
        android: _canalRecordatorios,
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: DestinoAviso.entradas.payload,
    );
    debugPrint('Recordatorio programado para "${concierto.nombre}": $momento');
  }

  @override
  Future<void> cancelarRecordatorios() async {
    await inicializar();
    await _plugin.cancelAllPendingNotifications();
  }

  @override
  Future<void> mostrarNuevosConciertos(List<String> nombres) async {
    if (nombres.isEmpty) return;
    await inicializar();
    await _plugin.show(
      id: _idNovedades,
      title: nombres.length == 1
          ? 'Nuevo concierto'
          : '${nombres.length} conciertos nuevos',
      body: nombres.join(', '),
      notificationDetails: const NotificationDetails(android: _canalNovedades),
      payload: DestinoAviso.comprarEntrada.payload,
    );
  }

  @override
  Future<void> mostrarDonacionRecibida({
    required double monto,
    required String donante,
  }) async {
    await inicializar();
    final texto = textoDonacionRecibida(formatearPrecio(monto), donante);
    await _plugin.show(
      id: _idDonacionBase + (_contadorDonaciones++ % 97),
      title: texto.titulo,
      body: texto.cuerpo,
      notificationDetails: const NotificationDetails(android: _canalDonaciones),
      payload: DestinoAviso.ventas.payload,
    );
  }

  // ---- Push (Firebase Cloud Messaging) ----

  /// Crea los canales a los que el servidor manda push. Con la app cerrada
  /// el sistema muestra el push en el canal que diga el mensaje, y ese canal
  /// tiene que existir: si no, Android usa uno genérico.
  Future<void> crearCanalesPush() async {
    await inicializar();
    final android = _android;
    if (android == null) return;
    for (final canal in const [_canalPush, _canalDonaciones, _canalNovedades]) {
      await android.createNotificationChannel(
        AndroidNotificationChannel(
          canal.channelId,
          canal.channelName,
          description: canal.channelDescription,
          importance: canal.importance,
        ),
      );
    }
  }

  /// Muestra un push que llegó con la app abierta (en Android el sistema no
  /// lo muestra). Va al canal de su tipo y el toque lleva a su destino.
  Future<void> mostrarAvisoPush(MensajePush mensaje) async {
    await inicializar();
    final canal = switch (mensaje.destino) {
      DestinoAviso.ventas => _canalDonaciones,
      DestinoAviso.comprarEntrada => _canalNovedades,
      _ => _canalPush,
    };
    await _plugin.show(
      id: _idPushBase + (_contadorPush++ % 900),
      title: mensaje.titulo,
      body: mensaje.cuerpo,
      notificationDetails: NotificationDetails(android: canal),
      payload: mensaje.destino?.payload,
    );
  }
}
