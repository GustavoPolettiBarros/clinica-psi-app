// Cadastro de usuários da equipe (profissionais e recepção).

import { randomUUID } from 'node:crypto';
import { gerarHashSenha } from './auth.js';
import { ErroApi, agoraISO } from './util.js';

export const TAMANHO_MINIMO_SENHA = 6;

export function normalizarEmail(email) {
  return String(email ?? '').trim().toLowerCase();
}

// Dados do usuário que podem sair na API (nunca o hash da senha).
export function usuarioPublico(usuario) {
  return { id: usuario.id, nome: usuario.nome, email: usuario.email };
}

// Cria um usuário. Lança ErroApi(400) para dados inválidos e ErroApi(409) se o e-mail já existe.
export async function criarUsuario(banco, { nome, email, senha }) {
  const nomeLimpo = typeof nome === 'string' ? nome.trim().replace(/\s+/g, ' ') : '';
  const emailLimpo = normalizarEmail(email);

  if (!nomeLimpo) throw new ErroApi(400, 'O nome do usuário é obrigatório.');
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(emailLimpo)) {
    throw new ErroApi(400, 'Informe um e-mail válido para o usuário.');
  }
  if (typeof senha !== 'string' || senha.length < TAMANHO_MINIMO_SENHA) {
    throw new ErroApi(400, `A senha precisa ter no mínimo ${TAMANHO_MINIMO_SENHA} caracteres.`);
  }

  const senhaHash = await gerarHashSenha(senha);

  return banco.transacao((dados) => {
    if (dados.usuarios.some((u) => u.email === emailLimpo)) {
      throw new ErroApi(409, `Já existe um usuário com o e-mail ${emailLimpo}.`);
    }
    const usuario = {
      id: randomUUID(),
      nome: nomeLimpo,
      email: emailLimpo,
      senhaHash,
      criadoEm: agoraISO(),
    };
    dados.usuarios.push(usuario);
    return usuarioPublico(usuario);
  });
}
