import 'package:flutter/material.dart';

import '../models/paciente.dart';
import '../services/api_service.dart';
import '../utils/datas.dart';
import '../utils/mensagens.dart';
import '../widgets/conteudo_centralizado.dart';

/// Formulário para cadastrar um paciente novo ou editar um existente.
///
/// Ao salvar com sucesso, a tela fecha devolvendo `true`.
class PacienteFormScreen extends StatefulWidget {
  const PacienteFormScreen({super.key, this.paciente});

  /// Paciente a editar. Quando for null, a tela cadastra um paciente novo.
  final Paciente? paciente;

  @override
  State<PacienteFormScreen> createState() => _PacienteFormScreenState();
}

class _PacienteFormScreenState extends State<PacienteFormScreen> {
  static final RegExp _formatoEmail = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final ApiService _api = ApiService();
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nomeController;
  late final TextEditingController _dataController;
  late final TextEditingController _telefoneController;
  late final TextEditingController _emailController;
  late final TextEditingController _contatoController;
  late final TextEditingController _observacoesController;

  DateTime? _dataNascimento;
  bool _salvando = false;

  bool get _editando => widget.paciente != null;

  @override
  void initState() {
    super.initState();
    final paciente = widget.paciente;
    _dataNascimento = lerDataIso(paciente?.dataNascimento);
    _nomeController = TextEditingController(text: paciente?.nome ?? '');
    _dataController = TextEditingController(text: _textoData(_dataNascimento));
    _telefoneController =
        TextEditingController(text: paciente?.telefone ?? '');
    _emailController = TextEditingController(text: paciente?.email ?? '');
    _contatoController =
        TextEditingController(text: paciente?.contatoEmergencia ?? '');
    _observacoesController =
        TextEditingController(text: paciente?.observacoes ?? '');
  }

  @override
  void dispose() {
    _nomeController.dispose();
    _dataController.dispose();
    _telefoneController.dispose();
    _emailController.dispose();
    _contatoController.dispose();
    _observacoesController.dispose();
    super.dispose();
  }

  String _textoData(DateTime? data) =>
      data == null ? '' : formatarDateTimeBr(data);

  String? _textoOuNull(TextEditingController controller) {
    final texto = controller.text.trim();
    return texto.isEmpty ? null : texto;
  }

  // ---------------------------------------------------------------------------
  // Data de nascimento
  // ---------------------------------------------------------------------------

  Future<void> _escolherData() async {
    FocusScope.of(context).unfocus();

    final hoje = DateUtils.dateOnly(DateTime.now());
    final primeiraData = DateTime(1900);
    var inicial =
        _dataNascimento ?? DateTime(hoje.year - 30, hoje.month, hoje.day);
    if (inicial.isAfter(hoje)) inicial = hoje;
    if (inicial.isBefore(primeiraData)) inicial = primeiraData;

    final escolhida = await showDatePicker(
      context: context,
      initialDate: inicial,
      firstDate: primeiraData,
      lastDate: hoje,
      initialDatePickerMode: _dataNascimento == null
          ? DatePickerMode.year
          : DatePickerMode.day,
      helpText: 'Data de nascimento',
      cancelText: 'Cancelar',
      confirmText: 'OK',
      fieldLabelText: 'Data de nascimento',
      errorFormatText: 'Data em formato inválido',
      errorInvalidText: 'Data fora do intervalo permitido',
    );
    if (!mounted) return;
    if (escolhida == null) return;

    final data = DateUtils.dateOnly(escolhida);
    setState(() {
      _dataNascimento = data;
      _dataController.text = _textoData(data);
    });
  }

  void _limparData() {
    setState(() {
      _dataNascimento = null;
      _dataController.clear();
    });
  }

  // ---------------------------------------------------------------------------
  // Validação e envio
  // ---------------------------------------------------------------------------

  String? _validarNome(String? valor) {
    if (valor == null || valor.trim().isEmpty) {
      return 'O nome do paciente é obrigatório.';
    }
    return null;
  }

  String? _validarEmail(String? valor) {
    final texto = valor?.trim() ?? '';
    if (texto.isEmpty) return null; // e-mail é opcional
    if (!_formatoEmail.hasMatch(texto)) return 'Informe um e-mail válido.';
    return null;
  }

  Future<void> _salvar() async {
    if (_salvando) return;
    final formulario = _formKey.currentState;
    if (formulario == null || !formulario.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() => _salvando = true);

    final original = widget.paciente;
    final data = _dataNascimento;
    final paciente = Paciente(
      id: original?.id ?? '',
      nome: _nomeController.text.trim(),
      dataNascimento: data == null ? null : dataParaIso(data),
      telefone: _textoOuNull(_telefoneController),
      email: _textoOuNull(_emailController),
      contatoEmergencia: _textoOuNull(_contatoController),
      observacoes: _textoOuNull(_observacoesController),
      criadoEm: original?.criadoEm,
      atualizadoEm: original?.atualizadoEm,
    );

    try {
      if (_editando) {
        await _api.atualizarPaciente(paciente);
      } else {
        await _api.criarPaciente(paciente);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _salvando = false);
      tratarErro(context, e);
    }
  }

  // ---------------------------------------------------------------------------
  // Interface
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final data = _dataNascimento;
    final idade = data == null ? null : calcularIdade(dataParaIso(data));

    return Scaffold(
      appBar: AppBar(
        title: Text(_editando ? 'Editar paciente' : 'Novo paciente'),
      ),
      body: SafeArea(
        child: ConteudoCentralizado(
          larguraMaxima: 640,
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _nomeController,
                    enabled: !_salvando,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Nome completo *',
                      prefixIcon: Icon(Icons.person),
                      border: OutlineInputBorder(),
                    ),
                    validator: _validarNome,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _dataController,
                    enabled: !_salvando,
                    readOnly: true,
                    onTap: _escolherData,
                    decoration: InputDecoration(
                      labelText: 'Data de nascimento',
                      hintText: 'Toque para escolher',
                      helperText: idade == null ? null : textoIdade(idade),
                      prefixIcon: const Icon(Icons.calendar_today),
                      border: const OutlineInputBorder(),
                      suffixIcon: data == null
                          ? null
                          : IconButton(
                              tooltip: 'Limpar data',
                              icon: const Icon(Icons.clear),
                              onPressed: _salvando ? null : _limparData,
                            ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _telefoneController,
                    enabled: !_salvando,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Telefone',
                      hintText: '(11) 90000-0000',
                      prefixIcon: Icon(Icons.phone),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _emailController,
                    enabled: !_salvando,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'E-mail',
                      prefixIcon: Icon(Icons.email_outlined),
                      border: OutlineInputBorder(),
                    ),
                    validator: _validarEmail,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _contatoController,
                    enabled: !_salvando,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Contato de emergência',
                      hintText: 'Nome e telefone',
                      prefixIcon: Icon(Icons.contact_phone),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _observacoesController,
                    enabled: !_salvando,
                    keyboardType: TextInputType.multiline,
                    textInputAction: TextInputAction.newline,
                    textCapitalization: TextCapitalization.sentences,
                    minLines: 4,
                    maxLines: 10,
                    decoration: const InputDecoration(
                      labelText: 'Observações',
                      hintText: 'Informações gerais sobre o paciente',
                      alignLabelWithHint: true,
                      prefixIcon: Icon(Icons.notes),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _salvando ? null : _salvar,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    icon: _salvando
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save),
                    label: Text(_salvando ? 'Salvando...' : 'Salvar'),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '* Campo obrigatório',
                    style: tema.textTheme.bodySmall?.copyWith(
                      color: tema.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
