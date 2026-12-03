import 'dart:async';

import 'package:flutter/material.dart';
import 'package:streamtunes_demo/inyeccion.dart';
import 'package:streamtunes_demo/models/movimiento.dart';
import 'package:streamtunes_demo/navigation/navegacion.dart';
import 'package:streamtunes_demo/theme/colores.dart';
import 'package:streamtunes_demo/theme/colores_app.dart';
import 'package:streamtunes_demo/utils/comision.dart';
import 'package:streamtunes_demo/utils/formatos.dart';
import 'package:streamtunes_demo/viewmodels/ventas_viewmodel.dart';
import 'package:streamtunes_demo/views/widgets/contenido_con_carga.dart';
import 'package:streamtunes_demo/views/widgets/portada.dart';
import 'package:streamtunes_demo/views/widgets/tarjeta.dart';

class VentasDonacionesScreen extends StatefulWidget {
  const VentasDonacionesScreen({super.key});

  @override
  State<VentasDonacionesScreen> createState() => _VentasDonacionesScreenState();
}

class _VentasDonacionesScreenState extends State<VentasDonacionesScreen> {
  FiltroMovimiento _filtro = FiltroMovimiento.todos;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ventas y donaciones'),
        actions: [
          const IconButton(
            icon: Icon(Icons.logout, color: colorAcento),
            tooltip: 'Cerrar sesión',
            onPressed: cerrarSesion,
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: ventasViewModel,
        builder: (context, _) => ContenidoConCarga(
          estado: ventasViewModel.estadoCarga,
          mensajeError: ventasViewModel.mensajeError,
          hayDatos: ventasViewModel.movimientos.isNotEmpty,
          onReintentar: () => unawaited(ventasViewModel.reintentar()),
          child: Builder(
            builder: (context) {
              final lista = ventasViewModel.movimientosRecientes(_filtro);
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Row(
                      children: [
                        Expanded(
                          // Lo que recibe el artista (ya sin la comisión).
                          child: _TarjetaTotal(
                            titulo: 'Entradas (neto)',
                            monto: ventasViewModel.netoVentas,
                            color: colorAcento,
                            icono: Icons.confirmation_number,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _TarjetaTotal(
                            titulo: 'Donaciones',
                            monto: ventasViewModel.totalDonaciones,
                            color: colorMagenta,
                            icono: Icons.favorite,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (ventasViewModel.totalComisiones > 0)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Text(
                        'Vendiste ${formatearPrecio(ventasViewModel.totalVentas)} '
                        'en entradas · comisión StreamTunes '
                        '($porcentajeComision): '
                        '-${formatearPrecio(ventasViewModel.totalComisiones)}',
                        style: TextStyle(
                          color: context.colores.textoSecundario,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    // Wrap en vez de Row: en pantallas angostas los filtros no
                    // deben empujar un overflow horizontal (se acomodan en
                    // varias filas solos).
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final filtro in FiltroMovimiento.values)
                          ChoiceChip(
                            label: Text(filtro.etiqueta),
                            selected: _filtro == filtro,
                            showCheckmark: false,
                            labelStyle: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: _filtro == filtro
                                  ? context.colores.sobreAcento
                                  : context.colores.texto,
                            ),
                            onSelected: (_) => setState(() => _filtro = filtro),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.only(top: 4),
                      itemCount: lista.length,
                      itemBuilder: (context, index) {
                        final m = lista[index];
                        final esVenta = m.tipo == TipoMovimiento.venta;
                        final color = esVenta ? colorAcento : colorMagenta;
                        return Tarjeta(
                          margin: const EdgeInsets.only(
                            left: 16,
                            right: 16,
                            bottom: 10,
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.all(12),
                            leading: PortadaCuadrada(
                              color: color,
                              icono: esVenta
                                  ? Icons.confirmation_number
                                  : Icons.favorite,
                            ),
                            title: Text(
                              m.detalle,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(
                              '${m.tipo.etiqueta} · ${formatearFecha(m.fecha)}'
                              '${m.tipo == TipoMovimiento.donacion ? (m.esAnonima ? ' · anónima' : ' · de ${m.donante}') : ''}'
                              '${m.comision > 0 ? ' · comisión -${formatearPrecio(m.comision)}' : ''}',
                              style: TextStyle(
                                color: context.colores.textoSecundario,
                                fontSize: 12,
                              ),
                            ),
                            trailing: Text(
                              // Lo que recibe el artista (neto de comisión).
                              '+${formatearPrecio(m.neto)}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: color,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

// Tarjeta con un total (entradas o donaciones) en la parte de arriba.
class _TarjetaTotal extends StatelessWidget {
  const _TarjetaTotal({
    required this.titulo,
    required this.monto,
    required this.color,
    required this.icono,
  });

  final String titulo;
  final double monto;
  final Color color;
  final IconData icono;

  @override
  Widget build(BuildContext context) {
    return Tarjeta(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PortadaCuadrada(
              color: color,
              tamano: 36,
              icono: icono,
              tamanoIcono: 20,
            ),
            const SizedBox(height: 12),
            Text(
              titulo,
              style: TextStyle(
                color: context.colores.textoSecundario,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              formatearPrecio(monto),
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
