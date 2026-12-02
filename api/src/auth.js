// Senhas (scrypt + salt) e tokens de sessão.

import { scrypt, randomBytes, timingSafeEqual, createHash } from 'node:crypto';
import { promisify } from 'node:util';

const scryptAsync = promisify(scrypt);

// Parâmetros do scrypt. Ficam gravados junto com o hash para permitir ajuste no futuro.
const PARAMETROS = { N: 16384, r: 8, p: 1 };
const TAMANHO_CHAVE = 64;

// Validade da sessão: 12 horas.
export const VALIDADE_SESSAO_MS = 12 * 60 * 60 * 1000;

// Gera o hash da senha no formato scrypt$N$r$p$salt$hash (salt e hash em hex).
export async function gerarHashSenha(senha) {
  const salt = randomBytes(16);
  const chave = await scryptAsync(senha, salt, TAMANHO_CHAVE, PARAMETROS);
  const { N, r, p } = PARAMETROS;
  return `scrypt$${N}$${r}$${p}$${salt.toString('hex')}$${chave.toString('hex')}`;
}

// Hash de uma senha aleatória, usado quando o e-mail não existe. Assim o tempo de
// resposta é parecido nos dois casos e não dá para descobrir quais e-mails existem.
let hashFicticio;
async function obterHashFicticio() {
  hashFicticio ??= gerarHashSenha(randomBytes(16).toString('hex'));
  return hashFicticio;
}

// Confere a senha com o hash armazenado (comparação em tempo constante).
// Se armazenado for vazio, faz o cálculo mesmo assim e devolve false.
export async function verificarSenha(senha, armazenado) {
  const hash = armazenado || (await obterHashFicticio());
  const partes = String(hash).split('$');
  if (partes.length !== 6 || partes[0] !== 'scrypt') return false;

  const [, N, r, p, saltHex, chaveHex] = partes;
  const esperado = Buffer.from(chaveHex, 'hex');
  const calculado = await scryptAsync(String(senha), Buffer.from(saltHex, 'hex'), esperado.length, {
    N: Number(N),
    r: Number(r),
    p: Number(p),
  });
  const confere = esperado.length === calculado.length && timingSafeEqual(esperado, calculado);
  return Boolean(armazenado) && confere;
}

// Token de sessão: 32 bytes aleatórios em hex (64 caracteres).
export function gerarToken() {
  return randomBytes(32).toString('hex');
}

// No banco fica só o SHA-256 do token: se o arquivo vazar, os tokens não servem.
export function hashToken(token) {
  return createHash('sha256').update(String(token)).digest('hex');
}
