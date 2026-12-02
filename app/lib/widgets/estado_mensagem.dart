import 'package:flutter/material.dart';

/// Bloco centralizado com ícone, título, texto e uma ação opcional.
///
/// Usado para estados vazios ("nenhum paciente") e de erro.
class EstadoMensagem extends StatelessWidget {
  const EstadoMensagem({
    super.key,
    required this.icone,
    required this.titulo,
    this.mensagem,
    this.acao,
  });

  final IconData icone;
  final String titulo;
  final String? mensagem;
  final Widget? acao;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final mensagem = this.mensagem;
    final acao = this.acao;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icone, size: 56, color: tema.colorScheme.primary),
          const SizedBox(height: 16),
          Text(
            titulo,
            textAlign: TextAlign.center,
            style: tema.textTheme.titleMedium,
          ),
          if (mensagem != null) ...[
            const SizedBox(height: 8),
            Text(
              mensagem,
              textAlign: TextAlign.center,
              style: tema.textTheme.bodyMedium?.copyWith(
                color: tema.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          if (acao != null) ...[
            const SizedBox(height: 20),
            acao,
          ],
        ],
      ),
    );
  }
}
