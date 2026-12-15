import 'package:flutter_test/flutter_test.dart';
import 'package:orienta_tec/core/servicio_sesion.dart';

void main() {
  group('Número de control', () {
    test('acepta 8 dígitos', () {
      expect(ServicioSesion.validarControl('23011244'), isNull);
      expect(ServicioSesion.validarControl(' 23011244 '), isNull);
    });
    test('rechaza vacío, corto, largo o con letras', () {
      expect(ServicioSesion.validarControl(''), isNotNull);
      expect(ServicioSesion.validarControl('2301124'), isNotNull);
      expect(ServicioSesion.validarControl('230112445'), isNotNull);
      expect(ServicioSesion.validarControl('2301124A'), isNotNull);
    });
  });

  group('Contraseña', () {
    test('mínimo 6 caracteres', () {
      expect(ServicioSesion.validarClave('abc123'), isNull);
      expect(ServicioSesion.validarClave('abc12'), isNotNull);
      expect(ServicioSesion.validarClave(''), isNotNull);
    });
  });

  test('UsuarioSesion saca iniciales', () {
    const u = UsuarioSesion(uid: '1', nombre: 'Jesus Ruben', proveedor: 'microsoft');
    expect(u.iniciales, 'JR');
    const c = UsuarioSesion(uid: '2', nombre: 'Alumno 23011244', proveedor: 'control', control: '23011244');
    expect(c.principal, 'No. de control 23011244');
  });
}
