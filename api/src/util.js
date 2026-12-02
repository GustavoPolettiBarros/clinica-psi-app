// Funções utilitárias compartilhadas pela API e pelos scripts.

// Erro "esperado" da API: vira uma resposta HTTP {"erro": "..."} com o status indicado.
export class ErroApi extends Error {
  constructor(status, mensagem) {
    super(mensagem);
    this.name = 'ErroApi';
    this.status = status;
  }
}

// Fuso usado para calcular "hoje" (data padrão das anotações).
// Pode ser trocado pela variável de ambiente FUSO_HORARIO.
const FUSO = process.env.FUSO_HORARIO || 'America/Sao_Paulo';

// Data de hoje no formato AAAA-MM-DD, no fuso da clínica.
export function hojeISO(agora = new Date()) {
  const partes = new Intl.DateTimeFormat('en-CA', {
    timeZone: FUSO,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).formatToParts(agora);
  const valor = (tipo) => partes.find((p) => p.type === tipo).value;
  return `${valor('year')}-${valor('month')}-${valor('day')}`;
}

// Data e hora atuais em ISO 8601 (UTC).
export function agoraISO() {
  return new Date().toISOString();
}

// Confere se o texto está no formato AAAA-MM-DD e é uma data que existe no calendário.
export function dataValida(texto) {
  if (typeof texto !== 'string') return false;
  const partes = /^(\d{4})-(\d{2})-(\d{2})$/.exec(texto);
  if (!partes) return false;
  const ano = Number(partes[1]);
  const mes = Number(partes[2]);
  const dia = Number(partes[3]);
  const data = new Date(Date.UTC(ano, mes - 1, dia));
  return (
    data.getUTCFullYear() === ano &&
    data.getUTCMonth() === mes - 1 &&
    data.getUTCDate() === dia
  );
}

// Deixa o texto em minúsculas, sem acentos e com espaços simples (usado na busca).
export function normalizarTexto(texto) {
  return String(texto ?? '')
    .normalize('NFD')
    .replace(/\p{M}/gu, '')
    .toLowerCase()
    .replace(/\s+/g, ' ')
    .trim();
}
