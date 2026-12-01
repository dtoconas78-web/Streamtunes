import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:streamtunes_demo/data/carga_remota.dart';
import 'package:streamtunes_demo/data/repositorio_movimientos.dart';
import 'package:streamtunes_demo/models/movimiento.dart';
import 'package:streamtunes_demo/models/resumen_movimientos.dart';
import 'package:streamtunes_demo/utils/comision.dart';
import 'package:streamtunes_demo/utils/procesador_isolate.dart';
import 'package:streamtunes_demo/utils/reloj.dart';

export 'package:streamtunes_demo/models/resumen_movimientos.dart' show Bancador;

/// Qué movimientos muestra la pantalla de Ventas y donaciones.
enum FiltroMovimiento {
  todos('Todos'),
  ventas('Ventas'),
  donaciones('Donaciones');

  const FiltroMovimiento(this.etiqueta);

  final String etiqueta;

  bool incluye(Movimiento m) => switch (this) {
    FiltroMovimiento.todos => true,
    FiltroMovimiento.ventas => m.tipo == TipoMovimiento.venta,
    FiltroMovimiento.donaciones => m.tipo == TipoMovimiento.donacion,
  };
}

// Ventas y donaciones del artista. Los movimientos viven en el
// [RepositorioMovimientos] inyectado, que es observable: este VM se suscribe
// UNA SOLA VEZ en el constructor y reemite los cambios, así que una compra
// hecha desde otro VM (EntradasViewModel) también se refleja acá sin que los
// VMs se conozcan entre sí.
//
// Los totales no se recalculan en cada redibujo: se calculan UNA vez por
// cambio del repositorio ([resumirMovimientos], una sola pasada). Con muchos
// movimientos (>= [umbralIsolate]) el cálculo va a un isolate aparte para
// no trabar la UI; mientras tanto se sigue mostrando el resumen anterior.
class VentasViewModel extends ChangeNotifier {
  VentasViewModel({
    required this._repositorio,
    this._reloj = const RelojDelSistema(),
  }) {
    _repositorio.addListener(_alCambiar);
    _recalcular();
  }

  final RepositorioMovimientos _repositorio;

  /// Estado de la carga de los datos: la vista muestra cargando, los
  /// datos, o el error con "Reintentar".
  EstadoCarga get estadoCarga => _repositorio.estadoCarga;

  /// Qué falló, en palabras del usuario (null = texto genérico).
  String? get mensajeError => _repositorio.mensajeError;

  /// Vuelve a pedir los datos (botón "Reintentar").
  Future<void> reintentar() => _repositorio.reintentar();
  // Reloj para sellar la fecha de los movimientos económicos (lógica de
  // negocio): en tests se inyecta un RelojFijo para fechas deterministas.
  final Reloj _reloj;

  // Vista de solo lectura: los movimientos se agregan con [registrarVenta] /
  // [registrarDonacion] (o desde otros VMs vía el repo, que notifica).
  List<Movimiento> get movimientos => _repositorio.movimientos;

  /// Los movimientos que pasan [filtro], del más reciente al más viejo
  /// (por fecha: Firestore no los entrega en orden). Con la misma fecha,
  /// primero el último registrado.
  List<Movimiento> movimientosRecientes(FiltroMovimiento filtro) {
    final filtrados = movimientos.where(filtro.incluye).toList();
    final indices = List<int>.generate(filtrados.length, (i) => i)
      ..sort((a, b) {
        final porFecha = filtrados[b].fecha.compareTo(filtrados[a].fecha);
        return porFecha != 0 ? porFecha : b.compareTo(a);
      });
    return List.unmodifiable([for (final i in indices) filtrados[i]]);
  }

  ResumenMovimientos _resumen = ResumenMovimientos.vacio;
  ResumenMovimientos get resumen => _resumen;

  // Sube con cada cambio: un resultado del isolate que llega tarde (porque
  // mientras tanto cambiaron los movimientos) se descarta.
  int _version = 0;
  bool _calculando = false;
  bool _desechado = false;

  /// true mientras el resumen se calcula en un isolate aparte.
  bool get calculando => _calculando;

  double get totalVentas => _resumen.totalVentas;

  double get totalDonaciones => _resumen.totalDonaciones;

  /// Comisión de StreamTunes sobre las ventas de entradas (las donaciones
  /// no tienen).
  double get totalComisiones => _resumen.totalComisiones;

  void _alCambiar() {
    _recalcular();
    notifyListeners();
  }

  void _recalcular() {
    final version = ++_version;
    final movimientos = List<Movimiento>.of(_repositorio.movimientos);
    if (movimientos.length < umbralIsolate) {
      // Pocos datos: crear el isolate costaría más que la cuenta.
      _resumen = resumirMovimientos(movimientos);
      _calculando = false;
      return;
    }
    _calculando = true;
    unawaited(_recalcularEnIsolate(version, movimientos));
  }

  Future<void> _recalcularEnIsolate(
    int version,
    List<Movimiento> movimientos,
  ) async {
    try {
      final resumen = await resumirMovimientosEnIsolate(movimientos);
      if (_desechado || version != _version) return; // vale el último
      _resumen = resumen;
    } catch (e) {
      debugPrint('No se pudo calcular el resumen de movimientos: $e');
      if (_desechado || version != _version) return;
    }
    _calculando = false;
    notifyListeners();
  }

  /// Lo que recibe el artista por entradas: [totalVentas] (lo que pagaron
  /// los fans) menos [totalComisiones].
  double get netoVentas => totalVentas - totalComisiones;

  void registrarVenta(String detalle, double monto) {
    // No se notifica acá: el repo ya notificó y este VM reemite por la
    // suscripción (una sola notificación por movimiento).
    _repositorio.registrar(
      Movimiento(
        tipo: TipoMovimiento.venta,
        detalle: detalle,
        monto: monto,
        comision: comisionDe(monto),
        fecha: _reloj.ahora(),
      ),
    );
  }

  /// Registra una donación. [donante] es el nombre que el fan elige mostrar
  /// ('' = anónima); [artistaId] es quien la recibe.
  void registrarDonacion(
    String detalle,
    double monto, {
    String donante = '',
    String artistaId = '',
  }) {
    _repositorio.registrar(
      Movimiento(
        tipo: TipoMovimiento.donacion,
        detalle: detalle,
        monto: monto,
        fecha: _reloj.ahora(),
        donante: donante.trim(),
        artistaId: artistaId,
      ),
    );
  }

  /// "Quién te banca": donantes agrupados por nombre, de mayor a menor
  /// total. Todas las donaciones anónimas van juntas en una sola fila
  /// (con [Bancador.anonimo] en true).
  List<Bancador> get quienesTeBancan => _resumen.bancadores;

  @override
  void dispose() {
    _desechado = true;
    _repositorio.removeListener(_alCambiar);
    super.dispose();
  }
}
