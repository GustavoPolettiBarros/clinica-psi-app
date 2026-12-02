// Testes da API (node:test). Cada teste usa um banco temporário próprio e porta 0.
// Rodar: node --test (dentro da pasta api)

import { test } from 'node:test';
import assert from 'node:assert/strict';
import os from 'node:os';
import net from 'node:net';
import path from 'node:path';
import { promises as fs } from 'node:fs';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';
import { fileURLToPath } from 'node:url';

import { criarServidor } from '../src/server.js';
import { Banco } from '../src/db.js';
import { criarUsuario } from '../src/usuarios.js';
import { hashToken } from '../src/auth.js';
import { hojeISO } from '../src/util.js';

const execFileAsync = promisify(execFile);
const PASTA_API = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');

const USUARIO = { nome: 'Profissional Teste', email: 'teste@clinica.local', senha: 'segredo123' };
const MENSAGEM_401 = 'Sessão inválida ou expirada. Faça login novamente.';

async function criarPastaTemporaria(t) {
  const pasta = await fs.mkdtemp(path.join(os.tmpdir(), 'clinica-psi-teste-'));
  t.after(() => fs.rm(pasta, { recursive: true, force: true, maxRetries: 5, retryDelay: 50 }));
  return pasta;
}

async function ligarServidor(t, dbPath) {
  const servidor = criarServidor({ dbPath });
  await new Promise((resolve) => servidor.listen(0, '127.0.0.1', resolve));
  const desligar = async () => {
    if (!servidor.listening) return;
    servidor.closeAllConnections();
    await new Promise((resolve) => servidor.close(resolve));
  };
  t.after(desligar);
  return { base: `http://127.0.0.1:${servidor.address().port}`, desligar };
}

// Sobe a API com um banco temporário e um usuário cadastrado.
async function iniciarApi(t) {
  const pasta = await criarPastaTemporaria(t);
  const dbPath = path.join(pasta, 'db.json');
  await criarUsuario(new Banco(dbPath), USUARIO);
  const { base, desligar } = await ligarServidor(t, dbPath);

  async function req(metodo, caminho, { corpo, corpoBruto, token } = {}) {
    const headers = {};
    let body;
    if (token) headers.Authorization = `Bearer ${token}`;
    if (corpoBruto !== undefined) {
      body = corpoBruto;
      headers['Content-Type'] = 'application/json';
    } else if (corpo !== undefined) {
      body = JSON.stringify(corpo);
      headers['Content-Type'] = 'application/json; charset=utf-8';
    }
    const resposta = await fetch(base + caminho, { method: metodo, headers, body });
    const texto = await resposta.text();
    return {
      status: resposta.status,
      headers: resposta.headers,
      corpo: texto ? JSON.parse(texto) : null,
    };
  }

  async function login(email = USUARIO.email, senha = USUARIO.senha) {
    const r = await req('POST', '/auth/login', { corpo: { email, senha } });
    assert.equal(r.status, 200, `login deveria funcionar: ${JSON.stringify(r.corpo)}`);
    return r.corpo.token;
  }

  return { req, login, dbPath, base, desligar };
}

async function lerBanco(dbPath) {
  return JSON.parse(await fs.readFile(dbPath, 'utf8'));
}

// ---------------------------------------------------------------------------

test('GET /health responde ok sem autenticação e com CORS', async (t) => {
  const { req } = await iniciarApi(t);
  const r = await req('GET', '/health');
  assert.equal(r.status, 200);
  assert.deepEqual(r.corpo, { status: 'ok' });
  assert.equal(r.headers.get('access-control-allow-origin'), '*');
  assert.match(r.headers.get('content-type'), /application\/json; charset=utf-8/);
});

test('OPTIONS responde 204 com os cabeçalhos de CORS', async (t) => {
  const { req } = await iniciarApi(t);
  for (const caminho of ['/pacientes', '/pacientes/abc/anotacoes', '/qualquer-coisa']) {
    const r = await req('OPTIONS', caminho);
    assert.equal(r.status, 204);
    assert.equal(r.corpo, null);
    assert.equal(r.headers.get('access-control-allow-origin'), '*');
    assert.equal(r.headers.get('access-control-allow-headers'), 'Authorization, Content-Type');
    assert.equal(r.headers.get('access-control-allow-methods'), 'GET, POST, PUT, DELETE, OPTIONS');
  }
});

test('login com credenciais certas devolve token e usuário', async (t) => {
  const { req } = await iniciarApi(t);
  const r = await req('POST', '/auth/login', {
    corpo: { email: '  TESTE@clinica.local ', senha: USUARIO.senha },
  });
  assert.equal(r.status, 200);
  assert.match(r.corpo.token, /^[0-9a-f]{64}$/);
  assert.deepEqual(Object.keys(r.corpo).sort(), ['token', 'usuario']);
  assert.deepEqual(Object.keys(r.corpo.usuario).sort(), ['email', 'id', 'nome']);
  assert.equal(r.corpo.usuario.nome, USUARIO.nome);
  assert.equal(r.corpo.usuario.email, USUARIO.email);
});

test('login com credenciais erradas devolve 401', async (t) => {
  const { req } = await iniciarApi(t);
  const senhaErrada = await req('POST', '/auth/login', {
    corpo: { email: USUARIO.email, senha: 'senha-errada' },
  });
  assert.equal(senhaErrada.status, 401);
  assert.equal(typeof senhaErrada.corpo.erro, 'string');

  const emailInexistente = await req('POST', '/auth/login', {
    corpo: { email: 'ninguem@clinica.local', senha: USUARIO.senha },
  });
  assert.equal(emailInexistente.status, 401);
  assert.equal(emailInexistente.corpo.erro, senhaErrada.corpo.erro);

  const semCampos = await req('POST', '/auth/login', { corpo: {} });
  assert.equal(semCampos.status, 400);
});

test('rotas protegidas exigem token válido (401)', async (t) => {
  const { req, login, dbPath } = await iniciarApi(t);

  const semToken = await req('GET', '/pacientes');
  assert.equal(semToken.status, 401);
  assert.deepEqual(semToken.corpo, { erro: MENSAGEM_401 });

  const tokenInvalido = await req('GET', '/pacientes', { token: 'abc123' });
  assert.equal(tokenInvalido.status, 401);
  assert.deepEqual(tokenInvalido.corpo, { erro: MENSAGEM_401 });

  for (const [metodo, caminho] of [
    ['POST', '/pacientes'],
    ['GET', '/pacientes/x'],
    ['PUT', '/pacientes/x'],
    ['DELETE', '/pacientes/x'],
    ['GET', '/pacientes/x/anotacoes'],
    ['POST', '/pacientes/x/anotacoes'],
    ['DELETE', '/pacientes/x/anotacoes/y'],
    ['POST', '/auth/logout'],
  ]) {
    const r = await req(metodo, caminho);
    assert.equal(r.status, 401, `${metodo} ${caminho} deveria exigir token`);
  }

  // Sessão vencida (criada há mais de 12 horas).
  const tokenVencido = 'f'.repeat(64);
  const dados = await lerBanco(dbPath);
  dados.sessoes.push({
    tokenHash: hashToken(tokenVencido),
    usuarioId: dados.usuarios[0].id,
    criadoEm: new Date(Date.now() - 13 * 3600_000).toISOString(),
    expiraEm: new Date(Date.now() - 3600_000).toISOString(),
  });
  await fs.writeFile(dbPath, JSON.stringify(dados));
  const vencido = await req('GET', '/pacientes', { token: tokenVencido });
  assert.equal(vencido.status, 401);
  assert.deepEqual(vencido.corpo, { erro: MENSAGEM_401 });

  // O token fica guardado só como hash no arquivo.
  const token = await login();
  const texto = await fs.readFile(dbPath, 'utf8');
  assert.ok(!texto.includes(token), 'o token não pode ficar em texto puro no banco');
  assert.ok(!texto.includes(USUARIO.senha), 'a senha não pode ficar em texto puro no banco');
});

test('logout invalida o token', async (t) => {
  const { req, login } = await iniciarApi(t);
  const token = await login();
  assert.equal((await req('GET', '/pacientes', { token })).status, 200);

  const r = await req('POST', '/auth/logout', { token });
  assert.equal(r.status, 204);
  assert.equal(r.corpo, null);

  const depois = await req('GET', '/pacientes', { token });
  assert.equal(depois.status, 401);
});

test('CRUD completo de pacientes', async (t) => {
  const { req, login } = await iniciarApi(t);
  const token = await login();

  // Lista começa vazia.
  const vazia = await req('GET', '/pacientes', { token });
  assert.equal(vazia.status, 200);
  assert.deepEqual(vazia.corpo, []);

  // Criar.
  const r1 = await req('POST', '/pacientes', {
    token,
    corpo: {
      nome: '  José Antônio   Exemplo ',
      dataNascimento: '1990-05-21',
      telefone: '(11) 98888-7777',
      email: 'jose.exemplo@example.com',
      contatoEmergencia: 'Contato Fictício',
      observacoes: 'Linha 1\nLinha 2',
      id: 'nao-deve-ser-usado',
    },
  });
  assert.equal(r1.status, 201);
  const jose = r1.corpo;
  assert.match(jose.id, /^[0-9a-f-]{36}$/);
  assert.notEqual(jose.id, 'nao-deve-ser-usado');
  assert.equal(jose.nome, 'José Antônio Exemplo');
  assert.equal(jose.dataNascimento, '1990-05-21');
  assert.equal(jose.telefone, '(11) 98888-7777');
  assert.equal(jose.email, 'jose.exemplo@example.com');
  assert.equal(jose.contatoEmergencia, 'Contato Fictício');
  assert.equal(jose.observacoes, 'Linha 1\nLinha 2');
  assert.ok(!Number.isNaN(Date.parse(jose.criadoEm)));
  assert.equal(jose.criadoEm, jose.atualizadoEm);
  assert.deepEqual(Object.keys(jose).sort(), [
    'atualizadoEm',
    'contatoEmergencia',
    'criadoEm',
    'dataNascimento',
    'email',
    'id',
    'nome',
    'observacoes',
    'telefone',
  ]);

  // Campos opcionais ausentes ou vazios viram null.
  const r2 = await req('POST', '/pacientes', {
    token,
    corpo: { nome: 'ana Beatriz Exemplo', telefone: '', dataNascimento: null },
  });
  assert.equal(r2.status, 201);
  const ana = r2.corpo;
  assert.equal(ana.telefone, null);
  assert.equal(ana.dataNascimento, null);
  assert.equal(ana.email, null);
  assert.equal(ana.contatoEmergencia, null);
  assert.equal(ana.observacoes, null);

  await req('POST', '/pacientes', { token, corpo: { nome: 'Édson Exemplo' } });
  await req('POST', '/pacientes', { token, corpo: { nome: 'Carla Exemplo' } });

  // Listar: ordem alfabética sem diferenciar maiúsculas e acentos.
  const lista = await req('GET', '/pacientes', { token });
  assert.equal(lista.status, 200);
  assert.deepEqual(
    lista.corpo.map((p) => p.nome),
    ['ana Beatriz Exemplo', 'Carla Exemplo', 'Édson Exemplo', 'José Antônio Exemplo'],
  );

  // Busca sem acento e sem diferenciar maiúsculas.
  const buscar = async (termo) =>
    (await req('GET', `/pacientes?busca=${encodeURIComponent(termo)}`, { token })).corpo.map(
      (p) => p.nome,
    );
  assert.deepEqual(await buscar('jose antonio'), ['José Antônio Exemplo']);
  assert.deepEqual(await buscar('ANTÔNIO'), ['José Antônio Exemplo']);
  assert.deepEqual(await buscar('edson'), ['Édson Exemplo']);
  assert.deepEqual(await buscar('JOSE.EXEMPLO@'), ['José Antônio Exemplo']);
  assert.deepEqual(await buscar('98888-7777'), ['José Antônio Exemplo']);
  assert.deepEqual(await buscar('11988887777'), ['José Antônio Exemplo']);
  assert.deepEqual(await buscar('exemplo'), [
    'ana Beatriz Exemplo',
    'Carla Exemplo',
    'Édson Exemplo',
    'José Antônio Exemplo',
  ]);
  assert.deepEqual(await buscar('não existe ninguém'), []);
  assert.equal((await buscar('   ')).length, 4);

  // Obter por id.
  const obtido = await req('GET', `/pacientes/${jose.id}`, { token });
  assert.equal(obtido.status, 200);
  assert.deepEqual(obtido.corpo, jose);

  const inexistente = await req('GET', '/pacientes/00000000-0000-0000-0000-000000000000', { token });
  assert.equal(inexistente.status, 404);
  assert.deepEqual(inexistente.corpo, { erro: 'Paciente não encontrado.' });

  // Atualizar.
  await new Promise((resolve) => setTimeout(resolve, 5));
  const atualizado = await req('PUT', `/pacientes/${jose.id}`, {
    token,
    corpo: {
      nome: 'José Antônio Exemplo Atualizado',
      dataNascimento: '1991-01-31',
      telefone: '(11) 97777-6666',
      email: null,
      contatoEmergencia: 'Outro Contato Fictício',
      observacoes: '',
    },
  });
  assert.equal(atualizado.status, 200);
  assert.equal(atualizado.corpo.id, jose.id);
  assert.equal(atualizado.corpo.nome, 'José Antônio Exemplo Atualizado');
  assert.equal(atualizado.corpo.dataNascimento, '1991-01-31');
  assert.equal(atualizado.corpo.telefone, '(11) 97777-6666');
  assert.equal(atualizado.corpo.email, null);
  assert.equal(atualizado.corpo.contatoEmergencia, 'Outro Contato Fictício');
  assert.equal(atualizado.corpo.observacoes, null);
  assert.equal(atualizado.corpo.criadoEm, jose.criadoEm);
  assert.ok(Date.parse(atualizado.corpo.atualizadoEm) > Date.parse(jose.atualizadoEm));

  const relido = await req('GET', `/pacientes/${jose.id}`, { token });
  assert.deepEqual(relido.corpo, atualizado.corpo);

  // PUT substitui o cadastro inteiro: campo opcional ausente no corpo vira null.
  const substituido = await req('PUT', `/pacientes/${jose.id}`, {
    token,
    corpo: { nome: 'José Antônio Exemplo Atualizado', telefone: '(11) 97777-6666' },
  });
  assert.equal(substituido.status, 200);
  assert.equal(substituido.corpo.telefone, '(11) 97777-6666');
  assert.equal(substituido.corpo.dataNascimento, null);
  assert.equal(substituido.corpo.contatoEmergencia, null);
  assert.equal(substituido.corpo.criadoEm, jose.criadoEm);
  assert.deepEqual(Object.keys(substituido.corpo).sort(), Object.keys(jose).sort());

  const putInexistente = await req('PUT', '/pacientes/nao-existe', {
    token,
    corpo: { nome: 'Alguém' },
  });
  assert.equal(putInexistente.status, 404);
  assert.deepEqual(putInexistente.corpo, { erro: 'Paciente não encontrado.' });

  // Excluir.
  const excluido = await req('DELETE', `/pacientes/${jose.id}`, { token });
  assert.equal(excluido.status, 204);
  assert.equal(excluido.corpo, null);
  assert.equal((await req('GET', `/pacientes/${jose.id}`, { token })).status, 404);
  assert.equal((await req('DELETE', `/pacientes/${jose.id}`, { token })).status, 404);
  assert.equal((await req('GET', '/pacientes', { token })).corpo.length, 3);
});

test('validação: nome vazio, data inválida e JSON quebrado devolvem 400', async (t) => {
  const { req, login } = await iniciarApi(t);
  const token = await login();
  const NOME_OBRIGATORIO = { erro: 'O nome do paciente é obrigatório.' };

  for (const corpo of [{ nome: '' }, { nome: '    ' }, {}, { nome: null }]) {
    const r = await req('POST', '/pacientes', { token, corpo });
    assert.equal(r.status, 400, `corpo ${JSON.stringify(corpo)} deveria dar 400`);
    assert.deepEqual(r.corpo, NOME_OBRIGATORIO);
  }

  for (const dataNascimento of ['21/05/1990', '1990-5-21', '2023-02-30', '1990-13-01', 'ontem', 19900521]) {
    const r = await req('POST', '/pacientes', { token, corpo: { nome: 'Teste Fictício', dataNascimento } });
    assert.equal(r.status, 400, `data ${dataNascimento} deveria dar 400`);
    assert.equal(typeof r.corpo.erro, 'string');
  }

  const bissexto = await req('POST', '/pacientes', {
    token,
    corpo: { nome: 'Teste Fictício', dataNascimento: '2024-02-29' },
  });
  assert.equal(bissexto.status, 201);
  const id = bissexto.corpo.id;

  const putNomeVazio = await req('PUT', `/pacientes/${id}`, { token, corpo: { nome: ' ' } });
  assert.equal(putNomeVazio.status, 400);
  assert.deepEqual(putNomeVazio.corpo, NOME_OBRIGATORIO);

  // PUT segue as mesmas regras do POST: sem "nome" no corpo também é 400.
  for (const corpo of [{}, { dataNascimento: '2024-02-29' }]) {
    const r = await req('PUT', `/pacientes/${id}`, { token, corpo });
    assert.equal(r.status, 400, `PUT ${JSON.stringify(corpo)} deveria dar 400`);
    assert.deepEqual(r.corpo, NOME_OBRIGATORIO);
  }
  const putSemCorpo = await req('PUT', `/pacientes/${id}`, { token, corpoBruto: '' });
  assert.equal(putSemCorpo.status, 400);
  assert.deepEqual(putSemCorpo.corpo, NOME_OBRIGATORIO);

  const putDataInvalida = await req('PUT', `/pacientes/${id}`, {
    token,
    corpo: { nome: 'Teste Fictício', dataNascimento: '31-12-2000' },
  });
  assert.equal(putDataInvalida.status, 400);

  // Nada mudou depois dos PUTs recusados.
  const atual = await req('GET', `/pacientes/${id}`, { token });
  assert.equal(atual.corpo.nome, 'Teste Fictício');
  assert.equal(atual.corpo.dataNascimento, '2024-02-29');

  const jsonQuebrado = await req('POST', '/pacientes', { token, corpoBruto: '{"nome": "Sem fim' });
  assert.equal(jsonQuebrado.status, 400);
  assert.equal(typeof jsonQuebrado.corpo.erro, 'string');

  const naoObjeto = await req('POST', '/pacientes', { token, corpoBruto: '["lista"]' });
  assert.equal(naoObjeto.status, 400);

  const loginQuebrado = await req('POST', '/auth/login', { corpoBruto: '{email:' });
  assert.equal(loginQuebrado.status, 400);

  const tipoErrado = await req('POST', '/pacientes', { token, corpo: { nome: 'X', telefone: 123 } });
  assert.equal(tipoErrado.status, 400);
});

test('anotações: criar, listar em ordem e excluir', async (t) => {
  const { req, login } = await iniciarApi(t);
  const token = await login();
  const paciente = (await req('POST', '/pacientes', { token, corpo: { nome: 'Paciente Fictício' } })).corpo;
  const outro = (await req('POST', '/pacientes', { token, corpo: { nome: 'Outro Fictício' } })).corpo;
  const base = `/pacientes/${paciente.id}/anotacoes`;

  assert.deepEqual((await req('GET', base, { token })).corpo, []);

  // Validações.
  const textoVazio = await req('POST', base, { token, corpo: { texto: '   ' } });
  assert.equal(textoVazio.status, 400);
  assert.deepEqual(textoVazio.corpo, { erro: 'O texto da anotação é obrigatório.' });
  assert.equal((await req('POST', base, { token, corpo: {} })).status, 400);
  assert.equal(
    (await req('POST', base, { token, corpo: { texto: 'ok', data: '05/03/2020' } })).status,
    400,
  );
  assert.equal(
    (await req('POST', '/pacientes/nao-existe/anotacoes', { token, corpo: { texto: 'Oi' } })).status,
    404,
  );

  // Criação.
  const criar = async (corpo) => {
    const r = await req('POST', base, { token, corpo });
    assert.equal(r.status, 201);
    return r.corpo;
  };
  const a = await criar({ texto: 'Sessão A', data: '2020-01-10' });
  const b = await criar({ texto: 'Sessão B', data: '2020-03-05' });
  const c = await criar({ texto: '  Sessão C  ', data: '2020-03-05' });
  const d = await criar({ texto: 'Sessão D sem data' });

  assert.deepEqual(Object.keys(a).sort(), ['autor', 'criadoEm', 'data', 'id', 'pacienteId', 'texto']);
  assert.equal(a.pacienteId, paciente.id);
  assert.equal(a.autor, USUARIO.nome);
  assert.equal(a.data, '2020-01-10');
  assert.equal(c.texto, 'Sessão C');
  assert.equal(d.data, hojeISO());
  assert.match(d.data, /^\d{4}-\d{2}-\d{2}$/);

  // Anotação de outro paciente não aparece na lista.
  const doOutro = await req('POST', `/pacientes/${outro.id}/anotacoes`, {
    token,
    corpo: { texto: 'Do outro paciente' },
  });
  assert.equal(doOutro.status, 201);

  // Ordem: mais recente primeiro (data e depois criadoEm).
  const lista = await req('GET', base, { token });
  assert.equal(lista.status, 200);
  assert.deepEqual(
    lista.corpo.map((x) => x.texto),
    ['Sessão D sem data', 'Sessão C', 'Sessão B', 'Sessão A'],
  );

  // Paciente inexistente.
  const listaInexistente = await req('GET', '/pacientes/nao-existe/anotacoes', { token });
  assert.equal(listaInexistente.status, 404);
  assert.deepEqual(listaInexistente.corpo, { erro: 'Paciente não encontrado.' });

  // Excluir.
  const excluida = await req('DELETE', `${base}/${b.id}`, { token });
  assert.equal(excluida.status, 204);
  assert.deepEqual(
    (await req('GET', base, { token })).corpo.map((x) => x.id),
    [d.id, c.id, a.id],
  );
  assert.equal((await req('DELETE', `${base}/${b.id}`, { token })).status, 404);

  // Não dá para apagar a anotação de um paciente usando o id de outro.
  const cruzada = await req('DELETE', `/pacientes/${outro.id}/anotacoes/${a.id}`, { token });
  assert.equal(cruzada.status, 404);
  assert.deepEqual(cruzada.corpo, { erro: 'Anotação não encontrada.' });
  assert.equal((await req('DELETE', `/pacientes/nao-existe/anotacoes/${a.id}`, { token })).status, 404);
});

test('excluir paciente apaga também as anotações dele', async (t) => {
  const { req, login, dbPath } = await iniciarApi(t);
  const token = await login();
  const sai = (await req('POST', '/pacientes', { token, corpo: { nome: 'Paciente Que Sai' } })).corpo;
  const fica = (await req('POST', '/pacientes', { token, corpo: { nome: 'Paciente Que Fica' } })).corpo;

  for (const texto of ['Primeira', 'Segunda']) {
    await req('POST', `/pacientes/${sai.id}/anotacoes`, { token, corpo: { texto } });
  }
  await req('POST', `/pacientes/${fica.id}/anotacoes`, { token, corpo: { texto: 'Continua' } });

  assert.equal((await req('DELETE', `/pacientes/${sai.id}`, { token })).status, 204);

  const dados = await lerBanco(dbPath);
  assert.equal(dados.anotacoes.filter((a) => a.pacienteId === sai.id).length, 0);
  assert.equal(dados.anotacoes.filter((a) => a.pacienteId === fica.id).length, 1);
  assert.equal((await req('GET', `/pacientes/${sai.id}/anotacoes`, { token })).status, 404);
  assert.equal((await req('GET', `/pacientes/${fica.id}/anotacoes`, { token })).corpo.length, 1);
});

test('rota inexistente devolve 404', async (t) => {
  const { req, login, base } = await iniciarApi(t);
  const token = await login();
  const esperado = { erro: 'Rota não encontrada.' };

  for (const [metodo, caminho, comToken] of [
    ['GET', '/nao-existe', false],
    ['GET', '/nao-existe', true],
    ['PATCH', '/pacientes', true],
    ['GET', '/pacientes/a/b/c/d', true],
    ['GET', '/%E0%A4%A', true],
  ]) {
    const r = await req(metodo, caminho, comToken ? { token } : {});
    assert.equal(r.status, 404, `${metodo} ${caminho}`);
    assert.deepEqual(r.corpo, esperado);
  }

  // Endereço que nem dá para interpretar (absolute-form inválido): 404, não 500.
  const resposta = await new Promise((resolve, reject) => {
    const { hostname, port } = new URL(base);
    const socket = net.connect(Number(port), hostname, () => {
      socket.write('GET http://[::1 HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n');
    });
    let dados = '';
    socket.setEncoding('utf8');
    socket.on('data', (parte) => (dados += parte));
    socket.on('end', () => resolve(dados));
    socket.on('error', reject);
  });
  assert.match(resposta, /^HTTP\/1\.1 404 /);
  assert.ok(resposta.endsWith(JSON.stringify(esperado)), resposta);
});

test('gravações simultâneas não se perdem e os dados sobrevivem a reinício', async (t) => {
  const { req, login, dbPath, desligar } = await iniciarApi(t);
  const token = await login();

  const respostas = await Promise.all(
    Array.from({ length: 25 }, (_, i) =>
      req('POST', '/pacientes', { token, corpo: { nome: `Paciente Fictício ${i + 1}` } }),
    ),
  );
  assert.ok(respostas.every((r) => r.status === 201));
  assert.equal((await lerBanco(dbPath)).pacientes.length, 25);

  // Ordenação numérica natural: "2" antes de "10".
  const nomes = (await req('GET', '/pacientes', { token })).corpo.map((p) => p.nome);
  assert.equal(nomes.length, 25);
  assert.equal(nomes[0], 'Paciente Fictício 1');
  assert.equal(nomes[1], 'Paciente Fictício 2');
  assert.equal(nomes[24], 'Paciente Fictício 25');

  // Desliga e liga de novo com o mesmo arquivo: dados e sessão continuam lá.
  await desligar();
  const { base } = await ligarServidor(t, dbPath);
  const resposta = await fetch(`${base}/pacientes`, { headers: { Authorization: `Bearer ${token}` } });
  assert.equal(resposta.status, 200);
  assert.equal((await resposta.json()).length, 25);
});

test('scripts: seed é idempotente e criar-usuario valida os dados', async (t) => {
  const pasta = await criarPastaTemporaria(t);
  const dbPath = path.join(pasta, 'db.json');
  const rodar = (script, argumentos = []) =>
    execFileAsync(process.execPath, [path.join(PASTA_API, 'scripts', script), ...argumentos], {
      cwd: PASTA_API,
      env: { ...process.env, DB_PATH: dbPath },
    });

  await rodar('seed.js');
  await rodar('seed.js');
  let dados = await lerBanco(dbPath);
  assert.equal(dados.usuarios.length, 1);
  assert.equal(dados.usuarios[0].email, 'demo@clinica.local');
  assert.equal(dados.pacientes.length, 2);

  await rodar('criar-usuario.js', ['--nome', 'Recepção Fictícia', '--email', 'Recepcao@Clinica.Local', '--senha', 'abc123']);
  dados = await lerBanco(dbPath);
  assert.equal(dados.usuarios.length, 2);
  assert.equal(dados.usuarios[1].email, 'recepcao@clinica.local');
  assert.match(dados.usuarios[1].senhaHash, /^scrypt\$/);

  // E-mail repetido e senha curta falham com código de saída 1.
  await assert.rejects(
    rodar('criar-usuario.js', ['--nome', 'Outra', '--email', 'recepcao@clinica.local', '--senha', 'abc123']),
    (erro) => erro.code === 1 && /Já existe/.test(erro.stderr),
  );
  await assert.rejects(
    rodar('criar-usuario.js', ['--nome', 'Outra', '--email', 'outra@clinica.local', '--senha', '12345']),
    (erro) => erro.code === 1 && /mínimo 6/.test(erro.stderr),
  );
  await assert.rejects(rodar('criar-usuario.js', ['--nome', 'Sem email']), (erro) => erro.code === 1);
  assert.equal((await lerBanco(dbPath)).usuarios.length, 2);

  // O usuário de demonstração consegue entrar na API e ver os pacientes fictícios.
  const { base } = await ligarServidor(t, dbPath);
  const login = await fetch(`${base}/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email: 'demo@clinica.local', senha: 'demo123' }),
  });
  assert.equal(login.status, 200);
  const { token } = await login.json();
  const pacientes = await (
    await fetch(`${base}/pacientes`, { headers: { Authorization: `Bearer ${token}` } })
  ).json();
  assert.equal(pacientes.length, 2);
  const anotacoes = await (
    await fetch(`${base}/pacientes/${pacientes[0].id}/anotacoes`, {
      headers: { Authorization: `Bearer ${token}` },
    })
  ).json();
  assert.equal(anotacoes.length, 1);
});
