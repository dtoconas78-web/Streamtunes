import 'dart:async';

import 'package:flutter/material.dart';
import 'package:streamtunes_demo/inyeccion.dart';
import 'package:streamtunes_demo/theme/colores.dart';
import 'package:streamtunes_demo/theme/colores_app.dart';
import 'package:streamtunes_demo/utils/constantes.dart';
import 'package:streamtunes_demo/utils/formatos.dart';
import 'package:streamtunes_demo/views/widgets/boton_perfil.dart';
import 'package:streamtunes_demo/views/widgets/contenido_con_carga.dart';
import 'package:streamtunes_demo/views/widgets/portada.dart';
import 'package:streamtunes_demo/views/widgets/tarjeta.dart';

class EntradasScreen extends StatelessWidget {
  const EntradasScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis Entradas'),
        actions: [const BotonPerfil()],
      ),
      body: ListenableBuilder(
        listenable: entradasViewModel,
        builder: (context, _) => ContenidoConCarga(
          estado: entradasViewModel.estadoCarga,
          mensajeError: entradasViewModel.mensajeError,
          hayDatos: entradasViewModel.entradasCompradas.isNotEmpty,
          onReintentar: () => unawaited(entradasViewModel.reintentar()),
          child: Builder(
            builder: (context) {
              final lista = entradasViewModel.entradasPorFecha;
              if (lista.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.confirmation_number,
                        size: 64,
                        color: context.colores.textoSecundario,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Todavía no tenés entradas',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Comprá una desde Comprar entrada',
                        style: TextStyle(
                          color: context.colores.textoSecundario,
                        ),
                      ),
                    ],
                  ),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.only(top: 8),
                itemCount: lista.length,
                itemBuilder: (context, index) {
                  final entrada = lista[index];
                  final hoy = DateTime.now();
                  final dias = DateTime(
                    entrada.fecha.year,
                    entrada.fecha.month,
                    entrada.fecha.day,
                  ).difference(DateTime(hoy.year, hoy.month, hoy.day)).inDays;
                  final faltan = dias > 1
                      ? 'Faltan $dias días'
                      : dias == 1
                      ? 'Es mañana'
                      : dias == 0
                      ? 'Es hoy'
                      : 'Finalizado';
                  final nombreCorto = entrada.concierto.replaceAll(' ', '');
                  final letras = nombreCorto.length < 3
                      ? nombreCorto
                      : nombreCorto.substring(0, 3);
                  final codigo =
                      'ST-${letras.toUpperCase()}-${entrada.fecha.day.toString().padLeft(2, '0')}${entrada.fecha.month.toString().padLeft(2, '0')}';
                  return Tarjeta(
                    margin: const EdgeInsets.only(
                      left: 16,
                      right: 16,
                      bottom: 10,
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(12),
                      leading: PortadaCuadrada(
                        color: coloresPortada[index % coloresPortada.length],
                        icono: Icons.confirmation_number,
                      ),
                      title: Text(
                        entrada.concierto,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${entrada.lugar}\n${formatearFecha(entrada.fecha)}\n$faltan',
                            style: TextStyle(
                              color: context.colores.textoSecundario,
                              fontSize: 12,
                            ),
                          ),
                          Container(
                            margin: const EdgeInsets.only(top: 6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: context.colores.fondo,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              codigo,
                              style: TextStyle(
                                color: context.colores.textoSecundario,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1,
                              ),
                            ),
                          ),
                        ],
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'x${entrada.cantidad}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: colorAcento,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            formatearPrecio(entrada.precio * entrada.cantidad),
                            style: TextStyle(
                              color: context.colores.textoSecundario,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}
