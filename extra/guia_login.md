# Login de OrientaTec (Microsoft / Outlook + número de control)

## Qué trae
- Pantalla de login pensada para celular (`lib/features/auth/login_screen.dart`).
- **Continuar con Microsoft**: cuentas Outlook/Hotmail e institucionales (Firebase Authentication).
- **Número de control + contraseña**: 8 dígitos (ejemplo `23011244`) y contraseña de mínimo 6 caracteres. Primera vez: «Crear cuenta».
- «Continuar sin iniciar sesión» (se quita con `permitirInvitado = false` en `servicio_sesion.dart`).
- Botón de cuenta (arriba, junto a Apariencia) para ver quién está dentro y cerrar sesión.
- La sesión se recuerda al cerrar la app. Al entrar se guarda un perfil mínimo en `usuarios/<uid>`.
- **Modo demostración**: mientras no pegues tus datos de Firebase, el login funciona solo en local (sirve para ver el diseño). Microsoft avisa que falta configurar.

## 1. Firebase: activar los métodos de acceso
Consola de Firebase > **Authentication > Comenzar > Método de acceso**:
1. **Correo electrónico/contraseña**: activar (con esto ya funciona el número de control).
2. **Microsoft**: activar (necesita el paso 2).

Authentication > **Configuración > Dominios autorizados**: agrega `orienta-tec-orizaba.web.app`.

## 2. Microsoft (Azure) para el botón de Microsoft
1. Entra a https://entra.microsoft.com > **Aplicaciones > Registros de aplicaciones > Nuevo registro**.
2. Nombre: `OrientaTec`. Tipos de cuenta: **"Cuentas en cualquier directorio organizativo y cuentas Microsoft personales"** (así entran Outlook/Hotmail y las institucionales).
3. URI de redirección (plataforma **Web**): copia la que muestra Firebase al activar Microsoft (termina en `/__/auth/handler`). Agrega también `https://orienta-tec-orizaba.web.app/__/auth/handler`.
4. Copia el **Id. de aplicación (cliente)**.
5. **Certificados y secretos > Nuevo secreto de cliente**. Copia el **Valor** (solo se ve una vez; caduca, anota la fecha).
6. Pega Id. y secreto en Firebase > Authentication > Microsoft.

Si el tecnológico bloquea permisos de usuario en su directorio, TI tendrá que aprobar la app para cuentas institucionales.

## 3. Pegar los datos en la app
Firebase > Configuración del proyecto > General > **Tus apps**:
- **Web** (`</>`): registra una app y copia `apiKey`, `appId`, `messagingSenderId`.
- **Android**: paquete `com.example.orienta_tec` y las huellas SHA-1 y SHA-256 de tu llave de firma:
  `keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android`
  (si algún día firmas con otra llave, agrega también su huella). Copia `apiKey` y `appId`.

Pégalos en `lib/core/firebase_opciones.dart` (donde dice `PEGA_AQUI_...`). Esas llaves no son secretas; el secreto de administrador sigue solo con `--dart-define=ORIENTA_TOKEN`.

## 4. Reglas y publicación
```
flutter pub get
flutter run -d chrome                      # prueba rápida
flutter build web --release
npx firebase-tools deploy --only database,hosting
flutter build apk --release                # APK nuevo (versión 1.1.0+12): sube la versión en version_app
```

## Ojo con las reglas (`database.rules.json`)
- El archivo que tenías en el repositorio dejaba `mapa` y `version_app` con `".write": true`: cualquiera podía sobrescribir el mapa. Esta versión los regresa a `auth != null` (escribe solo el administrador con su token) y restaura `estadisticas` y `comentarios`.
- Si antes publicabas el mapa sin token, ahora compila el administrador con `--dart-define=ORIENTA_TOKEN=...`.
- `usuarios/<uid>`: cada persona solo puede leer/escribir el suyo.

## Límites de esta primera versión
- El número de control **no se valida contra el sistema escolar**: cualquiera podría crear cuenta con un número ajeno. Siguiente paso: lista `alumnos/<control>` cargada por el administrador (o validación del tecnológico) y comprobarla al crear la cuenta.
- No hay «olvidé mi contraseña» para número de control (el correo interno no existe). Con Microsoft se recupera en Microsoft.
- iPhone (PWA): el login usa redirección, que es lo más compatible. Pruébalo en un iPhone real; si falla, cambia `authDomain` en `firebase_opciones.dart` a `orienta-tec-administrador.firebaseapp.com`.
- `firebase_storage` sigue en `pubspec.yaml` aunque no se usa; puedes quitarlo.
- `test/widget_test.dart` es la plantilla de Flutter (usa `MyApp`, que no existe) y no compila; bórralo o cámbialo. `test/login_test.dart` sí es nuevo y válido.
