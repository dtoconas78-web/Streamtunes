import 'dart:async';

import 'package:flutter/material.dart';
import 'package:streamtunes_demo/inyeccion.dart';
import 'package:streamtunes_demo/theme/colores.dart';
import 'package:streamtunes_demo/theme/colores_app.dart';
import 'package:streamtunes_demo/utils/constantes.dart';
import 'package:streamtunes_demo/utils/formularios.dart';
import 'package:streamtunes_demo/views/widgets/aviso.dart';
import 'package:streamtunes_demo/views/widgets/selector_foto.dart';

// Pantalla Editar perfil: foto, nombre, país y "sobre mí".
class EditarPerfilScreen extends StatefulWidget {
  const EditarPerfilScreen({super.key});

  @override
  State<EditarPerfilScreen> createState() => _EditarPerfilScreenState();
}

class _EditarPerfilScreenState extends State<EditarPerfilScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombreCtrl = TextEditingController(
    text: perfil.nombre,
  );
  late final TextEditingController _bioCtrl = TextEditingController(
    text: perfil.bio,
  );
  late String _pais = perfil.pais;

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  // Cámara o galería (image_picker); la foto se guarda en el celular y su
  // ruta queda asociada al usuario (ver fotoPerfilViewModel).
  void _cambiarFoto() => unawaited(
    cambiarFoto(context, fotoPerfilViewModel, titulo: 'Foto de perfil'),
  );

  void _guardar() {
    // Si algún campo no cumple las reglas, muestra el error y no guarda.
    if (!_formKey.currentState!.validate()) return;

    perfil.guardar(
      nombre: _nombreCtrl.text.trim(),
      pais: _pais,
      bio: _bioCtrl.text.trim(),
    );
    mostrarAviso(context, 'Perfil actualizado');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Editar perfil')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                // Avatar con ícono de cámara para cambiar la foto.
                GestureDetector(
                  onTap: _cambiarFoto,
                  child: Stack(
                    children: [
                      ListenableBuilder(
                        listenable: fotoPerfilViewModel,
                        builder: (context, _) => Stack(
                          alignment: Alignment.center,
                          children: [
                            AvatarFoto(
                              ruta: fotoPerfilViewModel.ruta,
                              radio: 50,
                            ),
                            if (fotoPerfilViewModel.cargando)
                              const CircularProgressIndicator(
                                color: colorAcento,
                              ),
                          ],
                        ),
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: colorAcento,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: context.colores.fondo,
                              width: 3,
                            ),
                          ),
                          child: const Icon(
                            Icons.camera_alt,
                            size: 16,
                            color: Colors.black,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                TextFormField(
                  controller: _nombreCtrl,
                  maxLength: 40,
                  textCapitalization: TextCapitalization.words,
                  decoration: decoracionFormulario('Nombre'),
                  validator: (valor) {
                    if (valor == null || valor.trim().isEmpty) {
                      return 'Escribí tu nombre';
                    }
                    if (valor.trim().length < 2) {
                      return 'Tiene que tener al menos 2 letras';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: paises.contains(_pais) ? _pais : null,
                  dropdownColor: context.colores.tarjeta,
                  decoration: decoracionFormulario('País'),
                  items: [
                    for (final pais in paises)
                      DropdownMenuItem(value: pais, child: Text(pais)),
                  ],
                  onChanged: (valor) {
                    if (valor != null) setState(() => _pais = valor);
                  },
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _bioCtrl,
                  maxLength: 200,
                  maxLines: 4,
                  decoration: decoracionFormulario('Sobre mí'),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colorAcento,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    onPressed: _guardar,
                    child: const Text('Guardar cambios'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
