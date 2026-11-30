import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamtunes_demo/models/concierto.dart';
import 'package:streamtunes_demo/models/entrada.dart';
import 'package:streamtunes_demo/services/servicio_notificaciones.dart';
import 'package:streamtunes_demo/services/sincronizador_recordatorios.dart';
import 'package:streamtunes_demo/utils/reloj.dart';

import 'dobles_notificaciones.dart';

final _ahora = DateTime(2026, 12, 1, 12);

Entrada _entrada(String conciertoId, DateTime fecha, {int cantidad = 1}) =>
    Entrada(
      concierto: 'Concierto $conciertoId',
      conciertoId: conciertoId,
      lugar: 'Teatro',
      fecha: fecha,
      precio: 1000,
      cantidad: cantidad,
    );

void main() {
  group('recordatoriosPendientes', () {
    test('uno por concierto aunque haya varias entradas', () {
      final fecha = DateTime(2026, 12, 20, 21);
      final pendientes = recordatoriosPendientes([
        _entrada('a', fecha),
        _entrada('a', fecha, cantidad: 2),
        _entrada('b', fecha),
      ], _ahora);
      expect(pendientes.map((c) => c.id), unorderedEquals(['a', 'b']));
    });

    test('deja afuera los conciertos cuyo aviso ya pasó', () {
      final pendientes = recordatoriosPendientes([
        _entrada('pasado', DateTime(2026, 11, 20, 21)),
        // Mañana: el aviso era hoy a las 10 y ya son las 12.
        _entrada('manana', DateTime(2026, 12, 2, 21)),
        _entrada('futuro', DateTime(2026, 12, 10, 21)),
      ], _ahora);
      expect(pendientes.map((c) => c.id), ['futuro']);
    });
  });

  group('SincronizadorRecordatorios', () {
    late RecordatoriosFalsos servicio;
    late ValueNotifier<int> cambios;
    late List<Entrada> entradas;
    late bool activos;
    late SincronizadorRecordatorios sincronizador;

    setUp(() {
      servicio = RecordatoriosFalsos();
      cambios = ValueNotifier(0);
      entradas = [];
      activos = true;
      sincronizador = SincronizadorRecordatorios(
        recordatorios: servicio,
        entradas: () => entradas,
        activos: () => activos,
        cambios: cambios,
        reloj: RelojFijo(_ahora),
      );
    });

    tearDown(() => sincronizador.dispose());

    test('programa los recordatorios de las entradas que llegan', () async {
      entradas = [_entrada('a', DateTime(2026, 12, 20, 21))];
      cambios.value++;
      await sincronizador.sincronizar();
      expect(servicio.programados.map((c) => c.id), ['a']);
    });

    test('al volver a activar las notificaciones, los reprograma', () async {
      entradas = [_entrada('a', DateTime(2026, 12, 20, 21))];
      await sincronizador.sincronizar();
      activos = false;
      await sincronizador.sincronizar();
      final cancelacionesAlApagar = servicio.cancelaciones;
      servicio.programados.clear();

      activos = true;
      await sincronizador.sincronizar();

      expect(cancelacionesAlApagar, greaterThan(0));
      expect(servicio.programados.map((c) => c.id), ['a']);
    });

    test('al cerrar sesión (sin entradas) cancela los anteriores', () async {
      entradas = [_entrada('a', DateTime(2026, 12, 20, 21))];
      await sincronizador.sincronizar();
      final antes = servicio.cancelaciones;

      entradas = [];
      await sincronizador.sincronizar();

      expect(servicio.cancelaciones, antes + 1);
    });

    test('si no cambió nada, no vuelve a tocar el sistema', () async {
      entradas = [_entrada('a', DateTime(2026, 12, 20, 21))];
      await sincronizador.sincronizar();
      final cancelaciones = servicio.cancelaciones;
      final programados = servicio.programados.length;

      await sincronizador.sincronizar();
      await sincronizador.sincronizar();

      expect(servicio.cancelaciones, cancelaciones);
      expect(servicio.programados.length, programados);
    });

    test('escucha los cambios sin que nadie lo llame', () async {
      entradas = [_entrada('a', DateTime(2026, 12, 20, 21))];
      cambios.value++; // como si el repo de entradas notificara
      await pumpEventQueue();
      expect(servicio.programados.map((c) => c.id), ['a']);
    });
  });

  test('el servicio real usa el reloj inyectado: si ya pasó, no programa '
      'nada (ni toca el plugin)', () async {
    final servicio = ServicioNotificacionesLocal(
      reloj: RelojFijo(DateTime(2027)),
    );
    // Si llegara al plugin, fallaría: en los tests no hay plataforma.
    await servicio.programarRecordatorioConcierto(
      Concierto(
        nombre: 'Viejo',
        lugar: 'Teatro',
        fecha: DateTime(2026, 12, 20),
        precio: 1000,
        disponibles: 10,
      ),
    );
  });
}
