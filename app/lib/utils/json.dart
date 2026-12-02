// Funções auxiliares para ler valores vindos do JSON da API.

/// Lê um valor do JSON como texto.
///
/// Retorna null quando o valor não existe ou é um texto vazio, para que os
/// campos opcionais fiquem sempre como null em vez de "".
String? textoOuNull(Object? valor) {
  if (valor == null) return null;
  final texto = valor.toString();
  if (texto.trim().isEmpty) return null;
  return texto;
}
