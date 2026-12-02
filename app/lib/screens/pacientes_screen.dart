import 'dart:async';

import 'package:flutter/material.dart';

import '../models/paciente.dart';
import '../services/api_service.dart';
import '../utils/datas.dart';
import '../utils/dialogos.dart';
import '../utils/mensagens.dart';
import '../widgets/conteudo_centralizado.dart';
import '../widgets/estado_mensagem.dart';
import 'login_screen.dart';
import 'paciente_detalhe_screen.dart';
import 'paciente_form_screen.dart';

/// Opções do menu de cada paciente na lista.
enum _AcaoPaciente { editar, excluir }

/// Lista de pacientes da clínica, com busca, atualização e exclusão.
class PacientesScreen extends StatefulWidget {
  const PacientesScreen({super.key});

  @override
  State<PacientesScreen> createState() => _PacientesScreenState();
}

class _PacientesScreenState extends State<PacientesScreen> {
  static const Duration _esperaBusca = Duration(milliseconds: 400);

  final ApiService _api = ApiService();
  final TextEditingController _buscaController = TextEditingController();
  Timer? _temporizadorBusca;

  List<Paciente> _pacientes = const [];
  bool _primeiraCarga = true;
  bool _atualizando = false;
  String? _erro;

  /// Número da última busca enviada: respostas antigas que chegam atrasadas
  /// são ignoradas para não sobrescrever um resultado mais novo.
  int _ultimaRequisicao = 0;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _temporizadorBusca?.cancel();
    _buscaController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Dados
  // ---------------------------------------------------------------------------

  Future<void> _carregar() async {
    final numero = ++_ultimaRequisicao;
    final busca = _buscaController.text.trim();
    if (!_primeiraCarga) {
      setState(() => _atualizando = true);
    }

    try {
      final lista = await _api.listarPacientes(
        busca: busca.isEmpty ? null : busca,
      );
      if (!mounted) return;
      if (numero != _ultimaRequisicao) return;
      setState(() {
        _pacientes = lista;
        _erro = null;
        _primeiraCarga = false;
        _atualizando = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (numero != _ultimaRequisicao) return;
      if (e is SessaoExpiradaException) {
        voltarParaLogin(context, mensagem: e.mensagem);
        return;
      }
      final mensagem = mensagemDeErro(e);
      if (_pacientes.isNotEmpty) {
        mostrarMensagem(context, mensagem);
      }
      setState(() {
        _erro = mensagem;
        _primeiraCarga = false;
        _atualizando = false;
      });
    }
  }

  void _tentarNovamente() {
    setState(() {
      _primeiraCarga = true;
      _erro = null;
    });
    _carregar();
  }

  void _aoMudarBusca(String texto) {
    // Redesenha para mostrar ou esconder o botão de limpar a busca.
    setState(() {});
    // Espera o usuário parar de digitar (400 ms) antes de consultar a API.
    _temporizadorBusca?.cancel();
    _temporizadorBusca = Timer(_esperaBusca, _carregar);
  }

  void _buscarAgora() {
    _temporizadorBusca?.cancel();
    _carregar();
  }

  void _limparBusca() {
    _temporizadorBusca?.cancel();
    _buscaController.clear();
    setState(() {});
    _carregar();
  }

  // ---------------------------------------------------------------------------
  // Ações
  // ---------------------------------------------------------------------------

  Future<void> _abrirDetalhe(Paciente paciente) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => PacienteDetalheScreen(paciente: paciente),
      ),
    );
    if (!mounted) return;
    // O paciente pode ter sido editado ou excluído na tela de detalhe.
    await _carregar();
  }

  Future<void> _abrirFormulario({Paciente? paciente}) async {
    final salvou = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => PacienteFormScreen(paciente: paciente),
      ),
    );
    if (!mounted) return;
    if (salvou != true) return;
    mostrarMensagem(
      context,
      paciente == null
          ? 'Paciente cadastrado com sucesso.'
          : 'Dados do paciente atualizados.',
    );
    await _carregar();
  }

  Future<void> _excluir(Paciente paciente) async {
    final confirmou = await confirmarExclusaoPaciente(context, paciente.nome);
    if (!confirmou) return;
    if (!mounted) return;

    try {
      await _api.excluirPaciente(paciente.id);
      if (!mounted) return;
      setState(() {
        _pacientes = _pacientes.where((p) => p.id != paciente.id).toList();
      });
      mostrarMensagem(context, 'Paciente excluído.');
    } catch (e) {
      if (!mounted) return;
      tratarErro(context, e);
      // 404: outro usuário já excluiu este paciente. Atualiza a lista para
      // ele sumir da tela também.
      if (e is ApiException && e.statusCode == 404) {
        await _carregar();
      }
    }
  }

  Future<void> _sair() async {
    final confirmou = await confirmarAcao(
      context,
      titulo: 'Sair da conta?',
      mensagem: 'Para voltar, será preciso entrar de novo com e-mail e senha.',
      textoConfirmar: 'Sair',
      destrutiva: false,
    );
    if (!confirmou) return;
    await _api.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (rota) => false,
    );
  }

  // ---------------------------------------------------------------------------
  // Interface
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final usuario = _api.usuarioAtual;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pacientes'),
        actions: [
          // No navegador e no Windows não dá para "puxar para atualizar" com
          // o mouse; este botão busca na API as mudanças dos outros usuários.
          IconButton(
            tooltip: 'Atualizar',
            icon: const Icon(Icons.refresh),
            onPressed: _atualizando ? null : _buscarAgora,
          ),
          IconButton(
            tooltip: usuario == null ? 'Sair' : 'Sair (${usuario.nome})',
            icon: const Icon(Icons.logout),
            onPressed: _sair,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrirFormulario(),
        icon: const Icon(Icons.person_add),
        label: const Text('Novo paciente'),
      ),
      body: ConteudoCentralizado(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _buscaController,
                onChanged: _aoMudarBusca,
                onSubmitted: (_) => _buscarAgora(),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Buscar por nome, telefone ou e-mail',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _buscaController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Limpar busca',
                          icon: const Icon(Icons.clear),
                          onPressed: _limparBusca,
                        ),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            SizedBox(
              height: 4,
              child: _atualizando ? const LinearProgressIndicator() : null,
            ),
            Expanded(child: _construirConteudo()),
          ],
        ),
      ),
    );
  }

  Widget _construirConteudo() {
    if (_primeiraCarga) {
      return const Center(child: CircularProgressIndicator());
    }

    final erro = _erro;
    if (erro != null && _pacientes.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          child: EstadoMensagem(
            icone: Icons.cloud_off,
            titulo: 'Não foi possível carregar os pacientes',
            mensagem: erro,
            acao: FilledButton.icon(
              onPressed: _tentarNovamente,
              icon: const Icon(Icons.refresh),
              label: const Text('Tentar novamente'),
            ),
          ),
        ),
      );
    }

    final busca = _buscaController.text.trim();
    return RefreshIndicator(
      onRefresh: _carregar,
      child: _pacientes.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 32),
                if (busca.isEmpty)
                  const EstadoMensagem(
                    icone: Icons.people_outline,
                    titulo: 'Nenhum paciente cadastrado ainda',
                    mensagem: 'Toque em "Novo paciente" para fazer o '
                        'primeiro cadastro.',
                  )
                else
                  EstadoMensagem(
                    icone: Icons.search_off,
                    titulo: 'Nenhum paciente encontrado',
                    mensagem: 'Nada encontrado para "$busca". Confira a '
                        'grafia ou tente outro termo.',
                  ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 96),
              itemCount: _pacientes.length + 1,
              separatorBuilder: (_, indice) => indice == 0
                  ? const SizedBox.shrink()
                  : const Divider(height: 1, indent: 72),
              itemBuilder: (_, indice) {
                if (indice == 0) return _construirContador();
                return _construirItem(_pacientes[indice - 1]);
              },
            ),
    );
  }

  Widget _construirContador() {
    final tema = Theme.of(context);
    final total = _pacientes.length;
    final texto = total == 1 ? '1 paciente' : '$total pacientes';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Text(
        texto,
        style: tema.textTheme.labelMedium?.copyWith(
          color: tema.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _construirItem(Paciente paciente) {
    final idade = paciente.idade;
    final telefone = paciente.telefone;
    final email = paciente.email;
    final detalhes = <String>[
      if (idade != null) textoIdade(idade),
      if (telefone != null) telefone,
      if (email != null) email,
    ];

    return ListTile(
      leading: CircleAvatar(child: Text(paciente.iniciais)),
      title: Text(
        paciente.nome,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: detalhes.isEmpty
          ? null
          : Text(
              detalhes.join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
      onTap: () => _abrirDetalhe(paciente),
      trailing: PopupMenuButton<_AcaoPaciente>(
        tooltip: 'Mais opções',
        onSelected: (acao) {
          switch (acao) {
            case _AcaoPaciente.editar:
              _abrirFormulario(paciente: paciente);
            case _AcaoPaciente.excluir:
              _excluir(paciente);
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem<_AcaoPaciente>(
            value: _AcaoPaciente.editar,
            child: Row(
              children: [
                Icon(Icons.edit_outlined),
                SizedBox(width: 12),
                Text('Editar'),
              ],
            ),
          ),
          PopupMenuItem<_AcaoPaciente>(
            value: _AcaoPaciente.excluir,
            child: Row(
              children: [
                Icon(Icons.delete_outline),
                SizedBox(width: 12),
                Text('Excluir'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
