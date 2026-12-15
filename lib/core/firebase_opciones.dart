import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Datos de tu proyecto de Firebase para el inicio de sesión.
///
/// Dónde sacarlos (consola de Firebase > Configuración del proyecto > General >
/// "Tus apps"):
///   - App **Web**: copia apiKey, appId y messagingSenderId.
///   - App **Android** (paquete com.example.orienta_tec): copia apiKey y appId.
///
/// Estas llaves NO son secretas (van dentro de cualquier app publicada), pero
/// conviene restringirlas en Google Cloud > Credenciales. El secreto de
/// administrador sigue entrando solo con --dart-define=ORIENTA_TOKEN.
///
/// Mientras sigan los textos "PEGA_AQUI_...", la app entra en MODO DEMOSTRACIÓN:
/// la pantalla de login funciona de forma local (sin Firebase) para que puedas
/// ver el diseño y el flujo.
class FirebaseOpciones {
  static const String _projectId = 'orienta-tec-administrador';
  static const String _senderId = 'PEGA_AQUI_MESSAGING_SENDER_ID';

  /// Dominio que atiende el inicio de sesión en la web. Se usa el del sitio
  /// publicado para que funcione bien en iPhone (Safari / PWA).
  /// Agrégalo en Authentication > Configuración > Dominios autorizados.
  static const String _authDomainWeb = 'orienta-tec-orizaba.web.app';

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'PEGA_AQUI_API_KEY_WEB',
    appId: 'PEGA_AQUI_APP_ID_WEB',
    messagingSenderId: _senderId,
    projectId: _projectId,
    authDomain: _authDomainWeb,
    databaseURL: 'https://orienta-tec-administrador-default-rtdb.firebaseio.com',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'PEGA_AQUI_API_KEY_ANDROID',
    appId: 'PEGA_AQUI_APP_ID_ANDROID',
    messagingSenderId: _senderId,
    projectId: _projectId,
    databaseURL: 'https://orienta-tec-administrador-default-rtdb.firebaseio.com',
  );

  static bool get _plataformaSoportada =>
      kIsWeb || defaultTargetPlatform == TargetPlatform.android;

  static FirebaseOptions get actual => kIsWeb ? web : android;

  /// true cuando ya pegaste tus datos reales y la plataforma es web o Android.
  static bool get configurado =>
      _plataformaSoportada &&
      !actual.apiKey.startsWith('PEGA_AQUI') &&
      !actual.appId.startsWith('PEGA_AQUI') &&
      !actual.messagingSenderId.startsWith('PEGA_AQUI');
}
