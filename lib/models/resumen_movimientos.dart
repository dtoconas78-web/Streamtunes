import 'package:flutter/foundation.dart';
import 'package:streamtunes_demo/models/movimiento.dart';

/// Un fan que apoya al artista (o todos los anónimos juntos).
class Bancador {
  const Bancador({
    required this.nombre,
    required this.total,
    required this.cantidad,
  });

  /// '' = donaciones anónimas.
  final String nombre;
  final double total;
  final int cantidad;

  bool get anonimo => nombre.isEmpty;

  @override
  bool operator ==(Object other) =>
      other is Bancador &&
      other.nombre == nombre &&
      other.total == total &&
      other.cantidad == cantidad;

  @override
  int get hashCode => Object.hash(nombre, total, cantidad);

  @override
  String toString() => 'Bancador($nombre, $total, $cantidad)';
}

/// Totales de las ventas y donaciones del artista, calculados de una sola
/// pasada por [resumirMovimientos]. Son datos planos: se pueden calcular en
/// un isolate aparte y mandar de vuelta.
@immutable
class ResumenMovimientos {
  const ResumenMovimientos({
    this.cantidadVentas = 0,
    this.cantidadDonaciones = 0,
    this.totalVentas = 0,
    this.totalDonaciones = 0,
    this.totalComisiones = 0,
    this.bancadores = const [],
  });

  static const vacio = ResumenMovimientos();

  final int cantidadVentas;
  final int cantidadDonaciones;

  /// Lo que pagaron los fans por entradas (con la comisión incluida).
  final double totalVentas;
  final double totalDonaciones;

  /// Comisión de StreamTunes sobre las ventas (las donaciones no tienen).
  final double totalComisiones;

  /// "Quién te banca": donantes agrupados por nombre, de mayor a menor
  /// total (los anónimos van juntos en una fila).
  final List<Bancador> bancadores;

  int get cantidad => cantidadVentas + cantidadDonaciones;

  @override
  bool operator ==(Object other) =>
      other is ResumenMovimientos &&
      other.cantidadVentas == cantidadVentas &&
      other.cantidadDonaciones == cantidadDonaciones &&
      other.totalVentas == totalVentas &&
      other.totalDonaciones == totalDonaciones &&
      other.totalComisiones == totalComisiones &&
      listEquals(other.bancadores, bancadores);

  @override
  int get hashCode => Object.hash(
    cantidadVentas,
    cantidadDonaciones,
    totalVentas,
    totalDonaciones,
    totalComisiones,
    Object.hashAll(bancadores),
  );
}

/// Calcula el [ResumenMovimientos] recorriendo los movimientos una sola vez.
/// Es una función pura (no toca estado ni UI): se puede correr en un
/// isolate aparte.
ResumenMovimientos resumirMovimientos(List<Movimiento> movimientos) {
  var cantidadVentas = 0;
  var cantidadDonaciones = 0;
  var totalVentas = 0.0;
  var totalDonaciones = 0.0;
  var totalComisiones = 0.0;
  final porNombre = <String, Bancador>{};
  for (final m in movimientos) {
    switch (m.tipo) {
      case TipoMovimiento.venta:
        cantidadVentas++;
        totalVentas += m.monto;
        totalComisiones += m.comision;
      case TipoMovimiento.donacion:
        cantidadDonaciones++;
        totalDonaciones += m.monto;
        final previo = porNombre[m.donante];
        porNombre[m.donante] = Bancador(
          nombre: m.donante,
          total: (previo?.total ?? 0) + m.monto,
          cantidad: (previo?.cantidad ?? 0) + 1,
        );
    }
  }
  final bancadores = porNombre.values.toList()
    ..sort((a, b) {
      final porTotal = b.total.compareTo(a.total);
      return porTotal != 0 ? porTotal : a.nombre.compareTo(b.nombre);
    });
  return ResumenMovimientos(
    cantidadVentas: cantidadVentas,
    cantidadDonaciones: cantidadDonaciones,
    totalVentas: totalVentas,
    totalDonaciones: totalDonaciones,
    totalComisiones: totalComisiones,
    bancadores: List.unmodifiable(bancadores),
  );
}
