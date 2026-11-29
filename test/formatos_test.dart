import 'package:flutter_test/flutter_test.dart';
import 'package:streamtunes_demo/utils/formatos.dart';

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
}
