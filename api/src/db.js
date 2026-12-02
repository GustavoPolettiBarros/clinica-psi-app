// Persistência em um único arquivo JSON: {usuarios, sessoes, pacientes, anotacoes}.
//
// Cuidados para não perder nem corromper dados:
// 1. Escrita atômica: grava em um arquivo temporário e depois renomeia por cima do
//    original. Quem lê o arquivo sempre vê a versão antiga inteira ou a nova inteira.
// 2. Fila por arquivo: dentro do mesmo processo as alterações rodam uma de cada vez
//    (ler, alterar, gravar), então duas requisições simultâneas não se sobrescrevem.
// 3. Trava em arquivo (.lock): protege também contra outro processo (por exemplo o
//    script criar-usuario rodando com a API ligada).
// 4. Se o arquivo estiver corrompido, a API dá erro em vez de apagar tudo.

import { promises as fs } from 'node:fs';
import path from 'node:path';
import { randomBytes } from 'node:crypto';
import { fileURLToPath } from 'node:url';

const PASTA_API = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');

// Erros do Windows que costumam ser passageiros (antivírus, indexador, arquivo em uso).
const CODIGOS_PASSAGEIROS = new Set(['EPERM', 'EACCES', 'EBUSY']);

// Uma trava mais antiga que isso foi deixada por um processo que caiu.
const TRAVA_ABANDONADA_MS = 10_000;
// Tempo máximo esperando a trava antes de desistir.
const ESPERA_MAXIMA_TRAVA_MS = 20_000;

// Fila de alterações por caminho de arquivo (compartilhada por todas as instâncias).
const filas = new Map();

function estruturaVazia() {
  return { usuarios: [], sessoes: [], pacientes: [], anotacoes: [] };
}

const esperar = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

async function comRetentativas(acao, tentativas = 10) {
  for (let tentativa = 1; ; tentativa++) {
    try {
      return await acao();
    } catch (erro) {
      if (!CODIGOS_PASSAGEIROS.has(erro.code) || tentativa >= tentativas) throw erro;
      await esperar(15 * tentativa);
    }
  }
}

// Caminho do banco: variável DB_PATH ou api/data/db.json.
export function caminhoPadraoBanco() {
  if (process.env.DB_PATH) return path.resolve(process.env.DB_PATH);
  return path.join(PASTA_API, 'data', 'db.json');
}

// Trava entre processos usando a criação exclusiva de um arquivo .lock.
async function travarArquivo(caminho) {
  const trava = `${caminho}.lock`;
  await fs.mkdir(path.dirname(caminho), { recursive: true });
  const limite = Date.now() + ESPERA_MAXIMA_TRAVA_MS;

  for (;;) {
    try {
      const arquivo = await fs.open(trava, 'wx');
      try {
        await arquivo.writeFile(String(process.pid));
      } finally {
        await arquivo.close();
      }
      return async () => {
        await comRetentativas(() => fs.rm(trava, { force: true })).catch(() => {});
      };
    } catch (erro) {
      if (erro.code !== 'EEXIST' && !CODIGOS_PASSAGEIROS.has(erro.code)) throw erro;
    }

    // A trava existe: se for antiga, foi abandonada por um processo que caiu.
    try {
      const info = await fs.stat(trava);
      if (Date.now() - info.mtimeMs > TRAVA_ABANDONADA_MS) {
        await fs.rm(trava, { force: true });
        continue;
      }
    } catch {
      // A trava sumiu entre uma chamada e outra: tenta de novo.
    }

    if (Date.now() > limite) {
      throw new Error(`Não foi possível obter acesso exclusivo ao arquivo de dados (${trava}).`);
    }
    await esperar(20 + Math.random() * 30);
  }
}

export class Banco {
  constructor(caminho = caminhoPadraoBanco()) {
    this.caminho = path.resolve(caminho);
  }

  // Lê o arquivo inteiro. Se ainda não existe, devolve a estrutura vazia.
  async ler() {
    let texto;
    try {
      texto = await comRetentativas(() => fs.readFile(this.caminho, 'utf8'));
    } catch (erro) {
      if (erro.code === 'ENOENT') return estruturaVazia();
      throw erro;
    }

    if (texto.charCodeAt(0) === 0xfeff) texto = texto.slice(1);
    if (texto.trim() === '') return estruturaVazia();

    let dados;
    try {
      dados = JSON.parse(texto);
    } catch (erro) {
      throw new Error(`O arquivo de dados está corrompido (${this.caminho}): ${erro.message}`);
    }
    if (!dados || typeof dados !== 'object' || Array.isArray(dados)) {
      throw new Error(`O arquivo de dados não tem o formato esperado (${this.caminho}).`);
    }
    for (const chave of Object.keys(estruturaVazia())) {
      if (!Array.isArray(dados[chave])) dados[chave] = [];
    }
    return dados;
  }

  // Executa uma alteração: lê os dados, chama alterar(dados) e grava o resultado.
  // Se alterar lançar um erro, nada é gravado e o erro é repassado.
  // Devolve o valor retornado por alterar.
  transacao(alterar) {
    const anterior = filas.get(this.caminho) ?? Promise.resolve();
    const atual = anterior.then(() => this.#executar(alterar));
    const fila = atual.catch(() => {});
    filas.set(this.caminho, fila);
    fila.then(() => {
      if (filas.get(this.caminho) === fila) filas.delete(this.caminho);
    });
    return atual;
  }

  // Espera todas as alterações pendentes terminarem (usado ao desligar a API).
  async aguardarEscritas() {
    await (filas.get(this.caminho) ?? Promise.resolve());
  }

  async #executar(alterar) {
    const liberar = await travarArquivo(this.caminho);
    try {
      const dados = await this.ler();
      const resultado = await alterar(dados);
      await this.#gravar(dados);
      return resultado;
    } finally {
      await liberar();
    }
  }

  async #gravar(dados) {
    await fs.mkdir(path.dirname(this.caminho), { recursive: true });
    const temporario = `${this.caminho}.${process.pid}.${randomBytes(6).toString('hex')}.tmp`;
    const arquivo = await fs.open(temporario, 'w');
    try {
      await arquivo.writeFile(JSON.stringify(dados, null, 2), 'utf8');
      await arquivo.sync();
    } finally {
      await arquivo.close();
    }
    try {
      await comRetentativas(() => fs.rename(temporario, this.caminho));
    } catch (erro) {
      await fs.rm(temporario, { force: true }).catch(() => {});
      throw erro;
    }
  }
}
