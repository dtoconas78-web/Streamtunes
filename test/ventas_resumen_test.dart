import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:streamtunes_demo/data/repositorio_movimientos.dart';
import 'package:streamtunes_demo/models/movimiento.dart';
import 'package:streamtunes_demo/utils/procesador_isolate.dart';
import 'package:streamtunes_demo/viewmodels/ventas_viewmodel.dart';

Movimiento _venta(double monto) => Movimiento(
  tipo: TipoMovimiento.venta,
  detalle: 'venta',
  monto: monto,
  comision: monto * 0.3,
  fecha: DateTime(2026, 11, 1),
);

Movimiento _donacion(double monto, String donante) => Movimiento(
  tipo: TipoMovimiento.donacion,
  detalle: 'donación',
  monto: monto,
  donante: donante,
  fecha: DateTime(2026, 11, 1),
);

/// Espera a que el ViewModel termine de calcular en el isolate.
Future<void> _esperarResumen(VentasViewModel vm) async {
  if (!vm.calculando) return;
  final listo = Completer<void>();
  void escuchar() {
    if (!vm.calculando && !listo.isCompleted) listo.complete();
  }

  vm.addListener(escuchar);
  await listo.future.timeout(const Duration(seconds: 10));
  vm.removeListener(escuchar);
}

void main() {
  test('pocos movimientos: el resumen se calcula al momento, sin isolate', () {
    final repo = RepositorioMovimientosMemoria(movimientos: []);
    final vm = VentasViewModel(repositorio: repo);
    var avisos = 0;
    vm.addListener(() => avisos++);

    repo.registrar(_venta(1000));
    repo.registrar(_donacion(500, 'Ana'));

    expect(vm.calculando, isFalse);
    expect(vm.totalVentas, 1000);
    expect(vm.totalComisiones, 300);
    expect(vm.totalDonaciones, 500);
    expect(vm.quienesTeBancan.single.nombre, 'Ana');
    expect(avisos, 2); // un aviso por cambio
    vm.dispose();
  });

  test('muchos movimientos: el resumen se calcula en un isolate', () async {
    final repo = RepositorioMovimientosMemoria(
      movimientos: [
        for (var i = 0; i < umbralIsolate; i++) _venta(100),
        _donacion(50, 'Beto'),
      ],
    );
    final vm = VentasViewModel(repositorio: repo);
    expect(vm.calculando, isTrue);

    await _esperarResumen(vm);

    expect(vm.calculando, isFalse);
    expect(vm.totalVentas, 100.0 * umbralIsolate);
    expect(vm.totalDonaciones, 50);
    expect(vm.quienesTeBancan.single.nombre, 'Beto');
    vm.dispose();
  });

  test('si los movimientos cambian mientras calcula, vale el último', () async {
    final repo = RepositorioMovimientosMemoria(
      movimientos: [for (var i = 0; i < umbralIsolate; i++) _venta(100)],
    );
    final vm = VentasViewModel(repositorio: repo);
    // Llega una venta nueva antes de que termine el primer cálculo.
    repo.registrar(_venta(1000));

    await _esperarResumen(vm);

    expect(vm.totalVentas, 100.0 * umbralIsolate + 1000);
    expect(vm.resumen.cantidadVentas, umbralIsolate + 1);
    vm.dispose();
  });

  test('si se desecha mientras calcula, no avisa después', () async {
    final repo = RepositorioMovimientosMemoria(
      movimientos: [for (var i = 0; i < umbralIsolate; i++) _venta(100)],
    );
    final vm = VentasViewModel(repositorio: repo);
    expect(vm.calculando, isTrue);
    vm.dispose();
    // Si notificara después del dispose, ChangeNotifier lanzaría.
    await Future<void>.delayed(const Duration(milliseconds: 500));
  });
}
