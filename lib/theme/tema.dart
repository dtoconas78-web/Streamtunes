import 'package:flutter/material.dart';
import 'package:streamtunes_demo/data/repositorio_configuracion.dart';
import 'package:streamtunes_demo/theme/colores.dart';
import 'package:streamtunes_demo/theme/colores_app.dart';

// Radio estándar de las tarjetas y campos.
const BorderRadius radioTarjeta = BorderRadius.all(Radius.circular(12));

// Decoración estándar de los campos de formulario (usada por
// utils/formularios.dart). El color de relleno sale del tema
// (inputDecorationTheme), así sirve en claro y en oscuro.
InputDecoration decoracionCampo(String etiqueta) {
  return InputDecoration(
    labelText: etiqueta,
    filled: true,
    border: const OutlineInputBorder(
      borderRadius: radioTarjeta,
      borderSide: BorderSide.none,
    ),
  );
}

/// Tema oscuro: el de siempre.
final ThemeData temaOscuro = _crearTema(Brightness.dark, ColoresApp.oscuro);

/// Tema claro: misma forma, paleta clara.
final ThemeData temaClaro = _crearTema(Brightness.light, ColoresApp.claro);

// Una sola receta para los dos temas: los estilos repetidos (tarjetas,
// campos de formulario, chips, hojas inferiores) viven acá y no en cada
// pantalla, y solo cambia la paleta.
ThemeData _crearTema(Brightness brillo, ColoresApp c) {
  final base = brillo == Brightness.dark ? ThemeData.dark() : ThemeData.light();
  return base.copyWith(
    extensions: [c],
    scaffoldBackgroundColor: c.fondo,
    canvasColor: c.fondo,
    colorScheme: base.colorScheme.copyWith(
      primary: colorAcento,
      onPrimary: c.sobreAcento,
      secondary: colorAcento,
      onSecondary: c.sobreAcento,
      surface: c.fondo,
      onSurface: c.texto,
      onSurfaceVariant: c.textoSecundario,
      surfaceContainerHighest: c.tarjeta,
    ),
    textTheme: base.textTheme.apply(bodyColor: c.texto, displayColor: c.texto),
    iconTheme: base.iconTheme.copyWith(color: c.texto),
    appBarTheme: AppBarTheme(
      backgroundColor: c.fondo,
      foregroundColor: c.texto,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    // Tarjetas: esquinas de 12, sin sombra (estilo plano).
    cardTheme: CardThemeData(
      color: c.tarjeta,
      elevation: 0,
      shape: const RoundedRectangleBorder(borderRadius: radioTarjeta),
    ),
    // Campos de formulario: misma decoración que decoracionCampo().
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: c.tarjeta,
      border: const OutlineInputBorder(
        borderRadius: radioTarjeta,
        borderSide: BorderSide.none,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: c.tarjeta,
      selectedColor: colorAcento,
      side: BorderSide.none,
      shape: const StadiumBorder(),
    ),
    // Hojas inferiores (elegir rol, cantidad de entradas, etc.).
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.tarjeta,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(color: c.tarjeta),
    dialogTheme: DialogThemeData(backgroundColor: c.tarjeta),
    // Pestaña activa: un naranja suave (el lila por defecto de Material no
    // es de la marca).
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.fondo,
      indicatorColor: colorAcento.withValues(alpha: 0.2),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: c.fondo,
    ),
    dividerTheme: DividerThemeData(color: c.textoSecundario),
  );
}

/// El [ThemeMode] de la preferencia guardada.
ThemeMode modoDeTema(PreferenciaTema tema) => switch (tema) {
  PreferenciaTema.sistema => ThemeMode.system,
  PreferenciaTema.claro => ThemeMode.light,
  PreferenciaTema.oscuro => ThemeMode.dark,
};
