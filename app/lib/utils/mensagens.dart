import 'package:flutter/material.dart';

import '../screens/login_screen.dart';
import '../services/api_service.dart';

/// Mensagem mostrada quando acontece um erro que não veio da API.
const String mensagemErroInesperado =
    'Ocorreu um erro inesperado. Tente novamente.';

/// Texto amigável para qualquer erro capturado no app.
String mensagemDeErro(Object erro) {
  if (erro is ApiException) return erro.mensagem;
  return mensagemErroInesperado;
}

/// Mostra uma mensagem curta na parte de baixo da tela (SnackBar).
void mostrarMensagem(BuildContext context, String mensagem) {
  final mensageiro = ScaffoldMessenger.of(context);
  mensageiro.hideCurrentSnackBar();
  mensageiro.showSnackBar(SnackBar(content: Text(mensagem)));
}

/// Avisa que a sessão acabou e volta para a tela de login, removendo todas as
/// telas abertas (o usuário não consegue "voltar" para dentro do app).
void voltarParaLogin(BuildContext context, {String? mensagem}) {
  mostrarMensagem(context, mensagem ?? mensagemSessaoExpirada);
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
    (rota) => false,
  );
}

/// Trata um erro de forma padrão: sessão expirada volta para o login;
/// qualquer outro erro vira uma mensagem na tela.
void tratarErro(BuildContext context, Object erro) {
  if (erro is SessaoExpiradaException) {
    voltarParaLogin(context, mensagem: erro.mensagem);
    return;
  }
  mostrarMensagem(context, mensagemDeErro(erro));
}
