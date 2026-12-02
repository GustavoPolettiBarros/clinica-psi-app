import 'package:flutter/material.dart';

import '../models/anotacao.dart';
import '../models/paciente.dart';
import '../services/api_service.dart';
import '../utils/datas.dart';
import '../utils/dialogos.dart';
import '../utils/mensagens.dart';
import '../widgets/conteudo_centralizado.dart';
import '../widgets/estado_mensagem.dart';
import 'paciente_form_screen.dart';

/// Ficha do paciente: dados cadastrais e anotações de sessão.
///
/// Fecha devolvendo `true` quando o paciente é excluído.
class PacienteDetalheScreen extends StatefulWidget {
  const PacienteDetalheScreen({super.key, required this.paciente});

  /// Dados iniciais do paciente (vindos da lista). A tela busca a versão mais
  /// recente na API logo ao abrir.
  final Paciente paciente;

  @override
  State<PacienteDetalheScreen> createState() => _PacienteDetalheScreenState();
}

class _PacienteDetalheScreenState extends State<PacienteDetalheScreen> {
  final ApiService _api = ApiService();

  late Paciente _paciente;
  List<Anotacao> _anotacoes = const [];
  bool _carregandoAnotacoes = true;
  String? _erroAnotacoes;
  bool _excluindo = false;

  @override
  void initState() {
    super.initState();
    _paciente = widget.paciente;
    _carregarAnotacoes();
    _recarregarPaciente();
  }

  // ---------------------------------------------------------------------------
  // Dados
  // ---------------------------------------------------------------------------

  Future<void> _atualizarTudo() async {
    await Future.wait<void>([_recarregarPaciente(), _carregarAnotacoes()]);
  }

  Future<void> _recarregarPaciente() async {
    try {
      final atualizado = await _api.buscarPaciente(_paciente.id);
      if (!mounted) return;
      setState(() => _paciente = atualizado);
    } catch (e) {
      if (!mounted) return;
      if (e is ApiException && e.statusCode == 404) {
        // Outro usuário pode ter excluído o paciente enquanto a tela estava
        // aberta.
        _fecharPacienteRemovido();
        return;
      }
      tratarErro(context, e);
    }
  }

  /// Avisa que o paciente não existe mais e fecha a ficha.
  ///
  /// Só fecha se a ficha for a tela do topo: se houver um diálogo aberto por
  /// cima, um pop() fecharia o diálogo em vez da ficha.
  void _fecharPacienteRemovido() {
    mostrarMensagem(context, 'Este paciente não está mais cadastrado.');
    final rota = ModalRoute.of(context);
    if (rota != null && rota.isCurrent) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _carregarAnotacoes() async {
    if (!_carregandoAnotacoes || _erroAnotacoes != null) {
      setState(() {
        _carregandoAnotacoes = true;
        _erroAnotacoes = null;
      });
    }

    try {
      final lista = await _api.listarAnotacoes(_paciente.id);
      if (!mounted) return;
      setState(() {
        _anotacoes = lista;
        _carregandoAnotacoes = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (e is SessaoExpiradaException) {
        voltarParaLogin(context, mensagem: e.mensagem);
        return;
      }
      setState(() {
        _erroAnotacoes = mensagemDeErro(e);
        _carregandoAnotacoes = false;
      });
    }
  }

  // ---------------------------------------------------------------------------
  // Ações do paciente
  // ---------------------------------------------------------------------------

  Future<void> _editar() async {
    final salvou = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => PacienteFormScreen(paciente: _paciente),
      ),
    );
    if (!mounted) return;
    if (salvou != true) return;
    mostrarMensagem(context, 'Dados do paciente atualizados.');
    await _recarregarPaciente();
  }

  Future<void> _excluirPaciente() async {
    final confirmou = await confirmarExclusaoPaciente(context, _paciente.nome);
    if (!confirmou) return;
    if (!mounted) return;

    setState(() => _excluindo = true);
    try {
      await _api.excluirPaciente(_paciente.id);
      if (!mounted) return;
      mostrarMensagem(context, 'Paciente excluído.');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _excluindo = false);
      if (e is ApiException && e.statusCode == 404) {
        // Já tinha sido excluído (por outro usuário): só fecha a ficha.
        _fecharPacienteRemovido();
        return;
      }
      tratarErro(context, e);
    }
  }

  // ---------------------------------------------------------------------------
  // Ações das anotações
  // ---------------------------------------------------------------------------

  /// Chamado pelo campo de nova anotação depois que a API salvou o texto.
  /// A anotação nova entra no topo da lista, que vai da mais recente para a
  /// mais antiga.
  ///
  /// Se a lista não tinha carregado (erro), busca tudo de novo na API, para
  /// não mostrar só a anotação nova como se fosse a única do paciente.
  void _aoSalvarAnotacao(Anotacao nova) {
    mostrarMensagem(context, 'Anotação salva em ${nova.dataHoraFormatada}.');
    if (_erroAnotacoes != null) {
      _carregarAnotacoes();
      return;
    }
    setState(() => _anotacoes = [nova, ..._anotacoes]);
  }

  Future<void> _excluirAnotacao(Anotacao anotacao) async {
    final confirmou = await confirmarAcao(
      context,
      titulo: 'Excluir anotação?',
      mensagem: 'A anotação de ${anotacao.dataHoraFormatada} será apagada e '
          'não pode ser recuperada.',
    );
    if (!confirmou) return;
    if (!mounted) return;

    try {
      await _api.excluirAnotacao(_paciente.id, anotacao.id);
      if (!mounted) return;
      setState(() {
        _anotacoes = _anotacoes.where((a) => a.id != anotacao.id).toList();
      });
      mostrarMensagem(context, 'Anotação excluída.');
    } catch (e) {
      if (!mounted) return;
      tratarErro(context, e);
      // 404: a anotação (ou o paciente) já foi apagada por outro usuário.
      // Recarrega para a tela mostrar a situação atual.
      if (e is ApiException && e.statusCode == 404) {
        await _carregarAnotacoes();
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Interface
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ficha do paciente'),
        actions: [
          // Alternativa ao "puxar para atualizar", que não funciona com o
          // mouse no navegador e no Windows.
          IconButton(
            tooltip: 'Atualizar',
            icon: const Icon(Icons.refresh),
            onPressed: _excluindo ? null : _atualizarTudo,
          ),
        ],
      ),
      body: ConteudoCentralizado(
        child: RefreshIndicator(
          onRefresh: _atualizarTudo,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              _construirCabecalho(tema),
              const SizedBox(height: 12),
              _construirBotoes(tema),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: Text('Anotações', style: tema.textTheme.titleLarge),
                  ),
                  if (_anotacoes.isNotEmpty)
                    Text(
                      _anotacoes.length == 1
                          ? '1 anotação'
                          : '${_anotacoes.length} anotações',
                      style: tema.textTheme.labelMedium?.copyWith(
                        color: tema.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              _NovaAnotacaoInline(
                pacienteId: _paciente.id,
                habilitado: !_excluindo,
                onSalva: _aoSalvarAnotacao,
              ),
              ..._construirAnotacoes(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _construirCabecalho(ThemeData tema) {
    final paciente = _paciente;
    final idade = paciente.idade;
    final telefone = paciente.telefone;
    final email = paciente.email;
    final contato = paciente.contatoEmergencia;
    final observacoes = paciente.observacoes;
    final cadastradoEm = formatarInstanteBr(paciente.criadoEm);
    final textoSecundario = tema.textTheme.bodySmall?.copyWith(
      color: tema.colorScheme.onSurfaceVariant,
    );

    final linhas = <Widget>[
      if (paciente.dataNascimento != null)
        _LinhaInfo(
          icone: Icons.calendar_today,
          rotulo: 'Data de nascimento',
          valor: idade == null
              ? paciente.dataNascimentoFormatada
              : '${paciente.dataNascimentoFormatada} (${textoIdade(idade)})',
        ),
      if (telefone != null)
        _LinhaInfo(icone: Icons.phone, rotulo: 'Telefone', valor: telefone),
      if (email != null)
        _LinhaInfo(icone: Icons.email_outlined, rotulo: 'E-mail', valor: email),
      if (contato != null)
        _LinhaInfo(
          icone: Icons.contact_phone,
          rotulo: 'Contato de emergência',
          valor: contato,
        ),
      if (observacoes != null)
        _LinhaInfo(
          icone: Icons.notes,
          rotulo: 'Observações',
          valor: observacoes,
        ),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  child: Text(
                    paciente.iniciais,
                    style: tema.textTheme.titleMedium,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(paciente.nome, style: tema.textTheme.titleLarge),
                      if (idade != null)
                        Text(
                          textoIdade(idade),
                          style: tema.textTheme.bodyMedium?.copyWith(
                            color: tema.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 32),
            if (linhas.isEmpty)
              Text(
                'Nenhuma informação adicional cadastrada.',
                style: textoSecundario,
              )
            else
              ...linhas,
            if (cadastradoEm.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Cadastrado em $cadastradoEm', style: textoSecundario),
            ],
          ],
        ),
      ),
    );
  }

  Widget _construirBotoes(ThemeData tema) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _excluindo ? null : _editar,
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Editar'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _excluindo ? null : _excluirPaciente,
            style: OutlinedButton.styleFrom(
              foregroundColor: tema.colorScheme.error,
            ),
            icon: _excluindo
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.delete_outline),
            label: const Text('Excluir'),
          ),
        ),
      ],
    );
  }

  List<Widget> _construirAnotacoes() {
    if (_carregandoAnotacoes && _anotacoes.isEmpty) {
      return const [
        Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }

    final erro = _erroAnotacoes;
    if (erro != null) {
      return [
        EstadoMensagem(
          icone: Icons.cloud_off,
          titulo: 'Não foi possível carregar as anotações',
          mensagem: erro,
          acao: OutlinedButton.icon(
            onPressed: _carregarAnotacoes,
            icon: const Icon(Icons.refresh),
            label: const Text('Tentar novamente'),
          ),
        ),
      ];
    }

    if (_anotacoes.isEmpty) {
      return const [
        EstadoMensagem(
          icone: Icons.event_note,
          titulo: 'Nenhuma anotação ainda',
          mensagem: 'Escreva no campo acima para registrar as informações '
              'da sessão.',
        ),
      ];
    }

    return [
      for (final anotacao in _anotacoes)
        _CartaoAnotacao(
          anotacao: anotacao,
          onExcluir: () => _excluirAnotacao(anotacao),
        ),
    ];
  }
}

/// Uma linha de informação do paciente: ícone, rótulo e valor.
class _LinhaInfo extends StatelessWidget {
  const _LinhaInfo({
    required this.icone,
    required this.rotulo,
    required this.valor,
  });

  final IconData icone;
  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, size: 20, color: tema.colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  rotulo,
                  style: tema.textTheme.labelMedium?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                SelectableText(valor, style: tema.textTheme.bodyLarge),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Cartão de uma anotação: data, autor, texto e botão de excluir.
class _CartaoAnotacao extends StatelessWidget {
  const _CartaoAnotacao({required this.anotacao, required this.onExcluir});

  final Anotacao anotacao;
  final VoidCallback onExcluir;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cabecalho = anotacao.autor.isEmpty
        ? anotacao.dataHoraFormatada
        : '${anotacao.dataHoraFormatada} · ${anotacao.autor}';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 4, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.event_note,
                  size: 18,
                  color: tema.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(cabecalho, style: tema.textTheme.labelLarge),
                ),
                IconButton(
                  tooltip: 'Excluir anotação',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: onExcluir,
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: SelectableText(
                anotacao.texto,
                style: tema.textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Campo para escrever e salvar uma anotação direto na ficha, sem abrir
/// diálogo.
///
/// A API grava a data e o horário do salvamento (campo criadoEm), e o cartão
/// da anotação mostra os dois. Se der erro, o texto continua no campo para
/// tentar de novo.
class _NovaAnotacaoInline extends StatefulWidget {
  const _NovaAnotacaoInline({
    required this.pacienteId,
    required this.habilitado,
    required this.onSalva,
  });

  final String pacienteId;

  /// Falso enquanto o paciente está sendo excluído.
  final bool habilitado;

  /// Recebe a anotação que a API acabou de salvar.
  final ValueChanged<Anotacao> onSalva;

  @override
  State<_NovaAnotacaoInline> createState() => _NovaAnotacaoInlineState();
}

class _NovaAnotacaoInlineState extends State<_NovaAnotacaoInline>
    with AutomaticKeepAliveClientMixin<_NovaAnotacaoInline> {
  final TextEditingController _textoController = TextEditingController();
  final FocusNode _foco = FocusNode();
  bool _salvando = false;
  String? _erro;

  /// A ficha é uma ListView, que descarta os itens que saem da tela. Sem isto,
  /// o texto ainda não salvo se perderia ao rolar até as anotações antigas.
  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _textoController.dispose();
    _foco.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    final texto = _textoController.text.trim();
    if (texto.isEmpty) {
      setState(() => _erro = 'Escreva a anotação antes de salvar.');
      return;
    }

    setState(() {
      _salvando = true;
      _erro = null;
    });
    try {
      final anotacao =
          await ApiService().criarAnotacao(widget.pacienteId, texto);
      if (!mounted) return;
      _textoController.clear();
      _foco.unfocus();
      setState(() => _salvando = false);
      widget.onSalva(anotacao);
    } catch (e) {
      if (!mounted) return;
      if (e is SessaoExpiradaException) {
        voltarParaLogin(context, mensagem: e.mensagem);
        return;
      }
      setState(() {
        _salvando = false;
        _erro = mensagemDeErro(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // exigido pelo AutomaticKeepAliveClientMixin
    final podeUsar = widget.habilitado && !_salvando;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _textoController,
              focusNode: _foco,
              enabled: podeUsar,
              minLines: 3,
              maxLines: 8,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Nova anotação',
                hintText: 'Escreva aqui as informações da sessão',
                helperText: 'Fica salva com a data e o horário do salvamento.',
                helperMaxLines: 2,
                errorText: _erro,
                errorMaxLines: 3,
                alignLabelWithHint: true,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) {
                if (_erro != null) {
                  setState(() => _erro = null);
                }
              },
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: podeUsar ? _salvar : null,
                icon: _salvando
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(_salvando ? 'Salvando...' : 'Salvar anotação'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
