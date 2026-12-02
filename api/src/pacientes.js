// Regras de negócio de pacientes e anotações (validação, criação, busca e ordenação).

import { randomUUID } from 'node:crypto';
import { ErroApi, agoraISO, dataValida, hojeISO, normalizarTexto } from './util.js';

// Campos de texto opcionais do paciente e o tamanho máximo de cada um.
const CAMPOS_TEXTO = {
  telefone: 40,
  email: 200,
  contatoEmergencia: 300,
  observacoes: 10_000,
};
const TAMANHO_MAXIMO_NOME = 150;
const TAMANHO_MAXIMO_ANOTACAO = 20_000;

const colador = new Intl.Collator('pt-BR', { sensitivity: 'base', numeric: true });

function textoOpcional(valor, campo, tamanhoMaximo) {
  if (valor === undefined || valor === null) return null;
  if (typeof valor !== 'string') throw new ErroApi(400, `O campo "${campo}" deve ser texto.`);
  const limpo = valor.trim();
  if (limpo.length > tamanhoMaximo) {
    throw new ErroApi(400, `O campo "${campo}" pode ter no máximo ${tamanhoMaximo} caracteres.`);
  }
  return limpo === '' ? null : limpo;
}

// Valida o corpo de criação (POST) ou edição (PUT) de paciente e devolve todos os
// campos editáveis. O PUT substitui o cadastro inteiro, com as mesmas regras do POST:
// "nome" é obrigatório e os campos opcionais ausentes, null ou "" viram null.
export function validarPaciente(corpo) {
  const campos = {};

  const nome = corpo.nome;
  if (nome !== undefined && nome !== null && typeof nome !== 'string') {
    throw new ErroApi(400, 'O campo "nome" deve ser texto.');
  }
  const nomeLimpo = (nome ?? '').trim().replace(/\s+/g, ' ');
  if (!nomeLimpo) throw new ErroApi(400, 'O nome do paciente é obrigatório.');
  if (nomeLimpo.length > TAMANHO_MAXIMO_NOME) {
    throw new ErroApi(400, `O nome pode ter no máximo ${TAMANHO_MAXIMO_NOME} caracteres.`);
  }
  campos.nome = nomeLimpo;

  const data = corpo.dataNascimento;
  if (data === undefined || data === null || data === '') {
    campos.dataNascimento = null;
  } else if (typeof data === 'string' && dataValida(data.trim())) {
    campos.dataNascimento = data.trim();
  } else {
    throw new ErroApi(400, 'Data de nascimento inválida. Use o formato AAAA-MM-DD.');
  }

  for (const [campo, tamanho] of Object.entries(CAMPOS_TEXTO)) {
    campos[campo] = textoOpcional(corpo[campo], campo, tamanho);
  }

  return campos;
}

export function novoPaciente(campos) {
  const agora = agoraISO();
  return {
    id: randomUUID(),
    nome: campos.nome,
    dataNascimento: campos.dataNascimento ?? null,
    telefone: campos.telefone ?? null,
    email: campos.email ?? null,
    contatoEmergencia: campos.contatoEmergencia ?? null,
    observacoes: campos.observacoes ?? null,
    criadoEm: agora,
    atualizadoEm: agora,
  };
}

// Busca por nome, telefone ou e-mail, sem diferenciar maiúsculas e acentos.
// Se o termo for só número de telefone, compara apenas os dígitos
// (assim "11999990000" encontra "(11) 99999-0000").
export function pacienteCorresponde(paciente, busca) {
  const termo = normalizarTexto(busca);
  if (!termo) return true;

  const campos = [paciente.nome, paciente.telefone, paciente.email];
  if (campos.some((campo) => campo && normalizarTexto(campo).includes(termo))) return true;

  const digitos = busca.replace(/\D/g, '');
  if (paciente.telefone && digitos.length >= 3 && /^[\d\s().+-]+$/.test(busca)) {
    return paciente.telefone.replace(/\D/g, '').includes(digitos);
  }
  return false;
}

// Ordem alfabética por nome, sem diferenciar maiúsculas e acentos.
export function compararPacientes(a, b) {
  return (
    colador.compare(a.nome, b.nome) ||
    String(a.criadoEm).localeCompare(String(b.criadoEm)) ||
    String(a.id).localeCompare(String(b.id))
  );
}

// Valida o corpo de uma nova anotação. Data padrão: hoje.
export function validarAnotacao(corpo) {
  const texto = corpo.texto;
  if (texto !== undefined && texto !== null && typeof texto !== 'string') {
    throw new ErroApi(400, 'O campo "texto" deve ser texto.');
  }
  const textoLimpo = (texto ?? '').trim();
  if (!textoLimpo) throw new ErroApi(400, 'O texto da anotação é obrigatório.');
  if (textoLimpo.length > TAMANHO_MAXIMO_ANOTACAO) {
    throw new ErroApi(400, `A anotação pode ter no máximo ${TAMANHO_MAXIMO_ANOTACAO} caracteres.`);
  }

  let data = corpo.data;
  if (data === undefined || data === null || data === '') {
    data = hojeISO();
  } else if (typeof data === 'string' && dataValida(data.trim())) {
    data = data.trim();
  } else {
    throw new ErroApi(400, 'Data da anotação inválida. Use o formato AAAA-MM-DD.');
  }

  return { texto: textoLimpo, data };
}

export function novaAnotacao({ pacienteId, texto, data, autor }) {
  return {
    id: randomUUID(),
    pacienteId,
    data,
    texto,
    autor,
    criadoEm: agoraISO(),
  };
}

// Anotações do paciente, da mais recente para a mais antiga (data e depois criadoEm).
// Em empate total, a gravada por último vem primeiro.
export function anotacoesDoPaciente(anotacoes, pacienteId) {
  return anotacoes
    .map((anotacao, posicao) => ({ anotacao, posicao }))
    .filter(({ anotacao }) => anotacao.pacienteId === pacienteId)
    .sort(
      (a, b) =>
        b.anotacao.data.localeCompare(a.anotacao.data) ||
        String(b.anotacao.criadoEm).localeCompare(String(a.anotacao.criadoEm)) ||
        b.posicao - a.posicao,
    )
    .map(({ anotacao }) => anotacao);
}
