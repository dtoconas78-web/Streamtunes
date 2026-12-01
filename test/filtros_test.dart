import 'package:flutter_test/flutter_test.dart';
import 'package:streamtunes_demo/data/repositorio_catalogo.dart';
import 'package:streamtunes_demo/data/repositorio_movimientos.dart';
import 'package:streamtunes_demo/models/movimiento.dart';
import 'package:streamtunes_demo/viewmodels/catalogo_viewmodel.dart';
import 'package:streamtunes_demo/viewmodels/ventas_viewmodel.dart';

Movimiento _movimiento(TipoMovimiento tipo, String detalle) => Movimiento(
  tipo: tipo,
  detalle: detalle,
  monto: 1000,
  fecha: DateTime(2026, 11, 1),
);

void main() {
  group('VentasViewModel.movimientosRecientes', () {
    final vm = VentasViewModel(
      repositorio: RepositorioMovimientosMemoria(
        movimientos: [
          _movimiento(TipoMovimiento.venta, 'venta 1'),
          _movimiento(TipoMovimiento.donacion, 'donación 1'),
          _movimiento(TipoMovimiento.venta, 'venta 2'),
        ],
      ),
    );

    List<String> detalles(FiltroMovimiento filtro) =>
        vm.movimientosRecientes(filtro).map((m) => m.detalle).toList();

    test('todos, del más reciente al más viejo', () {
      expect(detalles(FiltroMovimiento.todos), [
        'venta 2',
        'donación 1',
        'venta 1',
      ]);
    });

    test('solo ventas o solo donaciones', () {
      expect(detalles(FiltroMovimiento.ventas), ['venta 2', 'venta 1']);
      expect(detalles(FiltroMovimiento.donaciones), ['donación 1']);
    });
  });

  test('VentasViewModel.movimientosRecientes ordena por fecha aunque la '
      'base los entregue desordenados', () {
    Movimiento m(String detalle, int dia, int mes) => Movimiento(
      tipo: TipoMovimiento.donacion,
      detalle: detalle,
      monto: 500,
      fecha: DateTime(2026, mes, dia),
    );
    // El orden en que llegaron de Firestore en el emulador.
    final vm = VentasViewModel(
      repositorio: RepositorioMovimientosMemoria(
        movimientos: [
          m('1 dic', 1, 12),
          m('27 nov', 27, 11),
          m('28 nov (b)', 28, 11),
          m('30 nov', 30, 11),
          m('28 nov (a)', 28, 11),
        ],
      ),
    );
    expect(
      vm.movimientosRecientes(FiltroMovimiento.todos).map((x) => x.detalle),
      ['1 dic', '30 nov', '28 nov (a)', '28 nov (b)', '27 nov'],
    );
  });

  group('CatalogoViewModel.buscar', () {
    final catalogo = CatalogoViewModel(
      repositorio: RepositorioCatalogoMemoria(),
    );

    test('con texto vacío devuelve todo', () {
      expect(catalogo.buscarCanciones('  '), catalogo.canciones);
      expect(catalogo.buscarAlbumes(''), catalogo.albumes);
    });

    test('no distingue mayúsculas', () {
      final titulo = catalogo.canciones.first.titulo;
      final resultado = catalogo.buscarCanciones(titulo.toUpperCase());
      expect(resultado.map((c) => c.titulo), contains(titulo));
    });

    test('sin coincidencias devuelve listas vacías', () {
      expect(catalogo.buscarCanciones('zzz-no-existe'), isEmpty);
      expect(catalogo.buscarAlbumes('zzz-no-existe'), isEmpty);
    });
  });
}
