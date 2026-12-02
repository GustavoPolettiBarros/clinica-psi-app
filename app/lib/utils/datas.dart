// Funções de data usadas no app.
//
// A API trabalha com datas no formato YYYY-MM-DD (ex.: 2026-03-07) e o app
// mostra para o usuário no padrão brasileiro dd/mm/aaaa (ex.: 07/03/2026).

final RegExp _formatoIso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

/// Converte um texto "YYYY-MM-DD" em [DateTime] (meia-noite, horário local).
///
/// Retorna null se o texto estiver vazio, em outro formato ou se a data não
/// existir no calendário (ex.: 2023-02-30).
DateTime? lerDataIso(String? valor) {
  if (valor == null) return null;
  final resultado = _formatoIso.firstMatch(valor.trim());
  if (resultado == null) return null;

  final ano = int.parse(resultado.group(1)!);
  final mes = int.parse(resultado.group(2)!);
  final dia = int.parse(resultado.group(3)!);
  final data = DateTime(ano, mes, dia);

  // O DateTime "corrige" datas impossíveis (30/02 vira 02/03); aqui recusamos.
  if (data.year != ano || data.month != mes || data.day != dia) return null;
  return data;
}

/// Converte um [DateTime] para o texto "YYYY-MM-DD" usado pela API.
String dataParaIso(DateTime data) {
  final ano = data.year.toString().padLeft(4, '0');
  return '$ano-${_doisDigitos(data.month)}-${_doisDigitos(data.day)}';
}

/// Formata um [DateTime] como dd/mm/aaaa.
String formatarDateTimeBr(DateTime data) {
  final ano = data.year.toString().padLeft(4, '0');
  return '${_doisDigitos(data.day)}/${_doisDigitos(data.month)}/$ano';
}

/// Converte "YYYY-MM-DD" para dd/mm/aaaa.
///
/// Retorna "" quando não há data e o próprio texto recebido quando ele não
/// está no formato esperado (para não esconder a informação do usuário).
String formatarDataBr(String? iso) {
  if (iso == null || iso.trim().isEmpty) return '';
  final data = lerDataIso(iso);
  if (data == null) return iso;
  return formatarDateTimeBr(data);
}

/// Formata um instante ISO 8601 completo (ex.: criadoEm) como dd/mm/aaaa,
/// no fuso horário do aparelho. Retorna "" se o valor for inválido.
String formatarInstanteBr(String? isoCompleto) {
  if (isoCompleto == null) return '';
  final instante = DateTime.tryParse(isoCompleto);
  if (instante == null) return '';
  return formatarDateTimeBr(instante.toLocal());
}

/// Formata um instante ISO 8601 completo (ex.: criadoEm) como
/// "dd/mm/aaaa às HH:mm", no fuso horário do aparelho.
/// Retorna "" se o valor for inválido.
String formatarInstanteComHoraBr(String? isoCompleto) {
  if (isoCompleto == null) return '';
  final instante = DateTime.tryParse(isoCompleto);
  if (instante == null) return '';
  final local = instante.toLocal();
  final hora = '${_doisDigitos(local.hour)}:${_doisDigitos(local.minute)}';
  return '${formatarDateTimeBr(local)} às $hora';
}

/// Calcula a idade em anos completos a partir da data de nascimento
/// "YYYY-MM-DD".
///
/// [referencia] é o dia usado no cálculo (padrão: hoje). Retorna null se não
/// houver data válida ou se a data de nascimento estiver no futuro.
int? calcularIdade(String? dataNascimentoIso, {DateTime? referencia}) {
  final nascimento = lerDataIso(dataNascimentoIso);
  if (nascimento == null) return null;

  final hoje = referencia ?? DateTime.now();
  var idade = hoje.year - nascimento.year;
  final aindaNaoFezAniversario = hoje.month < nascimento.month ||
      (hoje.month == nascimento.month && hoje.day < nascimento.day);
  if (aindaNaoFezAniversario) idade--;

  return idade < 0 ? null : idade;
}

/// Texto da idade com singular e plural corretos: "1 ano", "34 anos".
String textoIdade(int idade) => idade == 1 ? '1 ano' : '$idade anos';

String _doisDigitos(int numero) => numero.toString().padLeft(2, '0');
