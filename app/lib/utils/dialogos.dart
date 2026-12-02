import 'package:flutter/material.dart';

/// Aviso mostrado antes de excluir um paciente.
const String avisoExclusaoPaciente =
    'Essa ação apaga também as anotações e não pode ser desfeita.';

/// Mostra um diálogo de confirmação e devolve true se o usuário confirmar.
///
/// Com [destrutiva] = true o botão de confirmar fica vermelho.
Future<bool> confirmarAcao(
  BuildContext context, {
  required String titulo,
  required String mensagem,
  String textoConfirmar = 'Excluir',
  bool destrutiva = true,
}) async {
  final resultado = await showDialog<bool>(
    context: context,
    builder: (contextoDialogo) {
      final cores = Theme.of(contextoDialogo).colorScheme;
      return AlertDialog(
        title: Text(titulo),
        content: Text(mensagem),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(contextoDialogo).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: destrutiva
                ? FilledButton.styleFrom(
                    backgroundColor: cores.error,
                    foregroundColor: cores.onError,
                  )
                : null,
            onPressed: () => Navigator.of(contextoDialogo).pop(true),
            child: Text(textoConfirmar),
          ),
        ],
      );
    },
  );
  return resultado ?? false;
}

/// Confirmação padrão para excluir um paciente.
Future<bool> confirmarExclusaoPaciente(
  BuildContext context,
  String nomePaciente,
) {
  return confirmarAcao(
    context,
    titulo: 'Excluir paciente?',
    mensagem: '$nomePaciente\n\n$avisoExclusaoPaciente',
  );
}
