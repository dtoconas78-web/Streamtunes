import 'package:flutter/material.dart';

/// Muestra [mensaje] en un SnackBar, reemplazando el que esté visible para
/// que los avisos no se acumulen en cola.
void mostrarAviso(BuildContext context, String mensaje) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(mensaje)));
}
