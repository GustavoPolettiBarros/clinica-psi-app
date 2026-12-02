// Servidor HTTP da API da clínica.
// Uso: node src/server.js (variáveis opcionais: PORT, DB_PATH, FUSO_HORARIO).

import http from 'node:http';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { Banco, caminhoPadraoBanco } from './db.js';
import { criarTratador } from './rotas.js';

// Cria o servidor (sem ligar). dbPath: arquivo JSON dos dados.
export function criarServidor({ dbPath } = {}) {
  const banco = new Banco(dbPath ?? caminhoPadraoBanco());
  const servidor = http.createServer(criarTratador(banco));
  servidor.banco = banco;
  return servidor;
}

function executadoDiretamente() {
  if (typeof import.meta.main === 'boolean') return import.meta.main;
  try {
    return path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);
  } catch {
    return false;
  }
}

if (executadoDiretamente()) {
  const portaInformada = Number.parseInt(process.env.PORT ?? '', 10);
  const porta = Number.isInteger(portaInformada) && portaInformada >= 0 ? portaInformada : 3000;
  const servidor = criarServidor();

  servidor.on('error', (erro) => {
    if (erro.code === 'EADDRINUSE') {
      console.error(`A porta ${porta} já está em uso. Feche o outro programa ou use PORT=outra_porta.`);
    } else {
      console.error('Não foi possível iniciar a API:', erro);
    }
    process.exit(1);
  });

  servidor.listen(porta, () => {
    const { port } = servidor.address();
    console.log(`API da clínica rodando em http://localhost:${port}`);
    console.log(`Arquivo de dados: ${servidor.banco.caminho}`);
  });

  // Desliga com calma: para de aceitar conexões e espera as gravações pendentes.
  let encerrando = false;
  const encerrar = (sinal) => {
    if (encerrando) return;
    encerrando = true;
    console.log(`\nRecebido ${sinal}. Encerrando a API...`);
    servidor.close(async () => {
      await servidor.banco.aguardarEscritas();
      process.exit(0);
    });
    servidor.closeIdleConnections();
    setTimeout(() => process.exit(1), 5000).unref();
  };
  process.on('SIGINT', () => encerrar('SIGINT'));
  process.on('SIGTERM', () => encerrar('SIGTERM'));
}
