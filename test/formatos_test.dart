import 'package:flutter_test/flutter_test.dart';
import 'package:streamtunes_demo/utils/formatos.dart';
import 'package:streamtunes_demo/utils/formularios.dart';

void main() {
  test('formatearMiles agrega puntos cada tres cifras', () {
    expect(formatearMiles(0), '0');
    expect(formatearMiles(999), '999');
    expect(formatearMiles(48302), '48.302');
    expect(formatearMiles(1234567), '1.234.567');
  });

  test('formatearPrecio redondea a pesos y antepone el signo', () {
    expect(formatearPrecio(15000), r'$15.000');
    expect(formatearPrecio(9000.4), r'$9.000');
    expect(formatearPrecio(999.5), r'$1.000');
  });

  group('validarAnioAlbum', () {
    final hoy = DateTime(2026, 11, 29);

    test('acepta desde anioMinimoAlbum hasta el año que viene', () {
      expect(validarAnioAlbum('$anioMinimoAlbum', hoy: hoy), isNull);
      expect(validarAnioAlbum(' 2026 ', hoy: hoy), isNull);
      expect(validarAnioAlbum('2027', hoy: hoy), isNull);
    });

    test('rechaza años fuera de rango o texto que no es número', () {
      expect(validarAnioAlbum('1949', hoy: hoy), isNotNull);
      expect(validarAnioAlbum('2028', hoy: hoy), isNotNull);
      expect(validarAnioAlbum('dos mil', hoy: hoy), isNotNull);
      expect(validarAnioAlbum(null, hoy: hoy), isNotNull);
    });
  });
}
