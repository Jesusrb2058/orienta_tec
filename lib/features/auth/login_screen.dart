import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:orienta_tec/app/theme/tema_app.dart';
import 'package:orienta_tec/core/servicio_sesion.dart';

// ---------------------------------------------------------------------------
// Marca (colores tomados del logotipo de OrientaTec)
// ---------------------------------------------------------------------------
const Color _marino = Color(0xFF0B2A5B);
const Color _marinoProfundo = Color(0xFF071B3C);

/// Dorado del aro del logotipo. Solo decorativo (no se usa para texto: sobre
/// blanco apenas llega a 2.8:1).
const Color _dorado = Color(0xFFC0934C);

/// A partir de este ancho (y con altura suficiente) el login se divide en dos columnas.
const double _anchoEscritorio = 860;

enum _Metodo { control, microsoft }

/// Colores del login para modo claro y oscuro. Todos los textos y bordes se
/// midieron contra su fondo (texto >= 4.5:1, bordes y aros >= 3:1).
class _Tema {
  _Tema(this.p) : oscuro = p.oscuro;

  final Paleta p;
  final bool oscuro;

  Color get superficie => p.superficie;
  Color get texto => oscuro ? p.texto : const Color(0xFF10223F); // 15.9:1
  Color get textoSec => oscuro ? p.textoSec : const Color(0xFF52617A); // 6.3:1
  Color get campo => oscuro ? const Color(0xFF2B3342) : const Color(0xFFEEF3FA);
  Color get borde => oscuro ? const Color(0xFF7F8AA0) : const Color(0xFF75839C); // 3.4:1 o más
  Color get divisor => oscuro ? const Color(0xFF3A4150) : const Color(0xFFD9DFE8);
  Color get accion => oscuro ? const Color(0xFF8AB4F8) : _marino; // fondo del botón
  Color get sobreAccion => oscuro ? _marinoProfundo : Colors.white; // 14:1 / 8:1
  Color get enlace => oscuro ? const Color(0xFF8AB4F8) : const Color(0xFF164A9E);
  Color get error => oscuro ? const Color(0xFFF2B8B5) : const Color(0xFFB3261E); // 6.5:1 / 9.2:1
  Color get fondoError => oscuro ? const Color(0x29F2B8B5) : const Color(0xFFFDECEA);
  Color get anillo => oscuro ? const Color(0xFF8AB4F8) : const Color(0xFF2F80ED); // foco visible
  Color get fondoAviso => oscuro ? const Color(0x29FFC107) : const Color(0xFFFFF4D6);
}

/// Pantalla de inicio de sesión: número de control o cuenta Microsoft.
///
/// - Celular: encabezado azul marino con el logotipo y hoja blanca con el
///   formulario (se compacta cuando sale el teclado).
/// - Escritorio / tableta ancha: dos columnas, marca a la izquierda y
///   formulario a la derecha.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _control = TextEditingController();
  final _clave = TextEditingController();
  final _clave2 = TextEditingController();
  final _focoControl = FocusNode();
  final _focoClave = FocusNode();
  final _focoClave2 = FocusNode();

  bool _crear = false;
  bool _ocultar = true;
  bool _cargando = false;
  bool _intentado = false;
  _Metodo? _metodo;
  String? _error;

  @override
  void initState() {
    super.initState();
    _error = servicioSesion.errorInicial;
    servicioSesion.errorInicial = null;
  }

  @override
  void dispose() {
    _control.dispose();
    _clave.dispose();
    _clave2.dispose();
    _focoControl.dispose();
    _focoClave.dispose();
    _focoClave2.dispose();
    super.dispose();
  }

  // -------------------------------------------------------------------------
  // Acciones (misma lógica de autenticación de siempre)
  // -------------------------------------------------------------------------

  Future<void> _ejecutar(Future<void> Function() accion, _Metodo metodo) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _cargando = true;
      _metodo = metodo;
      _error = null;
    });
    try {
      await accion();
    } on ErrorSesion catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'No pudimos conectarte. Revisa tu internet e inténtalo de nuevo.');
      }
    } finally {
      if (mounted) {
        setState(() {
          _cargando = false;
          _metodo = null;
        });
      }
    }
  }

  Future<void> _enviar() async {
    if (_cargando) return;
    setState(() => _intentado = true);
    if (!(_formKey.currentState?.validate() ?? false)) {
      // Lleva el cursor al primer campo con problema.
      if (ServicioSesion.validarControl(_control.text) != null) {
        _focoControl.requestFocus();
      } else if (ServicioSesion.validarClave(_clave.text) != null) {
        _focoClave.requestFocus();
      } else {
        _focoClave2.requestFocus();
      }
      return;
    }
    await _ejecutar(
      () => servicioSesion.entrarConControl(_control.text, _clave.text, crear: _crear),
      _Metodo.control,
    );
  }

  Future<void> _microsoft() async {
    if (_cargando) return;
    await _ejecutar(servicioSesion.entrarConMicrosoft, _Metodo.microsoft);
  }

  void _alternarModo() {
    setState(() {
      _crear = !_crear;
      _error = null;
      _intentado = false;
      _clave2.clear();
    });
    // Limpia los mensajes de validación sin borrar lo que ya escribió.
    final c = _control.text;
    final k = _clave.text;
    _formKey.currentState?.reset();
    _control.text = c;
    _clave.text = k;
  }

  // -------------------------------------------------------------------------
  // Estructura
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final t = _Tema(Paleta.of(context));
    // Se lee aquí porque el Scaffold le quita el teclado al MediaQuery del cuerpo.
    final tecladoAbierto = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      backgroundColor: t.superficie,
      body: LayoutBuilder(
        builder: (context, c) => (c.maxWidth >= _anchoEscritorio && c.maxHeight >= 560)
            ? _escritorio(t)
            : _movil(t, compacto: tecladoAbierto),
      ),
    );
  }

  Widget _movil(_Tema t, {required bool compacto}) {
    final abajo = MediaQuery.paddingOf(context).bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: ColoredBox(
        // Mismo color que el final del degradado: se ve detrás de las esquinas redondeadas.
        color: _marinoProfundo,
        child: SafeArea(
          bottom: false,
          child: CustomScrollView(
            physics: const ClampingScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(child: _encabezadoMovil(compacto)),
              SliverFillRemaining(
                hasScrollBody: false,
                child: Container(
                  decoration: BoxDecoration(
                    color: t.superficie,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                  ),
                  padding: EdgeInsets.fromLTRB(24, 28, 24, 24 + abajo),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: _contenido(t, escritorio: false),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _encabezadoMovil(bool compacto) {
    return SizedBox(
      width: double.infinity,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_marino, _marinoProfundo],
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(
              child: ExcludeSemantics(child: CustomPaint(painter: _FondoRuta())),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(24, compacto ? 14 : 28, 24, compacto ? 24 : 40),
              child: compacto
                  ? Row(
                      children: const [
                        _Logo(44, decorativo: true),
                        SizedBox(width: 12),
                        Text(
                          'OrientaTec',
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
                        ),
                      ],
                    )
                  : Column(
                      children: const [
                        _Logo(92),
                        SizedBox(height: 16),
                        Text(
                          'OrientaTec',
                          style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: 0.2),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Encuentra tu salón en el campus',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 15, height: 1.3, color: Color(0xCCFFFFFF)),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _escritorio(_Tema t) {
    return Row(
      children: [
        Expanded(flex: 11, child: _panelMarca()),
        Expanded(
          flex: 9,
          child: ColoredBox(
            color: t.superficie,
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 32),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: _contenido(t, escritorio: true),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _panelMarca() {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_marino, _marinoProfundo],
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(child: ExcludeSemantics(child: CustomPaint(painter: _FondoRuta()))),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(56),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      _Logo(64, decorativo: true),
                      SizedBox(width: 16),
                      Text(
                        'OrientaTec',
                        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                    ],
                  ),
                  const Spacer(),
                  const Text(
                    'Encuentra tu salón\nsin perderte en el campus.',
                    style: TextStyle(fontSize: 40, height: 1.12, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                  const SizedBox(height: 18),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: const Text(
                      'La guía del Instituto Tecnológico de Orizaba para llegar a tus clases, oficinas y servicios.',
                      style: TextStyle(fontSize: 17, height: 1.5, color: Color(0xDDFFFFFF)),
                    ),
                  ),
                  const Spacer(),
                  const Text(
                    'Instituto Tecnológico de Orizaba · TecNM',
                    style: TextStyle(fontSize: 13, color: Color(0xB8FFFFFF)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Contenido del formulario (igual en celular y escritorio)
  // -------------------------------------------------------------------------

  Widget _contenido(_Tema t, {required bool escritorio}) {
    return FocusTraversalGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            header: true,
            child: Text(
              _crear ? 'Crea tu cuenta' : 'Inicia sesión',
              style: TextStyle(fontSize: 28, height: 1.15, fontWeight: FontWeight.w800, color: t.texto),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _crear
                ? 'Tu número de control será tu usuario. Elige una contraseña.'
                : 'Guarda tus favoritos y recibe avisos del campus.',
            style: TextStyle(fontSize: 15, height: 1.4, color: t.textoSec),
          ),
          if (servicioSesion.modoDemo) ...[
            const SizedBox(height: 16),
            _avisoPrueba(t),
          ],
          const SizedBox(height: 24),
          _formulario(t),
          if (_error != null) ...[
            const SizedBox(height: 16),
            _cajaError(t, _error!),
          ],
          const SizedBox(height: 20),
          _botonPrincipal(t),
          const SizedBox(height: 4),
          _enlaceModo(t),
          const SizedBox(height: 12),
          _separador(t),
          const SizedBox(height: 16),
          _botonMicrosoft(t),
          if (ServicioSesion.permitirInvitado) ...[
            const SizedBox(height: 8),
            _botonInvitado(t),
          ],
          if (!escritorio) ...[
            const SizedBox(height: 20),
            Text(
              'Instituto Tecnológico de Orizaba · TecNM',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: t.textoSec),
            ),
          ],
        ],
      ),
    );
  }

  Widget _formulario(_Tema t) {
    final animar = !MediaQuery.disableAnimationsOf(context);
    final estiloCampo = TextStyle(color: t.texto, fontSize: 17);
    return Form(
      key: _formKey,
      autovalidateMode: _intentado ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _control,
              focusNode: _focoControl,
              readOnly: _cargando,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.username],
              autocorrect: false,
              enableSuggestions: false,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(8)],
              style: estiloCampo.copyWith(letterSpacing: 1.5),
              decoration: _decoracion(t, 'Número de control', Icons.badge_outlined, ayuda: 'Ejemplo: 23011244'),
              validator: (v) => ServicioSesion.validarControl(v ?? ''),
              onFieldSubmitted: (_) => _focoClave.requestFocus(),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _clave,
              focusNode: _focoClave,
              readOnly: _cargando,
              obscureText: _ocultar,
              textInputAction: _crear ? TextInputAction.next : TextInputAction.done,
              autofillHints: [_crear ? AutofillHints.newPassword : AutofillHints.password],
              autocorrect: false,
              enableSuggestions: false,
              style: estiloCampo,
              decoration: _decoracion(
                t,
                'Contraseña',
                Icons.lock_outline,
                ayuda: _crear ? 'Al menos 6 caracteres' : null,
                sufijo: IconButton(
                  tooltip: _ocultar ? 'Mostrar contraseña' : 'Ocultar contraseña',
                  icon: Icon(
                    _ocultar ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    color: t.textoSec,
                  ),
                  onPressed: () => setState(() => _ocultar = !_ocultar),
                ),
              ),
              validator: (v) => ServicioSesion.validarClave(v ?? ''),
              onFieldSubmitted: (_) => _crear ? _focoClave2.requestFocus() : _enviar(),
            ),
            AnimatedSize(
              duration: animar ? const Duration(milliseconds: 200) : Duration.zero,
              alignment: Alignment.topCenter,
              child: _crear
                  ? Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: TextFormField(
                        controller: _clave2,
                        focusNode: _focoClave2,
                        readOnly: _cargando,
                        obscureText: _ocultar,
                                  textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.newPassword],
                        autocorrect: false,
                        enableSuggestions: false,
                        style: estiloCampo,
                        decoration: _decoracion(t, 'Repite la contraseña', Icons.lock_reset_outlined),
                        validator: (v) => v == _clave.text ? null : 'Las contraseñas no coinciden. Revisa que sean iguales.',
                        onFieldSubmitted: (_) => _enviar(),
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _decoracion(_Tema t, String etiqueta, IconData icono, {String? ayuda, Widget? sufijo}) {
    OutlineInputBorder borde(Color c, double ancho) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c, width: ancho),
        );
    return InputDecoration(
      labelText: etiqueta,
      hintText: ayuda,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      labelStyle: TextStyle(color: t.textoSec, fontSize: 16, fontWeight: FontWeight.w600),
      floatingLabelStyle: TextStyle(color: t.texto, fontSize: 16, fontWeight: FontWeight.w700),
      hintStyle: TextStyle(color: t.textoSec, fontSize: 16),
      errorStyle: TextStyle(color: t.error, fontSize: 13.5, height: 1.3, fontWeight: FontWeight.w600),
      errorMaxLines: 3,
      counterText: '',
      prefixIcon: Icon(icono, color: t.textoSec),
      suffixIcon: sufijo,
      filled: true,
      fillColor: t.campo,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
      border: borde(t.borde, 1.2),
      enabledBorder: borde(t.borde, 1.2),
      focusedBorder: borde(t.accion, 2.5),
      errorBorder: borde(t.error, 1.5),
      focusedErrorBorder: borde(t.error, 2.5),
    );
  }

  // -------------------------------------------------------------------------
  // Botones y avisos
  // -------------------------------------------------------------------------

  /// Aro visible cuando un botón recibe el foco con el teclado.
  WidgetStateProperty<BorderSide?> _aroFoco(_Tema t, [BorderSide? normal]) =>
      WidgetStateProperty.resolveWith<BorderSide?>(
        (estados) => estados.contains(WidgetState.focused) ? BorderSide(color: t.anillo, width: 3) : normal,
      );

  Widget _rueda(Color color) => SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(strokeWidth: 2.5, color: color),
      );

  Widget _botonPrincipal(_Tema t) {
    final cargando = _cargando && _metodo == _Metodo.control;
    final etiqueta = cargando
        ? (_crear ? 'Creando tu cuenta…' : 'Entrando…')
        : (_crear ? 'Crear cuenta' : 'Entrar');
    return FilledButton(
      onPressed: _cargando ? null : _enviar,
      style: FilledButton.styleFrom(
        backgroundColor: t.accion,
        foregroundColor: t.sobreAccion,
        disabledBackgroundColor: t.accion.withValues(alpha: cargando ? 1 : 0.45),
        disabledForegroundColor: t.sobreAccion,
        minimumSize: const Size.fromHeight(56),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ).copyWith(side: _aroFoco(t)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (cargando) ...[_rueda(t.sobreAccion), const SizedBox(width: 12)],
          Flexible(
            child: Semantics(
              liveRegion: cargando,
              child: Text(etiqueta, textAlign: TextAlign.center),
            ),
          ),
        ],
      ),
    );
  }

  Widget _enlaceModo(_Tema t) {
    return TextButton(
      onPressed: _cargando ? null : _alternarModo,
      style: TextButton.styleFrom(
        foregroundColor: t.enlace,
        minimumSize: const Size.fromHeight(48),
        tapTargetSize: MaterialTapTargetSize.padded,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ).copyWith(side: _aroFoco(t)),
      child: Text(
        _crear ? '¿Ya tienes cuenta? Inicia sesión' : '¿Primera vez aquí? Crea tu cuenta',
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _separador(_Tema t) {
    return ExcludeSemantics(
      child: Row(
        children: [
          Expanded(child: Divider(color: t.divisor, height: 1)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text('o', style: TextStyle(fontSize: 14, color: t.textoSec)),
          ),
          Expanded(child: Divider(color: t.divisor, height: 1)),
        ],
      ),
    );
  }

  Widget _botonMicrosoft(_Tema t) {
    final cargando = _cargando && _metodo == _Metodo.microsoft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton(
          onPressed: _cargando ? null : _microsoft,
          style: OutlinedButton.styleFrom(
            foregroundColor: t.texto,
            backgroundColor: t.superficie,
            disabledForegroundColor: t.textoSec,
            minimumSize: const Size.fromHeight(56),
            side: BorderSide(color: t.borde, width: 1.4),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ).copyWith(side: _aroFoco(t, BorderSide(color: t.borde, width: 1.4))),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              cargando ? _rueda(t.accion) : Icon(Icons.account_circle_outlined, color: t.accion),
              const SizedBox(width: 12),
              Flexible(
                child: Semantics(
                  liveRegion: cargando,
                  child: Text(
                    cargando ? 'Conectando con Microsoft…' : 'Continuar con Microsoft',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Con tu correo de Outlook o el institucional',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13.5, color: t.textoSec),
        ),
      ],
    );
  }

  Widget _botonInvitado(_Tema t) {
    return TextButton(
      onPressed: _cargando ? null : servicioSesion.continuarComoInvitado,
      style: TextButton.styleFrom(
        foregroundColor: t.textoSec,
        minimumSize: const Size.fromHeight(48),
        tapTargetSize: MaterialTapTargetSize.padded,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ).copyWith(side: _aroFoco(t)),
      child: const Text('Explorar el mapa sin cuenta'),
    );
  }

  Widget _cajaError(_Tema t, String texto) {
    // liveRegion: el lector de pantalla lo anuncia en cuanto aparece.
    return Semantics(
      liveRegion: true,
      container: true,
      label: 'Error. $texto',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: t.fondoError,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: t.error.withValues(alpha: 0.6)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline, size: 20, color: t.error),
            const SizedBox(width: 10),
            Expanded(
              child: Text(texto, style: TextStyle(fontSize: 14.5, height: 1.4, color: t.texto)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _avisoPrueba(_Tema t) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: t.fondoAviso, borderRadius: BorderRadius.circular(12)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.science_outlined, size: 20, color: t.texto),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Modo de prueba: este acceso solo funciona en este dispositivo.',
              style: TextStyle(fontSize: 14, height: 1.35, color: t.texto),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Logotipo y fondo decorativo
// ---------------------------------------------------------------------------

/// El archivo del logotipo es un cuadrado azul con la insignia circular al
/// centro: se amplía un poco y se recorta en círculo para mostrar solo la
/// insignia.
class _Logo extends StatelessWidget {
  const _Logo(this.tamano, {this.decorativo = false});

  final double tamano;

  /// true cuando el nombre "OrientaTec" ya está escrito al lado.
  final bool decorativo;

  @override
  Widget build(BuildContext context) {
    final imagen = Container(
      width: tamano,
      height: tamano,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: tamano * 0.25,
            offset: Offset(0, tamano * 0.08),
          ),
        ],
      ),
      child: ClipOval(
        child: Transform.scale(
          scale: 1.2,
          child: Image.asset(
            'assets/images/icono_chico.png',
            width: tamano,
            height: tamano,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
            errorBuilder: (_, __, ___) => Container(
              color: _marino,
              child: Icon(Icons.explore, color: _dorado, size: tamano * 0.55),
            ),
          ),
        ),
      ),
    );
    return decorativo
        ? ExcludeSemantics(child: imagen)
        : Semantics(label: 'Logotipo de OrientaTec', image: true, child: imagen);
  }
}

/// Curvas de nivel muy tenues y una ruta punteada dorada que termina en un
/// destino: el tema de la app (encontrar el camino) sin competir con el texto.
class _FondoRuta extends CustomPainter {
  const _FondoRuta();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paso = math.max(w, h) * 0.085;

    final curva = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.06);
    final foco1 = Offset(w * 0.94, h * 0.06);
    for (var i = 1; i <= 10; i++) {
      canvas.drawCircle(foco1, paso * i * 0.9, curva);
    }
    final foco2 = Offset(w * 0.03, h * 1.0);
    for (var i = 1; i <= 7; i++) {
      canvas.drawCircle(foco2, paso * i * 0.8, curva);
    }

    final ruta = Path()
      ..moveTo(w * 0.08, h * 0.86)
      ..cubicTo(w * 0.30, h * 0.52, w * 0.52, h * 0.94, w * 0.78, h * 0.50);
    final metrica = ruta.computeMetrics().first;
    final trazo = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = _dorado.withValues(alpha: 0.4);
    for (var d = 0.0; d < metrica.length; d += 15) {
      canvas.drawPath(metrica.extractPath(d, math.min(d + 7, metrica.length)), trazo);
    }
    final destino = metrica.getTangentForOffset(metrica.length)!.position;
    canvas.drawCircle(destino, 10, Paint()..color = _dorado.withValues(alpha: 0.16));
    canvas.drawCircle(destino, 4.5, Paint()..color = _dorado.withValues(alpha: 0.65));
  }

  @override
  bool shouldRepaint(covariant _FondoRuta oldDelegate) => false;
}