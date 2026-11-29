import 'package:flutter/material.dart';

/// Mensaje de error debajo de un campo que no es un TextFormField (selector
/// de archivos, foto, etc.), con el mismo estilo que los errores de Material.
class TextoErrorCampo extends StatelessWidget {
  const TextoErrorCampo(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 12, top: 6),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 12,
          color: Theme.of(context).colorScheme.error,
        ),
      ),
    );
  }
}
