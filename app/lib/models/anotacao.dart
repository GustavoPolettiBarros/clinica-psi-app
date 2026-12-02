import '../utils/datas.dart';
import '../utils/json.dart';

/// Anotação de sessão de um paciente, no mesmo formato usado pela API.
class Anotacao {
  const Anotacao({
    required this.id,
    required this.pacienteId,
    required this.data,
    required this.texto,
    required this.autor,
    this.criadoEm,
  });

  /// Identificador (uuid) gerado pela API.
  final String id;
  final String pacienteId;

  /// Data da sessão no formato "YYYY-MM-DD".
  final String data;
  final String texto;

  /// Nome do usuário que escreveu a anotação.
  final String autor;

  /// Data e hora em que a anotação foi gravada (ISO 8601).
  final String? criadoEm;

  factory Anotacao.fromJson(Map<String, dynamic> json) {
    return Anotacao(
      id: textoOuNull(json['id']) ?? '',
      pacienteId: textoOuNull(json['pacienteId']) ?? '',
      data: textoOuNull(json['data']) ?? '',
      texto: json['texto']?.toString() ?? '',
      autor: textoOuNull(json['autor']) ?? '',
      criadoEm: textoOuNull(json['criadoEm']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'pacienteId': pacienteId,
      'data': data,
      'texto': texto,
      'autor': autor,
      'criadoEm': criadoEm,
    };
  }

  /// Data da sessão no padrão brasileiro (dd/mm/aaaa).
  String get dataFormatada => formatarDataBr(data);

  /// Data e horário em que a anotação foi salva ("dd/mm/aaaa às HH:mm").
  ///
  /// Se a API não mandar o horário (criadoEm), mostra só a data da sessão.
  String get dataHoraFormatada {
    final comHora = formatarInstanteComHoraBr(criadoEm);
    return comHora.isNotEmpty ? comHora : dataFormatada;
  }

  @override
  String toString() => 'Anotacao($id, $data)';
}
