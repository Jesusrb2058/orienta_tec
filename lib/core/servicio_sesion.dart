import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:orienta_tec/core/config_sync.dart';
import 'package:orienta_tec/core/firebase_opciones.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persona que inició sesión.
class UsuarioSesion {
  const UsuarioSesion({
    required this.uid,
    required this.nombre,
    required this.proveedor,
    this.correo = '',
    this.control = '',
  });

  final String uid;
  final String nombre;

  /// 'microsoft', 'control' o 'demo'.
  final String proveedor;
  final String correo;

  /// Número de control (solo cuando entró con número de control).
  final String control;

  /// Texto secundario para mostrar bajo el nombre.
  String get principal => control.isNotEmpty ? 'No. de control $control' : correo;

  String get iniciales {
    final partes = nombre.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
    if (partes.isEmpty) return '?';
    String ini(String t) => String.fromCharCode(t.runes.first).toUpperCase();
    if (partes.length == 1) return ini(partes.first);
    return ini(partes.first) + ini(partes.last);
  }
}

/// Error con un mensaje listo para mostrarse a la persona.
class ErrorSesion implements Exception {
  const ErrorSesion(this.mensaje);
  final String mensaje;
  @override
  String toString() => mensaje;
}

/// Maneja el inicio de sesión con Firebase Authentication.
///
/// - Microsoft / Outlook: proveedor OAuth de Firebase (cuentas personales y
///   institucionales, según cómo registres la app en Azure).
/// - Número de control + contraseña: usa el método correo/contraseña de
///   Firebase con un correo interno ("<control>@alumnos.orienta-tec.app").
///   Es una demostración: todavía NO se valida contra el sistema escolar.
/// - Sin Firebase configurado: modo demostración local.
class ServicioSesion extends ChangeNotifier {
  static const String _claveInvitado = 'sesion_invitado';
  static const String _claveDemo = 'sesion_demo_control';
  static const String dominioControl = 'alumnos.orienta-tec.app';

  /// Permite entrar sin cuenta (el mapa sigue siendo público).
  static const bool permitirInvitado = true;

  bool listo = false;
  bool invitado = false;
  UsuarioSesion? usuario;

  /// Error ocurrido al regresar de Microsoft (web). La pantalla de login lo
  /// muestra una vez.
  String? errorInicial;

  bool _firebaseOk = false;
  StreamSubscription<User?>? _sub;

  /// true cuando Firebase no está configurado y todo es local.
  bool get modoDemo => !_firebaseOk;
  bool get hayAcceso => usuario != null || invitado;

  // -------------------------------------------------------------------------
  // Inicio
  // -------------------------------------------------------------------------

  Future<void> iniciar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      invitado = prefs.getBool(_claveInvitado) ?? false;

      if (FirebaseOpciones.configurado) {
        try {
          await Firebase.initializeApp(options: FirebaseOpciones.actual);
          _firebaseOk = true;
        } catch (e) {
          debugPrint('Firebase no se pudo iniciar: $e');
        }
      }

      if (_firebaseOk) {
        final auth = FirebaseAuth.instance;
        if (kIsWeb) {
          // Resultado de volver desde la página de Microsoft.
          try {
            await auth.getRedirectResult();
          } catch (e) {
            errorInicial = _traducir(e);
          }
        }
        // El primer evento llega cuando Firebase terminó de restaurar la sesión.
        try {
          final primero = await auth.authStateChanges().first.timeout(const Duration(seconds: 8));
          usuario = _deUser(primero);
        } catch (_) {
          usuario = _deUser(auth.currentUser);
        }
        if (usuario != null) invitado = false;
        _sub = auth.authStateChanges().listen((u) {
          usuario = _deUser(u);
          if (u != null) {
            invitado = false;
            _guardarPerfil(u);
          }
          notifyListeners();
        });
        if (auth.currentUser != null) _guardarPerfil(auth.currentUser!);
      } else {
        final c = prefs.getString(_claveDemo);
        if (c != null && c.isNotEmpty) usuario = _usuarioDemo(c);
      }
    } catch (e) {
      debugPrint('Sesión: $e');
    }
    listo = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  // -------------------------------------------------------------------------
  // Validaciones
  // -------------------------------------------------------------------------

  /// Un número de control válido tiene 8 dígitos (ejemplo: 23011244).
  static String? validarControl(String valor) {
    final c = valor.trim();
    if (c.isEmpty) return 'Escribe tu número de control.';
    if (!RegExp(r'^\d{8}$').hasMatch(c)) return 'Tu número de control tiene 8 dígitos. Ejemplo: 23011244.';
    return null;
  }

  /// Firebase exige mínimo 6 caracteres.
  static String? validarClave(String valor) {
    if (valor.isEmpty) return 'Escribe tu contraseña.';
    if (valor.length < 6) return 'Usa al menos 6 caracteres.';
    return null;
  }

  // -------------------------------------------------------------------------
  // Entrar / salir
  // -------------------------------------------------------------------------

  /// Entra (o crea la cuenta, con [crear]) con número de control y contraseña.
  Future<void> entrarConControl(String control, String clave, {bool crear = false}) async {
    final c = control.trim();
    final errControl = validarControl(c);
    if (errControl != null) throw ErrorSesion(errControl);
    final errClave = validarClave(clave);
    if (errClave != null) throw ErrorSesion(errClave);

    if (!_firebaseOk) {
      // Modo demostración: sin Firebase, solo local.
      usuario = _usuarioDemo(c);
      invitado = false;
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_claveDemo, c);
        await prefs.remove(_claveInvitado);
      } catch (_) {}
      notifyListeners();
      return;
    }

    final correo = '$c@$dominioControl';
    final auth = FirebaseAuth.instance;
    try {
      if (crear) {
        await auth.createUserWithEmailAndPassword(email: correo, password: clave);
      } else {
        await auth.signInWithEmailAndPassword(email: correo, password: clave);
      }
    } on FirebaseAuthException catch (e) {
      throw ErrorSesion(_traducir(e));
    }
  }

  /// Entra con una cuenta de Microsoft (Outlook, Hotmail o institucional).
  Future<void> entrarConMicrosoft() async {
    if (!_firebaseOk) {
      throw const ErrorSesion(
        'Modo demostración: para activar Microsoft pega los datos de Firebase en '
        'lib/core/firebase_opciones.dart (ver extra/guia_login.md).',
      );
    }
    final auth = FirebaseAuth.instance;
    final proveedor = MicrosoftAuthProvider();
    proveedor.setCustomParameters({'prompt': 'select_account'});
    try {
      if (kIsWeb) {
        // Redirección: funciona en celular y en la PWA de iPhone (las ventanas
        // emergentes suelen bloquearse). La página regresa y se completa sola.
        await auth.signInWithRedirect(proveedor);
      } else {
        await auth.signInWithProvider(proveedor);
      }
    } on FirebaseAuthException catch (e) {
      if (_fueCancelado(e.code)) return;
      throw ErrorSesion(_traducir(e));
    }
  }

  Future<void> continuarComoInvitado() async {
    invitado = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_claveInvitado, true);
    } catch (_) {}
    notifyListeners();
  }

  /// Cierra la sesión (o sale del modo invitado y vuelve al login).
  Future<void> salir() async {
    invitado = false;
    usuario = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_claveInvitado);
      await prefs.remove(_claveDemo);
    } catch (_) {}
    if (_firebaseOk) {
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {}
    }
    notifyListeners();
  }

  // -------------------------------------------------------------------------
  // Internos
  // -------------------------------------------------------------------------

  UsuarioSesion _usuarioDemo(String control) => UsuarioSesion(
        uid: 'demo-$control',
        nombre: 'Alumno $control',
        proveedor: 'demo',
        control: control,
      );

  UsuarioSesion? _deUser(User? u) {
    if (u == null) return null;
    final correo = u.email ??
        u.providerData.map((p) => p.email).whereType<String>().firstOrNull ??
        '';
    final sufijo = '@$dominioControl';
    if (correo.endsWith(sufijo)) {
      final c = correo.substring(0, correo.length - sufijo.length);
      return UsuarioSesion(
        uid: u.uid,
        nombre: 'Alumno $c',
        proveedor: 'control',
        correo: correo,
        control: c,
      );
    }
    final nombre = (u.displayName != null && u.displayName!.trim().isNotEmpty)
        ? u.displayName!.trim()
        : (correo.isNotEmpty ? correo.split('@').first : 'Usuario');
    return UsuarioSesion(uid: u.uid, nombre: nombre, proveedor: 'microsoft', correo: correo);
  }

  /// Guarda un perfil mínimo en usuarios/<uid> (Realtime Database, vía REST con
  /// el token de la sesión). Falla en silencio.
  Future<void> _guardarPerfil(User u) async {
    try {
      final datos = _deUser(u);
      if (datos == null) return;
      final token = await u.getIdToken();
      if (token == null) return;
      final uri = Uri.parse('$urlBaseDatos/usuarios/${u.uid}.json').replace(queryParameters: {'auth': token});
      await http
          .patch(
            uri,
            body: jsonEncode({
              'nombre': datos.nombre.length > 100 ? datos.nombre.substring(0, 100) : datos.nombre,
              'correo': datos.correo.length > 150 ? datos.correo.substring(0, 150) : datos.correo,
              'control': datos.control,
              'proveedor': datos.proveedor,
              'ultimo': {'.sv': 'timestamp'},
            }),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {}
  }

  bool _fueCancelado(String codigo) => const {
        'canceled',
        'cancelled',
        'web-context-canceled',
        'popup-closed-by-user',
        'cancelled-popup-request',
        'user-cancelled',
      }.contains(codigo);

  String _traducir(Object e) {
    final codigo = e is FirebaseAuthException ? e.code : '';
    switch (codigo) {
      case 'invalid-email':
        return 'Revisa tu número de control: tiene 8 dígitos.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'No encontramos esa combinación. Revisa tu número de control y tu contraseña, o crea tu cuenta si es tu primera vez.';
      case 'email-already-in-use':
        return 'Ese número de control ya tiene cuenta. Inicia sesión con tu contraseña.';
      case 'weak-password':
        return 'Tu contraseña es muy corta. Usa al menos 6 caracteres.';
      case 'too-many-requests':
        return 'Hiciste demasiados intentos. Espera unos minutos y vuelve a probar.';
      case 'network-request-failed':
        return 'No hay conexión a internet. Revísala e inténtalo de nuevo.';
      case 'user-disabled':
        return 'Esta cuenta está desactivada.';
      case 'operation-not-allowed':
        return 'Este método no está activado en Firebase (Authentication > Método de acceso).';
      case 'account-exists-with-different-credential':
        return 'Ya existe una cuenta con ese correo que usa otro método de acceso. Entra con ese método.';
      case 'unauthorized-domain':
        return 'Dominio no autorizado en Firebase (Authentication > Configuración > Dominios autorizados).';
      case 'invalid-api-key':
      case 'api-key-not-valid.-please-pass-a-valid-api-key.':
        return 'La llave de Firebase no es válida. Revisa lib/core/firebase_opciones.dart.';
      default:
        return codigo.isEmpty
            ? 'No pudimos iniciar sesión. Inténtalo de nuevo.'
            : 'No pudimos iniciar sesión ($codigo).';
    }
  }
}

/// Instancia única que usa toda la app.
final ServicioSesion servicioSesion = ServicioSesion();