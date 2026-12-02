import 'package:flutter/material.dart';

/// Limita a largura do conteúdo e centraliza na tela.
///
/// No celular não muda nada; no navegador ou no Windows evita que listas e
/// formulários fiquem esticados de uma ponta à outra da janela.
class ConteudoCentralizado extends StatelessWidget {
  const ConteudoCentralizado({
    super.key,
    required this.child,
    this.larguraMaxima = 760,
  });

  final Widget child;
  final double larguraMaxima;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: larguraMaxima),
        child: child,
      ),
    );
  }
}
