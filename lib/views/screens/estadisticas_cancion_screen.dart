import 'dart:async';

import 'package:flutter/material.dart';
import 'package:streamtunes_demo/inyeccion.dart';
import 'package:streamtunes_demo/models/cancion.dart';
import 'package:streamtunes_demo/models/metricas_cancion.dart';
import 'package:streamtunes_demo/theme/colores.dart';
import 'package:streamtunes_demo/theme/colores_app.dart';
import 'package:streamtunes_demo/utils/formatos.dart';
import 'package:streamtunes_demo/viewmodels/metricas_viewmodel.dart';
import 'package:streamtunes_demo/viewmodels/reproductor_viewmodel.dart';
import 'package:streamtunes_demo/views/widgets/animaciones.dart';
import 'package:streamtunes_demo/views/widgets/aviso.dart';
import 'package:streamtunes_demo/views/widgets/barra_proporcion.dart';
import 'package:streamtunes_demo/views/widgets/contenido_con_carga.dart';
import 'package:streamtunes_demo/views/widgets/portada.dart';
import 'package:streamtunes_demo/views/widgets/tarjeta.dart';

// Estadísticas de la canción seleccionada.
//
// Con métricas reales (Firestore, o reproducciones contadas en este celular)
// muestra reproducciones, franjas horarias y ciudades. En modo demo (sin
// Firebase y sin reproducciones contadas) muestra los valores de ejemplo de
// la canción, avisando que son de ejemplo, con un contador "en vivo"
// simulado que se frena en segundo plano (subtarea 9.2).
class EstadisticasCancionScreen extends StatefulWidget {
  final Cancion cancion;

  /// Por defecto, el global de inyeccion.dart (los tests pueden inyectar uno).
  final MetricasViewModel? metricas;

  const EstadisticasCancionScreen({
    super.key,
    required this.cancion,
    this.metricas,
  });

  @override
  State<EstadisticasCancionScreen> createState() =>
      _EstadisticasCancionScreenState();
}

// Contador "en vivo" del modo demo: cada [_intervaloContadorDemo] suma
// [_reproduccionesPorTick] reproducciones simuladas.
const _intervaloContadorDemo = Duration(seconds: 3);
const _reproduccionesPorTick = 7;

class _EstadisticasCancionScreenState extends State<EstadisticasCancionScreen> {
  late int _reproduccionesEnVivo;
  Timer? _timer;
  VoidCallback? _cancelarCicloVida;

  MetricasViewModel get _metricas => widget.metricas ?? metricasViewModel;

  // Demo: no hay datos reales de esta canción ni fuente remota.
  bool get _esDemo =>
      !_metricas.esRemoto && _metricas.resumenDe(widget.cancion.id) == null;

  @override
  void initState() {
    super.initState();
    _reproduccionesEnVivo = widget.cancion.reproducciones;
    _iniciarTimer();
    // El refresco de estadísticas se frena al ir a segundo plano y se
    // reanuda al volver (subtarea 9.2, ver gestor_ciclo_vida.dart).
    _cancelarCicloVida = gestorCicloVida.registrar(
      alPausar: _pausarTimer,
      alReanudar: _reanudarTimer,
    );
  }

  void _iniciarTimer() {
    _timer ??= Timer.periodic(_intervaloContadorDemo, (timer) {
      // Solo en modo demo: con datos reales los cambios llegan solos.
      if (!_esDemo) return;
      setState(() {
        _reproduccionesEnVivo += _reproduccionesPorTick;
      });
    });
  }

  void _pausarTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _reanudarTimer() => _iniciarTimer();

  @override
  void dispose() {
    _cancelarCicloVida?.call();
    _pausarTimer();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cancion = widget.cancion;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Estadísticas'),
        actions: [
          // IconButton: acción secundaria (compartir) sin tanto peso visual.
          IconButton(
            icon: const Icon(Icons.share, color: colorAcento),
            tooltip: 'Compartir',
            onPressed: () {
              mostrarAviso(context, 'Compartiendo "${cancion.titulo}"...');
            },
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _metricas,
        builder: (context, _) => ContenidoConCarga(
          estado: _metricas.estadoCarga,
          mensajeError: _metricas.mensajeError,
          hayDatos: _esDemo || _metricas.hayDatos,
          onReintentar: () => unawaited(_metricas.reintentar()),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _EncabezadoCancion(cancion: cancion, artista: perfil.nombre),
                const SizedBox(height: 24),
                if (_esDemo)
                  _MetricasDeEjemplo(
                    cancion: cancion,
                    reproducciones: _reproduccionesEnVivo,
                    ejemplo: _metricas.deEjemplo,
                  )
                else
                  _MetricasReales(resumen: _metricas.resumenDe(cancion.id)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Tarjeta con la portada, el título y el artista de la canción.
class _EncabezadoCancion extends StatelessWidget {
  const _EncabezadoCancion({required this.cancion, required this.artista});

  final Cancion cancion;
  final String artista;

  @override
  Widget build(BuildContext context) {
    return Tarjeta(
      bordeAcento: true,
      margin: EdgeInsets.zero,
      radio: 16,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            PortadaCuadrada(
              color: colorDe(cancion.colorPortada),
              itemId: cancion.id,
            ),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  cancion.titulo,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  artista,
                  style: TextStyle(
                    fontSize: 13,
                    color: context.colores.textoSecundario,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// "Reproducciones" con la cifra grande debajo.
class _TotalReproducciones extends StatelessWidget {
  const _TotalReproducciones(this.total);

  final int total;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Reproducciones',
          style: TextStyle(
            fontSize: 14,
            color: context.colores.textoSecundario,
          ),
        ),
        const SizedBox(height: 4),
        // Cada valor nuevo entra con una transición (ver animaciones.dart).
        NumeroAnimado(
          valor: total,
          texto: formatearMiles(total),
          style: const TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.bold,
            color: colorAcento,
          ),
        ),
      ],
    );
  }
}

// Modo demo: valores de ejemplo, avisando que lo son.
class _MetricasDeEjemplo extends StatelessWidget {
  const _MetricasDeEjemplo({
    required this.cancion,
    required this.reproducciones,
    required this.ejemplo,
  });

  final Cancion cancion;
  final int reproducciones;
  final MetricasDeEjemplo ejemplo;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _AvisoEjemplo(),
        _TotalReproducciones(reproducciones),
        const SizedBox(height: 8),
        // Barra de progreso simulando crecimiento vs. semana pasada.
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: ejemplo.avanceSemanal,
                  backgroundColor: context.colores.tarjeta,
                  color: colorAcento,
                  minHeight: 8,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              cancion.tendencia,
              style: TextStyle(
                fontSize: 12,
                color: context.colores.textoSecundario,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        // Grid 2x2 de métricas adicionales.
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.6,
          children: [
            _TarjetaMetrica(
              icono: Icons.headphones,
              valor: formatearMiles(ejemplo.oyentesUnicos),
              etiqueta: 'Oyentes únicos',
            ),
            _TarjetaMetrica(
              icono: Icons.favorite,
              valor: formatearMiles(ejemplo.guardados),
              etiqueta: 'Guardados',
            ),
            _TarjetaMetrica(
              icono: Icons.share,
              valor: formatearMiles(ejemplo.compartidos),
              etiqueta: 'Compartidos',
            ),
            _TarjetaMetrica(
              icono: Icons.repeat,
              valor: ejemplo.repeticionesPromedio.toStringAsFixed(1),
              etiqueta: 'Repeticiones prom.',
            ),
            _TarjetaMetrica(
              icono: Icons.access_time,
              valor: cancion.horarioPico,
              etiqueta: 'Horario pico',
            ),
          ],
        ),
        const SizedBox(height: 24),
        _FilaEstadistica(
          icono: Icons.place,
          texto: 'Lugar más frecuente: ${cancion.lugar}',
        ),
      ],
    );
  }
}

// Cuántas ciudades se listan antes de resumir el resto en "y N más".
const _ciudadesVisibles = 5;

// Métricas reales: reproducciones, franjas horarias y ciudades.
class _MetricasReales extends StatelessWidget {
  const _MetricasReales({required this.resumen});

  /// null = la canción todavía no tiene reproducciones.
  final ResumenMetricas? resumen;

  @override
  Widget build(BuildContext context) {
    final resumen = this.resumen;
    if (resumen == null) {
      return const _FilaEstadistica(
        icono: Icons.hourglass_empty,
        texto:
            'Todavía no hay reproducciones de esta canción. Se cuentan cuando '
            'alguien la escucha al menos $segundosParaContar segundos.',
      );
    }
    final pico = resumen.franjaPico;
    final ocultas = resumen.ciudades.length - _ciudadesVisibles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _TotalReproducciones(resumen.total),
        const SizedBox(height: 24),
        const _TituloSeccion('¿A qué hora la escuchan?'),
        for (final f in FranjaHoraria.values)
          BarraProporcion(
            etiqueta: f.etiqueta,
            cantidad: resumen.franjas[f] ?? 0,
            proporcion: resumen.proporcion(f),
            destacada: f == pico,
          ),
        const SizedBox(height: 24),
        const _TituloSeccion('¿Dónde la escuchan?'),
        for (final c in resumen.ciudades.take(_ciudadesVisibles))
          BarraProporcion(
            etiqueta: c.ciudad,
            cantidad: c.cantidad,
            proporcion: c.cantidad / resumen.total,
            destacada: c == resumen.ciudades.first,
          ),
        if (ocultas > 0)
          Text(
            'y $ocultas ciudades más',
            style: TextStyle(
              color: context.colores.textoSecundario,
              fontSize: 12,
            ),
          ),
      ],
    );
  }
}

// Aviso de que lo que se ve son datos de ejemplo (modo demo).
class _AvisoEjemplo extends StatelessWidget {
  const _AvisoEjemplo();

  @override
  Widget build(BuildContext context) {
    return const _FilaEstadistica(
      icono: Icons.info_outline,
      texto:
          'Datos de ejemplo: todavía no hay reproducciones reales de esta '
          'canción en este celular.',
    );
  }
}

class _TituloSeccion extends StatelessWidget {
  const _TituloSeccion(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        texto,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
    );
  }
}

// Tarjeta chica para el grid de métricas.
class _TarjetaMetrica extends StatelessWidget {
  final IconData icono;
  final String valor;
  final String etiqueta;

  const _TarjetaMetrica({
    required this.icono,
    required this.valor,
    required this.etiqueta,
  });

  @override
  Widget build(BuildContext context) {
    return Tarjeta(
      bordeAcento: true,
      margin: EdgeInsets.zero,
      radio: 14,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icono, color: colorAcento, size: 22),
            const SizedBox(height: 8),
            Text(
              valor,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text(
              etiqueta,
              style: TextStyle(
                fontSize: 11,
                color: context.colores.textoSecundario,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Widget chico reutilizable para cada fila de estadística.
class _FilaEstadistica extends StatelessWidget {
  final IconData icono;
  final String texto;

  const _FilaEstadistica({required this.icono, required this.texto});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icono, color: colorAcento, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(texto, style: const TextStyle(fontSize: 15))),
      ],
    );
  }
}
