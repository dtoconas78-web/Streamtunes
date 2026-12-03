import 'package:flutter/material.dart';
import 'package:streamtunes_demo/theme/colores.dart';

/// Colores de la app por FUNCIÓN, que cambian con el tema (claro u oscuro).
/// Las pantallas los leen con `context.colores` en vez de usar colores
/// fijos: así un mismo widget se ve bien en los dos temas.
///
/// Los colores que son iguales en los dos temas (el acento, la insignia de
/// verificado, la paleta de portadas) siguen en colores.dart.
@immutable
class ColoresApp extends ThemeExtension<ColoresApp> {
  const ColoresApp({
    required this.fondo,
    required this.tarjeta,
    required this.texto,
    required this.textoSecundario,
    required this.acentoTexto,
    required this.sobreAcento,
  });

  /// Fondo de las pantallas.
  final Color fondo;

  /// Tarjetas, campos, chips, hojas inferiores y menús.
  final Color tarjeta;

  /// Texto principal.
  final Color texto;

  /// Texto de apoyo (subtítulos, fechas, ayudas).
  final Color textoSecundario;

  /// Acento para TEXTO chico (precios, enlaces). En el tema claro es más
  /// oscuro que [colorAcento]: el naranja de siempre sobre blanco no llega
  /// al contraste mínimo para leer texto chico.
  final Color acentoTexto;

  /// Texto e íconos sobre el acento (botones naranjas). Negro en los dos.
  final Color sobreAcento;

  static const ColoresApp oscuro = ColoresApp(
    fondo: colorFondo,
    tarjeta: colorTarjeta,
    texto: Colors.white,
    textoSecundario: Color(0xFF9E9E9E),
    acentoTexto: colorAcento,
    sobreAcento: Colors.black,
  );

  static const ColoresApp claro = ColoresApp(
    fondo: Colors.white,
    tarjeta: Color(0xFFF2F2F2),
    texto: Color(0xFF1C1C1C),
    textoSecundario: Color(0xFF616161),
    acentoTexto: Color(0xFFC43E00),
    sobreAcento: Colors.black,
  );

  @override
  ColoresApp copyWith({
    Color? fondo,
    Color? tarjeta,
    Color? texto,
    Color? textoSecundario,
    Color? acentoTexto,
    Color? sobreAcento,
  }) => ColoresApp(
    fondo: fondo ?? this.fondo,
    tarjeta: tarjeta ?? this.tarjeta,
    texto: texto ?? this.texto,
    textoSecundario: textoSecundario ?? this.textoSecundario,
    acentoTexto: acentoTexto ?? this.acentoTexto,
    sobreAcento: sobreAcento ?? this.sobreAcento,
  );

  @override
  ColoresApp lerp(ColoresApp? other, double t) {
    if (other == null) return this;
    return ColoresApp(
      fondo: Color.lerp(fondo, other.fondo, t)!,
      tarjeta: Color.lerp(tarjeta, other.tarjeta, t)!,
      texto: Color.lerp(texto, other.texto, t)!,
      textoSecundario: Color.lerp(textoSecundario, other.textoSecundario, t)!,
      acentoTexto: Color.lerp(acentoTexto, other.acentoTexto, t)!,
      sobreAcento: Color.lerp(sobreAcento, other.sobreAcento, t)!,
    );
  }
}

extension ColoresDelTema on BuildContext {
  /// Los colores del tema actual. Fuera de un tema de la app (algún test
  /// con un MaterialApp pelado) usa los del oscuro, como antes.
  ColoresApp get colores =>
      Theme.of(this).extension<ColoresApp>() ?? ColoresApp.oscuro;
}
