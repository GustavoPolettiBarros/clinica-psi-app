import 'package:flutter/material.dart';

import 'screens/login_screen.dart';

void main() {
  runApp(const ClinicaPsiApp());
}

/// App da clínica de psicologia: cadastro de pacientes e anotações de sessão.
class ClinicaPsiApp extends StatelessWidget {
  const ClinicaPsiApp({super.key});

  /// Cor base do tema: um azul acinzentado, calmo.
  static const Color corSemente = Color(0xFF5B6EAE);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Clínica Psi',
      debugShowCheckedModeBanner: false,
      theme: _criarTema(Brightness.light),
      darkTheme: _criarTema(Brightness.dark),
      home: const LoginScreen(),
    );
  }

  ThemeData _criarTema(Brightness brilho) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: corSemente,
        brightness: brilho,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
