import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:streamtunes_demo/data/carga_remota.dart';
import 'package:streamtunes_demo/data/repositorio_entradas.dart';
import 'package:streamtunes_demo/data/repositorio_movimientos.dart';
import 'package:streamtunes_demo/models/concierto.dart';
import 'package:streamtunes_demo/models/entrada.dart';
import 'package:streamtunes_demo/models/movimiento.dart';
import 'package:streamtunes_demo/services/servicio_recordatorios.dart';
import 'package:streamtunes_demo/utils/comision.dart';
import 'package:streamtunes_demo/utils/reloj.dart';

// Entradas del oyente y conciertos disponibles. Los datos viven en los
// repositorios inyectados; al comprar, el movimiento económico se registra
// en el repositorio de movimientos (que es observable), así que VentasViewModel
// se entera sin que estos dos VMs se conozcan.
//
// Reactividad (Bloque B): este VM se suscribe UNA SOLA VEZ al repositorio de
// entradas y reemite sus cambios, así los snapshots de Firestore (o las altas
// en memoria) llegan a la UI sin notificaciones manuales duplicadas.
//
// Compra: `comprar` (sync) es el flujo completo en memoria. `comprarAsync`
// elige el flujo según la CAPACIDAD declarada por el contrato
// (`soportaCompraAtomica`), nunca según la clase concreta del repositorio:
// - false (memoria): delega en `comprar` (descuenta stock + entrada + movimiento).
// - true (Firestore): una única `descontarDisponiblesAsync` transaccional que
//   descuenta stock y crea entrada y movimiento juntos, asociados al uid.
/// Qué pasó con una compra.
enum ResultadoCompra {
  /// Se compró.
  exitosa,

  /// No se puede comprar: sin stock, cantidad inválida o sin sesión.
  rechazada,

  /// Tardó demasiado en confirmarse: puede haberse hecho igual.
  sinConfirmar,

  /// Falló (sin red, permisos): no se hizo.
  error,
}

class EntradasViewModel extends ChangeNotifier {
  EntradasViewModel({
    required this._repositorioEntradas,
    required this._repositorioMovimientos,
    this._reloj = const RelojDelSistema(),
    this.uidActual,
    this._recordatorios,
    this._recordatoriosActivos,
  }) {
    _repositorioEntradas.addListener(notifyListeners);
  }

  final RepositorioEntradas _repositorioEntradas;
  final RepositorioMovimientos _repositorioMovimientos;

  /// Estado de la carga de los datos: la vista muestra cargando, los
  /// datos, o el error con "Reintentar".
  EstadoCarga get estadoCarga => _repositorioEntradas.estadoCarga;

  /// Qué falló, en palabras del usuario (null = texto genérico).
  String? get mensajeError => _repositorioEntradas.mensajeError;

  /// Vuelve a pedir los datos (botón "Reintentar").
  Future<void> reintentar() => _repositorioEntradas.reintentar();
  // Reloj para sellar la fecha de los movimientos económicos (lógica de
  // negocio): en tests se inyecta un RelojFijo para fechas deterministas.
  final Reloj _reloj;
  // Proveedor diferido del uid de la sesión válida (null = invitado/sin
  // sesión Firebase). Sólo se usa en el flujo de compra atómica.
  final String? Function()? uidActual;
  int _contadorOperaciones = 0;
  // Recordatorio del concierto al comprar (opcionales: sin ellos no se
  // programa nada, como en los tests de la Ola 1). [_recordatoriosActivos]
  // se consulta en cada compra: refleja la preferencia y la capacidad.
  final ServicioRecordatorios? _recordatorios;
  final bool Function()? _recordatoriosActivos;

  // Vistas de solo lectura: las altas/bajas pasan por [publicarConcierto] y
  // [comprar]/[comprarAsync].
  List<Entrada> get entradasCompradas => _repositorioEntradas.entradasCompradas;

  /// Las entradas compradas, de la fecha más próxima a la más lejana (lo que
  /// muestra "Mis entradas"; ordenar es trabajo del ViewModel, no de la vista).
  List<Entrada> get entradasPorFecha => List.unmodifiable(
    List.of(entradasCompradas)..sort((a, b) => a.fecha.compareTo(b.fecha)),
  );
  List<Concierto> get conciertosDisponibles =>
      _repositorioEntradas.conciertosDisponibles;

  // El artista publica un concierto: aparece en "Comprar entrada" del oyente.
  // No se notifica acá: el repo ya notificó y este VM reemite por la suscripción.
  void publicarConcierto({
    required String nombre,
    required String lugar,
    required DateTime fecha,
    required double precio,
    required int disponibles,
  }) {
    _repositorioEntradas.agregarConcierto(
      Concierto(
        nombre: nombre,
        lugar: lugar,
        fecha: fecha,
        precio: precio,
        disponibles: disponibles,
      ),
    );
  }

  // Flujo completo EN MEMORIA (sync): descuenta stock, registra la entrada y
  // el movimiento. Se conserva intacto para demo/tests y como ruta de
  // `comprarAsync` cuando el repo no soporta compra atómica.
  bool comprar(Concierto concierto, int cantidad) {
    if (cantidad <= 0 || cantidad > concierto.disponibles) {
      return false;
    }
    if (!_repositorioEntradas.descontarDisponibles(concierto, cantidad)) {
      return false;
    }
    _repositorioEntradas.agregarEntrada(
      Entrada(
        concierto: concierto.nombre,
        conciertoId: concierto.id,
        lugar: concierto.lugar,
        fecha: concierto.fecha,
        precio: concierto.precio,
        cantidad: cantidad,
      ),
    );
    // Venta registrada en el repo compartido: VentasViewModel la levanta
    // porque el repo notifica sus cambios.
    _repositorioMovimientos.registrar(
      Movimiento(
        tipo: TipoMovimiento.venta,
        detalle: '${concierto.nombre} x$cantidad',
        monto: concierto.precio * cantidad,
        comision: comisionDe(concierto.precio * cantidad),
        fecha: _reloj.ahora(),
      ),
    );
    return true;
  }

  /// Compra asíncrona. La bifurcación depende SOLO de la capacidad declarada
  /// por el contrato (`soportaCompraAtomica`), no de clases concretas:
  ///
  /// - `false` (memoria): delega en el flujo completo `comprar` (una sola vez;
  ///   no se ejecuta además `descontarDisponiblesAsync`).
  /// - `true` (Firestore): construye la Entrada y el Movimiento asociados al
  ///   uid de la sesión válida y ejecuta UNA ÚNICA operación transaccional
  ///   (`descontarDisponiblesAsync` con `operacionId`); no se llama `comprar`
  ///   ni se registra el movimiento por separado.
  ///
  /// Si la compra sale bien y los recordatorios están activos, se programa el
  /// recordatorio del concierto en segundo plano (un fallo ahí no afecta la
  /// compra, que ya quedó hecha).
  ///
  /// Además deja en [ultimoResultadoCompra] qué pasó, para que la vista no
  /// confunda "no hay entradas" con un error:
  /// - si la confirmación tarda demasiado (TimeoutException), la compra puede
  ///   haberse hecho igual: [ResultadoCompra.sinConfirmar];
  /// - si falla (sin red, permisos), no se hizo: [ResultadoCompra.error].
  Future<bool> comprarAsync(Concierto concierto, int cantidad) async {
    final bool ok;
    try {
      ok = await _comprarAsync(concierto, cantidad);
    } on TimeoutException {
      return _terminarCompra(ResultadoCompra.sinConfirmar);
    } catch (e) {
      debugPrint('La compra falló: $e');
      return _terminarCompra(ResultadoCompra.error);
    }
    if (ok) _programarRecordatorio(concierto);
    return _terminarCompra(
      ok ? ResultadoCompra.exitosa : ResultadoCompra.rechazada,
    );
  }

  bool _terminarCompra(ResultadoCompra resultado) {
    _ultimoResultadoCompra = resultado;
    notifyListeners();
    return resultado == ResultadoCompra.exitosa;
  }

  ResultadoCompra? _ultimoResultadoCompra;

  /// Qué pasó con la última compra (null = todavía ninguna).
  ResultadoCompra? get ultimoResultadoCompra => _ultimoResultadoCompra;

  /// La última compra no se pudo confirmar a tiempo (ver [comprarAsync]).
  bool get compraSinConfirmar =>
      _ultimoResultadoCompra == ResultadoCompra.sinConfirmar;

  void _programarRecordatorio(Concierto concierto) {
    final recordatorios = _recordatorios;
    if (recordatorios == null || !(_recordatoriosActivos?.call() ?? false)) {
      return;
    }
    unawaited(
      recordatorios.programarRecordatorioConcierto(concierto).catchError((
        Object e,
      ) {
        debugPrint('No se pudo programar el recordatorio del concierto: $e');
      }),
    );
  }

  Future<bool> _comprarAsync(Concierto concierto, int cantidad) async {
    if (!_repositorioEntradas.soportaCompraAtomica) {
      return comprar(concierto, cantidad);
    }
    if (cantidad <= 0) return false;
    final uid = uidActual?.call();
    if (uid == null || uid.isEmpty) return false; // sin sesión válida
    final entrada = Entrada(
      concierto: concierto.nombre,
      conciertoId: concierto.id,
      lugar: concierto.lugar,
      fecha: concierto.fecha,
      precio: concierto.precio,
      cantidad: cantidad,
      usuarioId: uid,
    );
    final movimiento = Movimiento(
      tipo: TipoMovimiento.venta,
      detalle: '${concierto.nombre} x$cantidad',
      monto: concierto.precio * cantidad,
      comision: comisionDe(concierto.precio * cantidad),
      fecha: _reloj.ahora(),
      usuarioId: uid,
    );
    // operacionId único por intento de compra: idempotencia ante reintentos.
    final operacionId =
        'op-${_reloj.ahora().millisecondsSinceEpoch}-${++_contadorOperaciones}';
    return _repositorioEntradas.descontarDisponiblesAsync(
      concierto.id,
      cantidad,
      entradaGenerada: entrada,
      movimientoGenerado: movimiento,
      operacionId: operacionId,
    );
  }

  @override
  void dispose() {
    _repositorioEntradas.removeListener(notifyListeners);
    super.dispose();
  }
}
