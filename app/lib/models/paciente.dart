import '../utils/datas.dart';
import '../utils/json.dart';

/// Paciente da clínica, no mesmo formato usado pela API.
///
/// A classe é imutável: para alterar um paciente, crie outro objeto com os
/// novos valores.
class Paciente {
  const Paciente({
    required this.nome,
    this.id = '',
    this.dataNascimento,
    this.telefone,
    this.email,
    this.contatoEmergencia,
    this.observacoes,
    this.criadoEm,
    this.atualizadoEm,
  });

  /// Identificador (uuid) gerado pela API. Fica vazio em um paciente novo,
  /// que ainda não foi salvo.
  final String id;
  final String nome;

  /// Data de nascimento no formato "YYYY-MM-DD" (ou null).
  final String? dataNascimento;
  final String? telefone;
  final String? email;
  final String? contatoEmergencia;
  final String? observacoes;

  /// Data e hora de criação (ISO 8601), preenchida pela API.
  final String? criadoEm;

  /// Data e hora da última alteração (ISO 8601), preenchida pela API.
  final String? atualizadoEm;

  factory Paciente.fromJson(Map<String, dynamic> json) {
    return Paciente(
      id: textoOuNull(json['id']) ?? '',
      nome: textoOuNull(json['nome']) ?? '',
      dataNascimento: textoOuNull(json['dataNascimento']),
      telefone: textoOuNull(json['telefone']),
      email: textoOuNull(json['email']),
      contatoEmergencia: textoOuNull(json['contatoEmergencia']),
      observacoes: textoOuNull(json['observacoes']),
      criadoEm: textoOuNull(json['criadoEm']),
      atualizadoEm: textoOuNull(json['atualizadoEm']),
    );
  }

  /// Objeto completo, igual ao que a API devolve.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'nome': nome,
      'dataNascimento': dataNascimento,
      'telefone': telefone,
      'email': email,
      'contatoEmergencia': contatoEmergencia,
      'observacoes': observacoes,
      'criadoEm': criadoEm,
      'atualizadoEm': atualizadoEm,
    };
  }

  /// Corpo enviado à API ao criar ou editar: só os campos que o usuário
  /// preenche (sem id, criadoEm e atualizadoEm, que a API controla).
  Map<String, dynamic> toJsonEnvio() {
    return <String, dynamic>{
      'nome': nome.trim(),
      'dataNascimento': dataNascimento,
      'telefone': telefone,
      'email': email,
      'contatoEmergencia': contatoEmergencia,
      'observacoes': observacoes,
    };
  }

  /// Data de nascimento no padrão brasileiro (dd/mm/aaaa) ou "" se não houver.
  String get dataNascimentoFormatada => formatarDataBr(dataNascimento);

  /// Idade hoje, em anos completos (null se não houver data de nascimento).
  int? get idade => calcularIdade(dataNascimento);

  /// Idade em uma data específica (útil para testes).
  int? idadeEm(DateTime referencia) =>
      calcularIdade(dataNascimento, referencia: referencia);

  /// Iniciais do primeiro e do último nome, para o avatar (ex.: "MS").
  String get iniciais {
    final partes = nome
        .trim()
        .split(RegExp(r'\s+'))
        .where((parte) => parte.isNotEmpty)
        .toList();
    if (partes.isEmpty) return '?';
    final primeira = partes.first.substring(0, 1);
    final ultima = partes.length > 1 ? partes.last.substring(0, 1) : '';
    return '$primeira$ultima'.toUpperCase();
  }

  @override
  String toString() => 'Paciente($id, $nome)';
}
