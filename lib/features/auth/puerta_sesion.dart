import 'package:flutter/material.dart';
import 'package:orienta_tec/core/servicio_sesion.dart';
import 'package:orienta_tec/features/auth/login_screen.dart';

/// Decide qué se ve al abrir la app: el login, o el mapa si ya hay sesión
/// (o si la persona eligió continuar como invitada).
class PuertaSesion extends StatelessWidget {
  const PuertaSesion({super.key, required this.hijo});

  final Widget hijo;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: servicioSesion,
      builder: (context, _) {
        if (!servicioSesion.listo) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        return servicioSesion.hayAcceso ? hijo : const LoginScreen();
      },
    );
  }
}
