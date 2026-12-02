import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

// `flutter test` corre testExecutable antes de cada archivo de test/.
//
// Muchas pruebas simulan fallas a propósito (sin red, permiso denegado,
// datos ilegibles) y la app las registra con debugPrint. Esos mensajes son
// esperables y ensuciaban la salida aunque todo pasara. Acá se guardan y solo
// se muestran si la prueba falla, que es cuando sirven para entender qué
// pasó.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  _BindingDePruebas();
  await testMain();
}

/// El binding de pruebas de siempre, con otro debugPrint.
///
/// No alcanza con asignar `debugPrint`: el binding lo fija al crearse y,
/// al terminar cada testWidgets, verifica que siga siendo
/// [debugPrintOverride].
class _BindingDePruebas extends AutomatedTestWidgetsFlutterBinding {
  @override
  DebugPrintCallback get debugPrintOverride => _mostrarSoloSiFalla;
}

void _mostrarSoloSiFalla(String? mensaje, {int? wrapWidth}) {
  if (mensaje == null) return;
  try {
    printOnFailure(mensaje);
  } on StateError {
    // Fuera de una prueba (no hay a cuál asociarlo): se muestra.
    debugPrintSynchronously(mensaje, wrapWidth: wrapWidth);
  }
}
