import 'package:flutter/material.dart';
import 'package:streamtunes_demo/inyeccion.dart';
import 'package:streamtunes_demo/navigation/rutas.dart';
import 'package:streamtunes_demo/services/toques_notificaciones.dart';

// Llave del Navigator: permite abrir pantallas desde el mini-player,
// que está por encima del Navigator y no tiene su propio contexto de navegación.
final GlobalKey<NavigatorState> navegadorKey = GlobalKey<NavigatorState>();

// Cierra sesión y limpia el stack: el home de main.dart reacciona solo al
// cambio de authViewModel y muestra la pantalla de acceso.
void cerrarSesion() {
  authViewModel.logout();
  reproductor.detener();
  navegadorKey.currentState?.popUntil((route) => route.isFirst);
}

// Abre el reproductor grande (ruta nombrada: el observador la reconoce igual).
void abrirReproductor() {
  navegadorKey.currentState?.pushNamed(Rutas.reproductor);
}

// --- Toques de notificaciones ---

/// Pantalla a la que lleva cada destino de notificación.
String rutaDeDestino(DestinoAviso destino) => switch (destino) {
  DestinoAviso.entradas => Rutas.entradas,
  DestinoAviso.comprarEntrada => Rutas.comprarEntrada,
  DestinoAviso.ventas => Rutas.ventas,
  DestinoAviso.reproductor => Rutas.reproductor,
};

/// Si el usuario actual puede ver ese destino (cada pantalla es de un rol).
bool puedeAbrirDestino(DestinoAviso destino) => switch (destino) {
  DestinoAviso.entradas ||
  DestinoAviso.comprarEntrada => authViewModel.esOyente,
  DestinoAviso.ventas => authViewModel.esArtista,
  DestinoAviso.reproductor =>
    authViewModel.estaLogueado && reproductor.hayCancion,
};

AtencionToques? _atencionToques;

/// Al tocar una notificación se abre su pantalla (con la app abierta, en
/// segundo plano o cerrada). Se llama una vez desde main, después de
/// inicializar las notificaciones.
Future<void> inicializarToquesNotificaciones() async {
  if (!notificacionesListas || _atencionToques != null) return;
  final atencion = _atencionToques = AtencionToques(
    fuente: fuenteToques,
    sesion: authViewModel,
    puedeAbrir: puedeAbrirDestino,
    // Después del frame: si el toque llegó junto con el login, primero se
    // arma el home del usuario y recién ahí se apila la pantalla.
    abrir: (destino) {
      WidgetsBinding.instance
        ..addPostFrameCallback((_) => _abrirDestino(destino))
        ..scheduleFrame();
    },
  );
  await atencion.iniciar();
}

void _abrirDestino(DestinoAviso destino) {
  final navegador = navegadorKey.currentState;
  if (navegador == null) return;
  if (destino == DestinoAviso.reproductor) {
    // El reproductor se abre con su función (lo reconoce el observador).
    if (!reproductor.pantallaCompletaAbierta) abrirReproductor();
    return;
  }
  // Desde el home, sin apilar la misma pantalla dos veces.
  navegador.pushNamedAndRemoveUntil(rutaDeDestino(destino), (r) => r.isFirst);
}

// Estado de navegación compartido: sabe si hay una ruta apilada encima del
// home (álbum, playlist, perfil...). Sirve para mostrar el mini-reproductor
// por encima de esa ruta (en el builder de main.dart) en vez de solo dentro
// del shell del oyente.
class EstadoNavegacion extends ChangeNotifier {
  bool _hayRutaSuperpuesta = false;
  bool get hayRutaSuperpuesta => _hayRutaSuperpuesta;

  // Hojas inferiores y diálogos abiertos (pueden apilarse).
  int _modalesAbiertos = 0;

  /// Hay una hoja inferior o un diálogo abierto. El mini-reproductor se
  /// oculta: vive fuera del Navigator (o en el shell, debajo de la ruta), así
  /// que quedaría asomando por debajo de la hoja.
  bool get hayModalAbierto => _modalesAbiertos > 0;

  void modalAbierto() {
    _modalesAbiertos++;
    actualizar(forzar: true);
  }

  void modalCerrado() {
    if (_modalesAbiertos == 0) return;
    _modalesAbiertos--;
    actualizar(forzar: true);
  }

  void actualizar({bool forzar = false}) {
    final valor = navegadorKey.currentState?.canPop() ?? false;
    if (valor == _hayRutaSuperpuesta && !forzar) return;
    _hayRutaSuperpuesta = valor;
    // didPush/didPop también se llaman durante el build inicial del Navigator:
    // notificar ahí rompe el build, así que se difiere al próximo frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (hasListeners) notifyListeners();
    });
  }
}

final EstadoNavegacion estadoNavegacion = EstadoNavegacion();

// Avisa al controlador cuando el reproductor grande se abre o se cierra.
//
// Las hojas inferiores y los diálogos no son pantallas: no cambian si el
// reproductor grande está abierto (una hoja abierta desde él no lo cierra),
// solo ocultan el mini-reproductor mientras están.
class ObservadorReproductor extends NavigatorObserver {
  /// Rutas que tapan la pantalla sin reemplazarla: hojas, diálogos y menús
  /// desplegables (todas son PopupRoute). El menú del perfil es una
  /// PopupMenuRoute: antes contaba como pantalla nueva y el mini-reproductor
  /// se pasaba abajo de la barra inferior mientras estaba abierto.
  static bool esModal(Route<dynamic> route) => route is PopupRoute;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (esModal(route)) {
      estadoNavegacion.modalAbierto();
      return;
    }
    reproductor.marcarPantallaCompleta(route.settings.name == '/reproductor');
    estadoNavegacion.actualizar();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (esModal(route)) {
      estadoNavegacion.modalCerrado();
      return;
    }
    reproductor.marcarPantallaCompleta(
      previousRoute?.settings.name == '/reproductor',
    );
    estadoNavegacion.actualizar();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    // Una hoja sacada sin pop (p. ej. popUntil al cerrar sesión).
    if (esModal(route)) {
      estadoNavegacion.modalCerrado();
    } else {
      estadoNavegacion.actualizar();
    }
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    reproductor.marcarPantallaCompleta(
      newRoute?.settings.name == '/reproductor',
    );
    estadoNavegacion.actualizar();
  }
}
