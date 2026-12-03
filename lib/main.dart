import 'dart:async';

import 'package:flutter/material.dart';
import 'package:streamtunes_demo/inyeccion.dart';
import 'package:streamtunes_demo/navigation/navegacion.dart';
import 'package:streamtunes_demo/navigation/rutas.dart';
import 'package:streamtunes_demo/services/firebase_inicial.dart';
import 'package:streamtunes_demo/services/persistencia_local.dart';
import 'package:streamtunes_demo/theme/tema.dart';
import 'package:streamtunes_demo/views/screens/explorar_screen.dart';
import 'package:streamtunes_demo/views/screens/login_screen.dart';
import 'package:streamtunes_demo/views/screens/oyente_shell.dart';
import 'package:streamtunes_demo/views/screens/perfil_artista_screen.dart';
import 'package:streamtunes_demo/views/widgets/avisos_de_guardado.dart';
import 'package:streamtunes_demo/views/widgets/banner_sin_conexion.dart';
import 'package:streamtunes_demo/views/widgets/mini_reproductor.dart';

// Arranque: se inicializa Firebase primero (si está configurado); si no,
// la app arranca en modo demo con el auth simulado (ver services/firebase_inicial.dart).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await inicializarFirebase();
  // Abre el guardado local (SQLite para las playlists y
  // SharedPreferencesAsync para seguidos, "me gusta" y configuración); si
  // falla, la app sigue en memoria (ver services/persistencia_local.dart).
  await inicializarPersistenciaLocal();
  await inicializarConfiguracion();
  // Vuelve a entrar con la sesión de la vez anterior (artista u oyente), si
  // Firebase todavía la tiene. Va antes de todo lo que sigue a la sesión.
  await inicializarSesion();
  // Activa el gestor de ciclo de vida (necesita el binding ya inicializado).
  inicializarCicloVida();
  // Inicializa las notificaciones locales (aviso de reproducción en pausa).
  await inicializarNotificaciones();
  // Cámara/galería y portadas guardadas (ver inyeccion.dart).
  await inicializarFotos();
  // Inicializa workmanager (tareas periódicas en segundo plano, ver
  // services/tareas_segundo_plano_workmanager.dart).
  await inicializarTareasSegundoPlano();
  // Audio real: suena la música, también en segundo plano (ver inyeccion.dart).
  // Va antes de lo que consulta [capacidades] (avisos y recordatorios).
  await inicializarAudio();
  // Push (FCM): registra el dispositivo y muestra los avisos con la app
  // abierta (ver docs/PUSH.md). Va antes de lo que consulta [capacidades].
  await inicializarPush();
  // Aviso al artista cuando recibe una donación (con la app abierta).
  inicializarAvisoDonaciones();
  // Reprograma los recordatorios de conciertos según las entradas y la
  // preferencia (al cambiar de sesión o de celular, ver inyeccion.dart).
  inicializarRecordatorios();
  // Sube las reproducciones contadas a las métricas (ver inyeccion.dart).
  inicializarMetricas();
  runApp(const MiApp());
  // Al tocar una notificación se abre su pantalla; también la que abrió la
  // app estando cerrada (ver navigation/navegacion.dart).
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => unawaited(inicializarToquesNotificaciones()),
  );
}

class MiApp extends StatelessWidget {
  const MiApp({super.key});

  @override
  Widget build(BuildContext context) {
    // El tema (claro, oscuro o el del sistema) se elige en Configuración y
    // se aplica al instante.
    return ListenableBuilder(
      listenable: configuracionViewModel,
      builder: (context, _) => _app(modoDeTema(configuracionViewModel.tema)),
    );
  }

  Widget _app(ThemeMode modo) {
    return MaterialApp(
      navigatorKey: navegadorKey,
      navigatorObservers: [ObservadorReproductor()],
      onGenerateRoute: generarRuta,
      builder: (context, child) {
        return ListenableBuilder(
          listenable: Listenable.merge([
            reproductor,
            authViewModel,
            estadoNavegacion,
            servicioConectividad,
          ]),
          builder: (context, _) {
            final tecladoAbierto = MediaQuery.of(context).viewInsets.bottom > 0;
            final miniVisible =
                reproductor.hayCancion &&
                !reproductor.pantallaCompletaAbierta &&
                !estadoNavegacion.hayModalAbierto &&
                !tecladoAbierto;
            // El oyente ve el mini-reproductor dentro del shell (encima de la
            // barra inferior) cuando está en el home; si hay una ruta apilada
            // (álbum, playlist...) va acá, abajo de todo, por encima de ella.
            // Invitado/artista siempre lo ven abajo de todo.
            final miniAqui =
                miniVisible &&
                (!authViewModel.esOyente ||
                    estadoNavegacion.hayRutaSuperpuesta);
            // Avisa si falla algo que se estaba guardando (publicar,
            // donar...); no dibuja nada propio.
            return AvisosDeGuardado(
              errores: erroresDeGuardado.errores,
              child: Column(
                children: [
                  // Franja no invasiva cuando el dispositivo se queda sin red.
                  BannerSinConexion(servicio: servicioConectividad),
                  Expanded(
                    child: MediaQuery.removePadding(
                      context: context,
                      // Sin red, el banner ya ocupa la barra de estado: la
                      // pantalla no deja ese espacio otra vez.
                      removeTop: !servicioConectividad.estaConectado,
                      removeBottom: miniAqui,
                      child: child!,
                    ),
                  ),
                  if (miniAqui) const MiniReproductor(),
                ],
              ),
            );
          },
        );
      },
      theme: temaClaro,
      darkTheme: temaOscuro,
      themeMode: modo,
      home: ListenableBuilder(
        listenable: authViewModel,
        builder: (context, _) {
          if (!authViewModel.estaLogueado) {
            return const LoginScreen();
          }
          // Invitado: solo puede escuchar.
          if (authViewModel.esInvitado) {
            return const ExplorarScreen();
          }
          if (authViewModel.esArtista) {
            return const PerfilArtistaScreen();
          }
          // Oyente registrado: arranca en Inicio con la barra inferior.
          return const OyenteShell();
        },
      ),
    );
  }
}
