// Rotas HTTP da API. Todas as respostas são JSON em UTF-8 e os erros seguem
// o formato {"erro": "mensagem em português"}.

import { hashToken, gerarToken, verificarSenha, VALIDADE_SESSAO_MS } from './auth.js';
import { normalizarEmail, usuarioPublico } from './usuarios.js';
import {
  validarPaciente,
  novoPaciente,
  pacienteCorresponde,
  compararPacientes,
  validarAnotacao,
  novaAnotacao,
  anotacoesDoPaciente,
} from './pacientes.js';
import { ErroApi } from './util.js';

const LIMITE_CORPO_BYTES = 1024 * 1024; // 1 MB

const MENSAGEM_SESSAO_INVALIDA = 'Sessão inválida ou expirada. Faça login novamente.';
const MENSAGEM_PACIENTE_NAO_ENCONTRADO = 'Paciente não encontrado.';
const MENSAGEM_ANOTACAO_NAO_ENCONTRADA = 'Anotação não encontrada.';

// ---------- Respostas ----------

function definirCabecalhosPadrao(res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Headers', 'Authorization, Content-Type');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS');
  res.setHeader('Access-Control-Max-Age', '86400');
  // Dados de saúde: nada de cache em navegador ou proxy.
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('X-Content-Type-Options', 'nosniff');
}

function enviarJson(res, status, corpo) {
  const texto = JSON.stringify(corpo);
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Content-Length': Buffer.byteLength(texto),
  });
  res.end(texto);
}

function enviarVazio(res, status = 204) {
  res.writeHead(status);
  res.end();
}

// ---------- Leitura do corpo ----------

function interpretarJson(buffer) {
  let texto = buffer.toString('utf8');
  if (texto.charCodeAt(0) === 0xfeff) texto = texto.slice(1);
  if (texto.trim() === '') return {};

  let corpo;
  try {
    corpo = JSON.parse(texto);
  } catch {
    throw new ErroApi(400, 'O corpo da requisição não é um JSON válido.');
  }
  if (!corpo || typeof corpo !== 'object' || Array.isArray(corpo)) {
    throw new ErroApi(400, 'O corpo da requisição deve ser um objeto JSON.');
  }
  return corpo;
}

function lerCorpoJson(req) {
  const tamanhoDeclarado = Number(req.headers['content-length']);
  if (tamanhoDeclarado > LIMITE_CORPO_BYTES) {
    return Promise.reject(new ErroApi(413, 'O conteúdo enviado é grande demais.'));
  }

  return new Promise((resolve, reject) => {
    const partes = [];
    let tamanho = 0;
    let excedeu = false;

    req.on('data', (parte) => {
      if (excedeu) return;
      tamanho += parte.length;
      if (tamanho > LIMITE_CORPO_BYTES) {
        excedeu = true;
        partes.length = 0;
        reject(new ErroApi(413, 'O conteúdo enviado é grande demais.'));
        return;
      }
      partes.push(parte);
    });
    req.on('end', () => {
      if (excedeu) return;
      try {
        resolve(interpretarJson(Buffer.concat(partes)));
      } catch (erro) {
        reject(erro);
      }
    });
    req.on('error', reject);
  });
}

// ---------- Autenticação ----------

function extrairToken(req) {
  const cabecalho = String(req.headers.authorization ?? '').trim();
  const partes = /^Bearer\s+(\S+)$/i.exec(cabecalho);
  return partes ? partes[1] : null;
}

async function autenticar(req, banco) {
  const token = extrairToken(req);
  if (!token) throw new ErroApi(401, MENSAGEM_SESSAO_INVALIDA);

  const dados = await banco.ler();
  const tokenHash = hashToken(token);
  const sessao = dados.sessoes.find((s) => s.tokenHash === tokenHash);
  if (!sessao || !(Date.parse(sessao.expiraEm) > Date.now())) {
    throw new ErroApi(401, MENSAGEM_SESSAO_INVALIDA);
  }
  const usuario = dados.usuarios.find((u) => u.id === sessao.usuarioId);
  if (!usuario) throw new ErroApi(401, MENSAGEM_SESSAO_INVALIDA);

  return { tokenHash, usuario };
}

// ---------- Tratadores ----------

async function saude({ res }) {
  enviarJson(res, 200, { status: 'ok' });
}

async function login({ req, res, banco }) {
  const corpo = await lerCorpoJson(req);
  const email = normalizarEmail(corpo.email);
  const senha = typeof corpo.senha === 'string' ? corpo.senha : '';
  if (!email || !senha) throw new ErroApi(400, 'Informe o e-mail e a senha.');

  const dados = await banco.ler();
  const usuario = dados.usuarios.find((u) => u.email === email);
  const senhaConfere = await verificarSenha(senha, usuario?.senhaHash);
  if (!usuario || !senhaConfere) throw new ErroApi(401, 'E-mail ou senha incorretos.');

  const token = gerarToken();
  const agora = Date.now();
  await banco.transacao((d) => {
    // Aproveita para limpar sessões vencidas.
    d.sessoes = d.sessoes.filter((s) => Date.parse(s.expiraEm) > agora);
    d.sessoes.push({
      tokenHash: hashToken(token),
      usuarioId: usuario.id,
      criadoEm: new Date(agora).toISOString(),
      expiraEm: new Date(agora + VALIDADE_SESSAO_MS).toISOString(),
    });
  });

  enviarJson(res, 200, { token, usuario: usuarioPublico(usuario) });
}

async function logout({ res, banco, sessao }) {
  await banco.transacao((d) => {
    d.sessoes = d.sessoes.filter((s) => s.tokenHash !== sessao.tokenHash);
  });
  enviarVazio(res, 204);
}

async function listarPacientes({ res, url, banco }) {
  const busca = (url.searchParams.get('busca') ?? '').trim();
  const dados = await banco.ler();
  const lista = busca
    ? dados.pacientes.filter((p) => pacienteCorresponde(p, busca))
    : [...dados.pacientes];
  lista.sort(compararPacientes);
  enviarJson(res, 200, lista);
}

async function criarPaciente({ req, res, banco }) {
  const corpo = await lerCorpoJson(req);
  const paciente = novoPaciente(validarPaciente(corpo));
  await banco.transacao((d) => {
    d.pacientes.push(paciente);
  });
  enviarJson(res, 201, paciente);
}

async function obterPaciente({ res, params, banco }) {
  const dados = await banco.ler();
  const paciente = dados.pacientes.find((p) => p.id === params.id);
  if (!paciente) throw new ErroApi(404, MENSAGEM_PACIENTE_NAO_ENCONTRADO);
  enviarJson(res, 200, paciente);
}

// PUT substitui o cadastro inteiro (mesmos campos e regras do POST).
async function atualizarPaciente({ req, res, params, banco }) {
  const corpo = await lerCorpoJson(req);
  const campos = validarPaciente(corpo);
  const atualizado = await banco.transacao((d) => {
    const paciente = d.pacientes.find((p) => p.id === params.id);
    if (!paciente) throw new ErroApi(404, MENSAGEM_PACIENTE_NAO_ENCONTRADO);
    Object.assign(paciente, campos, { atualizadoEm: new Date().toISOString() });
    return { ...paciente };
  });
  enviarJson(res, 200, atualizado);
}

async function excluirPaciente({ res, params, banco }) {
  await banco.transacao((d) => {
    const posicao = d.pacientes.findIndex((p) => p.id === params.id);
    if (posicao === -1) throw new ErroApi(404, MENSAGEM_PACIENTE_NAO_ENCONTRADO);
    d.pacientes.splice(posicao, 1);
    // As anotações do paciente vão junto.
    d.anotacoes = d.anotacoes.filter((a) => a.pacienteId !== params.id);
  });
  enviarVazio(res, 204);
}

async function listarAnotacoes({ res, params, banco }) {
  const dados = await banco.ler();
  if (!dados.pacientes.some((p) => p.id === params.id)) {
    throw new ErroApi(404, MENSAGEM_PACIENTE_NAO_ENCONTRADO);
  }
  enviarJson(res, 200, anotacoesDoPaciente(dados.anotacoes, params.id));
}

async function criarAnotacao({ req, res, params, banco, sessao }) {
  const corpo = await lerCorpoJson(req);
  const { texto, data } = validarAnotacao(corpo);
  const anotacao = await banco.transacao((d) => {
    if (!d.pacientes.some((p) => p.id === params.id)) {
      throw new ErroApi(404, MENSAGEM_PACIENTE_NAO_ENCONTRADO);
    }
    const nova = novaAnotacao({ pacienteId: params.id, texto, data, autor: sessao.usuario.nome });
    d.anotacoes.push(nova);
    return nova;
  });
  enviarJson(res, 201, anotacao);
}

async function excluirAnotacao({ res, params, banco }) {
  await banco.transacao((d) => {
    if (!d.pacientes.some((p) => p.id === params.id)) {
      throw new ErroApi(404, MENSAGEM_PACIENTE_NAO_ENCONTRADO);
    }
    const posicao = d.anotacoes.findIndex(
      (a) => a.id === params.anotacaoId && a.pacienteId === params.id,
    );
    if (posicao === -1) throw new ErroApi(404, MENSAGEM_ANOTACAO_NAO_ENCONTRADA);
    d.anotacoes.splice(posicao, 1);
  });
  enviarVazio(res, 204);
}

// ---------- Tabela de rotas ----------

const ROTAS = [
  ['GET', '/health', false, saude],
  ['POST', '/auth/login', false, login],
  ['POST', '/auth/logout', true, logout],
  ['GET', '/pacientes', true, listarPacientes],
  ['POST', '/pacientes', true, criarPaciente],
  ['GET', '/pacientes/:id', true, obterPaciente],
  ['PUT', '/pacientes/:id', true, atualizarPaciente],
  ['DELETE', '/pacientes/:id', true, excluirPaciente],
  ['GET', '/pacientes/:id/anotacoes', true, listarAnotacoes],
  ['POST', '/pacientes/:id/anotacoes', true, criarAnotacao],
  ['DELETE', '/pacientes/:id/anotacoes/:anotacaoId', true, excluirAnotacao],
].map(([metodo, caminho, autenticada, tratar]) => ({
  metodo,
  partes: caminho.split('/').filter(Boolean),
  autenticada,
  tratar,
}));

function separarCaminho(pathname) {
  try {
    return pathname.split('/').filter(Boolean).map((parte) => decodeURIComponent(parte));
  } catch {
    return null; // codificação inválida na URL
  }
}

function encontrarRota(metodo, partes) {
  if (!partes) return null;
  for (const rota of ROTAS) {
    if (rota.metodo !== metodo || rota.partes.length !== partes.length) continue;
    const params = {};
    const confere = rota.partes.every((parte, i) => {
      if (parte.startsWith(':')) {
        params[parte.slice(1)] = partes[i];
        return true;
      }
      return parte === partes[i];
    });
    if (confere) return { ...rota, params };
  }
  return null;
}

// Cria a função que trata cada requisição HTTP.
export function criarTratador(banco) {
  return async function tratarRequisicao(req, res) {
    definirCabecalhosPadrao(res);
    try {
      if (req.method === 'OPTIONS') {
        enviarVazio(res, 204);
        return;
      }

      let url;
      try {
        url = new URL(req.url ?? '/', 'http://localhost');
      } catch {
        throw new ErroApi(404, 'Rota não encontrada.'); // endereço que nem dá para interpretar
      }
      const rota = encontrarRota(req.method, separarCaminho(url.pathname));
      if (!rota) throw new ErroApi(404, 'Rota não encontrada.');

      const contexto = { req, res, url, params: rota.params, banco };
      if (rota.autenticada) contexto.sessao = await autenticar(req, banco);
      await rota.tratar(contexto);
    } catch (erro) {
      if (res.headersSent) {
        res.destroy();
        return;
      }
      if (erro instanceof ErroApi) {
        enviarJson(res, erro.status, { erro: erro.message });
        return;
      }
      console.error('[erro interno]', erro);
      enviarJson(res, 500, { erro: 'Erro interno no servidor. Tente novamente em instantes.' });
    }
  };
}
