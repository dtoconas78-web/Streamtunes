import 'package:flutter/material.dart';

// Paleta de la app (naranja/rojo, tipo SoundCloud). Todos los colores
// hardcodeados quedaron afuera: se referencian desde acá.
const Color colorFondo = Color(0xFF181818);
const Color colorTarjeta = Color(0xFF262626);
const Color colorAcento = Color(0xFFFF5500);
// Degradado del banner del perfil del artista.
const Color colorAcentoOscuro = Color(0xFF8A2C00);
// Fondo de la insignia "Agotado" (con texto negro): igual en los dos temas.
const Color colorAgotado = Color(0xFF9E9E9E);
// Color de la insignia de verificado.
const Color colorVerificado = Color(0xFF00BFA5);

// Paleta para elegir el color de la portada (la imagen real se conecta después).
const Color colorAzul = Color(0xFF3D5AFE);
const Color colorMagenta = Color(0xFFD500F9);
const Color colorAmarillo = Color(0xFFFFC107);
const Color colorRosa = Color(0xFFE91E63);

// Los modelos guardan el color como int ARGB (sin depender de Flutter);
// esto lo convierte en el Color que usa la UI.
Color colorDe(int argb) => Color(argb);
