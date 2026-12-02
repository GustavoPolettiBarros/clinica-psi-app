import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/anotacao.dart';
import '../models/paciente.dart';
import '../models/usuario.dart';

/// Mensagem padrão quando a sessão do usuário não vale mais.
const String mensagemSessaoExpirada =
    'Sessão inválida ou expirada. Faça login novamente.';

const String _mensagemSemConexao =
    'Não foi possível conectar ao servidor. Verifique a internet e se a API '
    'da clínica está ligada.';
const String _mensagemTempoEsgotado =
    'O servidor demorou demais para responder. Tente novamente.';
const String _mensagemRespostaInvalida =
    'O servidor respondeu em um formato inesperado.';

/// Erro na comunicação com a API, com mensagem pronta para mostrar ao usuário.
class ApiException implements Exception {
  const ApiException(this.mensagem, [this.statusCode]);

  /// Mensagem em português (vem do campo "erro" da API quando existe).
  final String mensagem;

  /// Código HTTP da resposta (null quando nem houve resposta).
  final int? statusCode;

  @override
  String toString() => mensagem;
}

/// Sessão inválida ou expirada (HTTP 401): o app deve voltar para o login.
class SessaoExpiradaException extends ApiException {
  const SessaoExpiradaException([String? mensagem])
      : super(mensagem ?? mensagemSessaoExpirada, 401);
}

/// Acesso à API da clínica.
///
/// É um singleton simples: `ApiService()` devolve sempre a mesma instância,
/// que guarda em memória o token do usuário logado.
class ApiService {
  factory ApiService() => _instancia;

  ApiService._interno();

  static final ApiService _instancia = ApiService._interno();

  static const Duration _tempoLimite = Duration(seconds: 15);

  final http.Client _cliente = http.Client();
  String? _token;
  Usuario? _usuario;

  /// Usuário logado no momento (null se ninguém entrou).
  Usuario? get usuarioAtual => _usuario;

  /// Indica se há uma sessão aberta.
  bool get estaLogado => _token != null;

  /// Endereço da API em uso (útil para mostrar na tela de login).
  String get enderecoServidor => _base;

  // ---------------------------------------------------------------------------
  // Autenticação
  // ---------------------------------------------------------------------------

  /// Entra com e-mail e senha. Guarda o token em memória e devolve o usuário.
  Future<Usuario> login(String email, String senha) async {
    final dados = await _requisitar(
      'POST',
      '/auth/login',
      corpo: <String, dynamic>{'email': email.trim(), 'senha': senha},
      autenticada: false,
    );
    final objeto = _comoObjeto(dados);
    final token = objeto['token'];
    final usuarioJson = objeto['usuario'];
    if (token is! String || token.isEmpty) {
      throw const ApiException(_mensagemRespostaInvalida);
    }
    if (usuarioJson is! Map<String, dynamic>) {
      throw const ApiException(_mensagemRespostaInvalida);
    }
    final usuario = Usuario.fromJson(usuarioJson);
    _token = token;
    _usuario = usuario;
    return usuario;
  }

  /// Encerra a sessão na API e apaga o token da memória.
  ///
  /// Mesmo que a API esteja fora do ar, a sessão local é encerrada.
  Future<void> logout() async {
    try {
      if (_token != null) {
        await _requisitar('POST', '/auth/logout');
      }
    } on ApiException {
      // Ignorado de propósito: o usuário sai do app de qualquer forma.
    } finally {
      _limparSessao();
    }
  }

  // ---------------------------------------------------------------------------
  // Pacientes
  // ---------------------------------------------------------------------------

  /// Lista os pacientes em ordem alfabética. [busca] filtra por nome,
  /// telefone ou e-mail (sem diferenciar maiúsculas e acentos).
  Future<List<Paciente>> listarPacientes({String? busca}) async {
    final termo = busca?.trim() ?? '';
    final dados = await _requisitar(
      'GET',
      '/pacientes',
      consulta: termo.isEmpty ? null : <String, String>{'busca': termo},
    );
    return _comoLista(dados).map(Paciente.fromJson).toList();
  }

  /// Busca um paciente pelo id.
  Future<Paciente> buscarPaciente(String id) async {
    final dados = await _requisitar('GET', '/pacientes/${_codificar(id)}');
    return Paciente.fromJson(_comoObjeto(dados));
  }

  /// Cadastra um paciente novo e devolve o paciente salvo (com id).
  Future<Paciente> criarPaciente(Paciente paciente) async {
    final dados = await _requisitar(
      'POST',
      '/pacientes',
      corpo: paciente.toJsonEnvio(),
    );
    return Paciente.fromJson(_comoObjeto(dados));
  }

  /// Salva as alterações de um paciente existente.
  Future<Paciente> atualizarPaciente(Paciente paciente) async {
    if (paciente.id.isEmpty) {
      throw const ApiException('Paciente sem identificador para atualizar.');
    }
    final dados = await _requisitar(
      'PUT',
      '/pacientes/${_codificar(paciente.id)}',
      corpo: paciente.toJsonEnvio(),
    );
    return Paciente.fromJson(_comoObjeto(dados));
  }

  /// Exclui o paciente e todas as anotações dele.
  Future<void> excluirPaciente(String id) async {
    await _requisitar('DELETE', '/pacientes/${_codificar(id)}');
  }

  // ---------------------------------------------------------------------------
  // Anotações
  // ---------------------------------------------------------------------------

  /// Lista as anotações do paciente, da mais recente para a mais antiga.
  Future<List<Anotacao>> listarAnotacoes(String pacienteId) async {
    final dados = await _requisitar(
      'GET',
      '/pacientes/${_codificar(pacienteId)}/anotacoes',
    );
    return _comoLista(dados).map(Anotacao.fromJson).toList();
  }

  /// Cria uma anotação. [data] no formato "YYYY-MM-DD" (padrão: hoje).
  Future<Anotacao> criarAnotacao(
    String pacienteId,
    String texto, {
    String? data,
  }) async {
    final dados = await _requisitar(
      'POST',
      '/pacientes/${_codificar(pacienteId)}/anotacoes',
      corpo: <String, dynamic>{
        'texto': texto.trim(),
        if (data != null) 'data': data,
      },
    );
    return Anotacao.fromJson(_comoObjeto(dados));
  }

  /// Exclui uma anotação do paciente.
  Future<void> excluirAnotacao(String pacienteId, String anotacaoId) async {
    await _requisitar(
      'DELETE',
      '/pacientes/${_codificar(pacienteId)}/anotacoes/${_codificar(anotacaoId)}',
    );
  }

  // ---------------------------------------------------------------------------
  // Comunicação HTTP
  // ---------------------------------------------------------------------------

  String get _base {
    var base = apiBaseUrl.trim();
    while (base.endsWith('/')) {
      base = base.substring(0, base.length - 1);
    }
    return base;
  }

  String _codificar(String parte) => Uri.encodeComponent(parte);

  void _limparSessao() {
    _token = null;
    _usuario = null;
  }

  /// Faz a requisição e devolve o JSON da resposta (ou null se vier vazia).
  ///
  /// Lança [ApiException] em qualquer erro e [SessaoExpiradaException]
  /// quando a API responde 401 numa rota que exige login.
  Future<Object?> _requisitar(
    String metodo,
    String caminho, {
    Map<String, String>? consulta,
    Object? corpo,
    bool autenticada = true,
  }) async {
    var uri = Uri.parse('$_base$caminho');
    if (consulta != null && consulta.isNotEmpty) {
      uri = uri.replace(queryParameters: consulta);
    }

    final cabecalhos = <String, String>{'Accept': 'application/json'};
    final token = _token;
    if (autenticada && token != null) {
      cabecalhos['Authorization'] = 'Bearer $token';
    }
    String? corpoJson;
    if (corpo != null) {
      cabecalhos['Content-Type'] = 'application/json; charset=utf-8';
      corpoJson = jsonEncode(corpo);
    }

    final resposta = await _enviar(metodo, uri, cabecalhos, corpoJson);

    final texto = utf8.decode(resposta.bodyBytes, allowMalformed: true);
    Object? dados;
    if (texto.trim().isNotEmpty) {
      try {
        dados = jsonDecode(texto);
      } on FormatException {
        dados = null;
      }
    }

    final status = resposta.statusCode;
    if (status >= 200 && status < 300) return dados;

    final mensagemApi = _extrairErro(dados);
    if (status == 401) {
      if (!autenticada) {
        // Login recusado: e-mail ou senha errados (não é sessão expirada).
        throw ApiException(mensagemApi ?? 'E-mail ou senha incorretos.', 401);
      }
      _limparSessao();
      throw SessaoExpiradaException(mensagemApi ?? mensagemSessaoExpirada);
    }
    throw ApiException(mensagemApi ?? _mensagemPorStatus(status), status);
  }

  /// Envia a requisição com tempo limite e transforma falhas de rede em
  /// [ApiException] com mensagem amigável.
  Future<http.Response> _enviar(
    String metodo,
    Uri uri,
    Map<String, String> cabecalhos,
    String? corpoJson,
  ) async {
    try {
      final Future<http.Response> envio = switch (metodo) {
        'GET' => _cliente.get(uri, headers: cabecalhos),
        'POST' => _cliente.post(uri, headers: cabecalhos, body: corpoJson),
        'PUT' => _cliente.put(uri, headers: cabecalhos, body: corpoJson),
        'DELETE' => _cliente.delete(uri, headers: cabecalhos),
        _ => throw ArgumentError.value(
            metodo, 'metodo', 'Método HTTP não suportado'),
      };
      return await envio.timeout(_tempoLimite);
    } on TimeoutException {
      throw const ApiException(_mensagemTempoEsgotado);
    } on http.ClientException {
      throw const ApiException(_mensagemSemConexao);
    } on Exception {
      throw const ApiException(_mensagemSemConexao);
    }
  }

  String? _extrairErro(Object? dados) {
    if (dados is Map) {
      final erro = dados['erro'];
      if (erro is String && erro.trim().isNotEmpty) return erro;
    }
    return null;
  }

  String _mensagemPorStatus(int status) {
    if (status == 400) {
      return 'Dados inválidos. Confira as informações e tente novamente.';
    }
    if (status == 404) return 'Registro não encontrado.';
    if (status >= 500) {
      return 'Erro no servidor. Tente novamente em instantes.';
    }
    return 'Erro inesperado na comunicação com o servidor (código $status).';
  }

  Map<String, dynamic> _comoObjeto(Object? dados) {
    if (dados is Map<String, dynamic>) return dados;
    throw const ApiException(_mensagemRespostaInvalida);
  }

  List<Map<String, dynamic>> _comoLista(Object? dados) {
    if (dados is! List) throw const ApiException(_mensagemRespostaInvalida);
    return dados.whereType<Map<String, dynamic>>().toList();
  }
}
