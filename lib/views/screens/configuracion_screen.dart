import 'dart:async';

import 'package:flutter/material.dart';
import 'package:streamtunes_demo/data/repositorio_configuracion.dart';
import 'package:streamtunes_demo/inyeccion.dart' as inyeccion;
import 'package:streamtunes_demo/plataforma/plataforma.dart';
import 'package:streamtunes_demo/theme/colores.dart';
import 'package:streamtunes_demo/theme/colores_app.dart';
import 'package:streamtunes_demo/viewmodels/configuracion_viewmodel.dart';
import 'package:streamtunes_demo/views/widgets/tarjeta.dart';

// Configuración del oyente: notificaciones, tema (claro, oscuro o el del
// sistema), reproducción automática y si el modo aleatorio queda activo por
// defecto al reproducir una cola.
//
// Las dependencias son opcionales (por defecto, las globales de
// inyeccion.dart): los tests de widget inyectan un VM con dobles y
// capacidades activas.
class ConfiguracionScreen extends StatelessWidget {
  const ConfiguracionScreen({
    super.key,
    this.viewModel,
    this.capacidades,
    this.politicas,
  });

  final ConfiguracionViewModel? viewModel;
  final Capacidades? capacidades;
  final Politicas? politicas;

  // Subtítulo del switch de notificaciones según capacidad y estado.
  String _subtituloNotificaciones(
    ConfiguracionViewModel vm,
    Capacidades caps,
    Politicas pols,
  ) {
    if (!caps.notificacionesDisponibles) {
      return pols.avisoNotificacionesNoDisponibles;
    }
    if (vm.permisoDenegado) return pols.avisoPermisoNotificacionesDenegado;
    if (vm.ultimoError != null) {
      return 'No se pudo cambiar la preferencia. Probá de nuevo.';
    }
    return 'Recordatorios de tus conciertos y nuevos conciertos publicados';
  }

  @override
  Widget build(BuildContext context) {
    final vm = viewModel ?? inyeccion.configuracionViewModel;
    final caps = capacidades ?? inyeccion.capacidades;
    final pols = politicas ?? inyeccion.politicas;
    final secundario = context.colores.textoSecundario;
    return Scaffold(
      appBar: AppBar(title: const Text('Configuración')),
      body: ListenableBuilder(
        listenable: vm,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Tarjeta(
              child: Column(
                children: [
                  SwitchListTile(
                    // El estado visual se deriva en la vista: capacidad AND
                    // preferencia. Sin capacidad el switch queda apagado y
                    // deshabilitado, con el aviso de políticas como subtítulo.
                    // Mientras se pide el permiso también queda deshabilitado.
                    value: caps.notificacionesDisponibles && vm.notificaciones,
                    activeThumbColor: colorAcento,
                    title: const Text('Notificaciones'),
                    subtitle: Text(
                      _subtituloNotificaciones(vm, caps, pols),
                      style: TextStyle(color: secundario, fontSize: 12),
                    ),
                    onChanged: caps.notificacionesDisponibles && !vm.cargando
                        ? (v) => unawaited(vm.cambiarNotificaciones(v))
                        : null,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    value: vm.reproduccionAutomatica,
                    activeThumbColor: colorAcento,
                    title: const Text('Reproducción automática'),
                    subtitle: Text(
                      'Al terminar una cola, seguir con más música',
                      style: TextStyle(color: secundario, fontSize: 12),
                    ),
                    onChanged: vm.cambiarReproduccionAutomatica,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    value: vm.modoAleatorioPorDefecto,
                    activeThumbColor: colorAcento,
                    title: const Text('Aleatoria por defecto'),
                    subtitle: Text(
                      'Las playlists y álbumes arrancan en modo aleatorio',
                      style: TextStyle(color: secundario, fontSize: 12),
                    ),
                    onChanged: vm.cambiarModoAleatorioPorDefecto,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Tarjeta(child: _SelectorTema(vm: vm)),
            const SizedBox(height: 16),
            Text(
              'La app es 100% gratuita: no hay suscripciones ni pagos para escuchar.',
              style: TextStyle(color: secundario, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tema de la app: el del sistema (por defecto), claro u oscuro. Se aplica
/// al instante y se guarda en el celular.
class _SelectorTema extends StatelessWidget {
  const _SelectorTema({required this.vm});

  final ConfiguracionViewModel vm;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Tema', style: TextStyle(fontSize: 16)),
          const SizedBox(height: 4),
          Text(
            'Con "Sistema", la app sigue el modo oscuro del teléfono',
            style: TextStyle(
              color: context.colores.textoSecundario,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<PreferenciaTema>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: colorAcento,
                selectedForegroundColor: context.colores.sobreAcento,
              ),
              segments: const [
                ButtonSegment(
                  value: PreferenciaTema.sistema,
                  icon: Icon(Icons.brightness_auto_outlined),
                  label: Text('Sistema'),
                ),
                ButtonSegment(
                  value: PreferenciaTema.claro,
                  icon: Icon(Icons.light_mode_outlined),
                  label: Text('Claro'),
                ),
                ButtonSegment(
                  value: PreferenciaTema.oscuro,
                  icon: Icon(Icons.dark_mode_outlined),
                  label: Text('Oscuro'),
                ),
              ],
              selected: {vm.tema},
              onSelectionChanged: (elegidos) =>
                  unawaited(vm.cambiarTema(elegidos.first)),
            ),
          ),
        ],
      ),
    );
  }
}
