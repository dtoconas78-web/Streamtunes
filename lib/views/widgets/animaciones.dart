import 'package:flutter/material.dart';

// Animaciones implícitas de la app: el widget recibe el valor nuevo y Flutter
// anima solo desde el valor anterior, sin AnimationController. Las vistas
// usan estos widgets para que todas las transiciones se sientan iguales.

/// Duración de las transiciones: entre 200 y 400 ms (menos se siente brusco,
/// más se siente lento).
const Duration duracionAnimacion = Duration(milliseconds: 300);

/// Curva de las transiciones: arranca y frena suave.
const Curve curvaAnimacion = Curves.easeInOut;

/// Un ícono que cambia por otro (corazón lleno/vacío, play/pausa) con una
/// pequeña transición de escala en vez de saltar.
///
/// AnimatedSwitcher anima cada vez que cambia su child; la [ValueKey] del
/// ícono es lo que le dice que el child es otro.
class IconoAnimado extends StatelessWidget {
  const IconoAnimado(this.icono, {super.key, this.color, this.size});

  final IconData icono;
  final Color? color;
  final double? size;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: duracionAnimacion,
      switchInCurve: curvaAnimacion,
      switchOutCurve: curvaAnimacion,
      transitionBuilder: (child, animacion) =>
          ScaleTransition(scale: animacion, child: child),
      child: Icon(icono, key: ValueKey(icono), color: color, size: size),
    );
  }
}

/// Un número que cambia (p. ej. reproducciones en vivo): el valor nuevo entra
/// desde abajo mientras el viejo se desvanece. Cada valor tiene su
/// [ValueKey], así cada cambio dispara la transición.
class NumeroAnimado extends StatelessWidget {
  const NumeroAnimado({
    super.key,
    required this.valor,
    required this.texto,
    this.style,
  });

  /// El valor que identifica al número (su Key).
  final int valor;

  /// Cómo se muestra (ya formateado, p. ej. "1.007").
  final String texto;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: duracionAnimacion,
      switchInCurve: curvaAnimacion,
      switchOutCurve: curvaAnimacion,
      transitionBuilder: (child, animacion) => FadeTransition(
        opacity: animacion,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.3),
            end: Offset.zero,
          ).animate(animacion),
          child: child,
        ),
      ),
      // Los dos números se apilan a la izquierda durante la transición.
      layoutBuilder: (actual, anteriores) => Stack(
        alignment: Alignment.centerLeft,
        children: [...anteriores, ?actual],
      ),
      child: Text(texto, key: ValueKey(valor), style: style),
    );
  }
}

/// Barra de progreso que avanza suave hasta [valor] en vez de a saltos.
///
/// TweenAnimationBuilder anima cualquier valor: cuando cambia [valor], el
/// tween va desde donde estaba la barra hasta el valor nuevo, y el builder
/// la redibuja en cada frame.
class BarraProgresoAnimada extends StatelessWidget {
  const BarraProgresoAnimada({
    super.key,
    required this.valor,
    this.minHeight,
    this.color,
    this.backgroundColor,
    this.duracion = duracionAnimacion,
  });

  /// Entre 0 y 1.
  final double valor;
  final double? minHeight;
  final Color? color;
  final Color? backgroundColor;
  final Duration duracion;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: valor.clamp(0.0, 1.0)),
      duration: duracion,
      curve: curvaAnimacion,
      builder: (context, actual, _) => LinearProgressIndicator(
        value: actual,
        minHeight: minHeight,
        color: color,
        backgroundColor: backgroundColor,
      ),
    );
  }
}
