// Cria um usuário da equipe pela linha de comando.
// Uso: npm run criar-usuario -- --nome "Nome" --email email@x.com --senha minhasenha
//  ou: node scripts/criar-usuario.js --nome "Nome" --email email@x.com --senha minhasenha

import { parseArgs } from 'node:util';
import { Banco, caminhoPadraoBanco } from '../src/db.js';
import { criarUsuario, TAMANHO_MINIMO_SENHA } from '../src/usuarios.js';
import { ErroApi } from '../src/util.js';

const USO = `Uso:
  npm run criar-usuario -- --nome "Nome Completo" --email email@clinica.com --senha minhasenha

Regras: e-mail único e senha com no mínimo ${TAMANHO_MINIMO_SENHA} caracteres.
O arquivo de dados usado é o da variável DB_PATH (padrão: api/data/db.json).`;

let valores;
try {
  ({ values: valores } = parseArgs({
    options: {
      nome: { type: 'string' },
      email: { type: 'string' },
      senha: { type: 'string' },
    },
    strict: true,
    allowPositionals: false,
  }));
} catch (erro) {
  console.error(`Argumentos inválidos: ${erro.message}\n\n${USO}`);
  process.exit(1);
}

if (!valores.nome || !valores.email || !valores.senha) {
  console.error(`Informe --nome, --email e --senha.\n\n${USO}`);
  process.exit(1);
}

const banco = new Banco(caminhoPadraoBanco());

try {
  const usuario = await criarUsuario(banco, valores);
  console.log(`Usuário criado: ${usuario.nome} <${usuario.email}>`);
  console.log(`Arquivo de dados: ${banco.caminho}`);
} catch (erro) {
  if (erro instanceof ErroApi) {
    console.error(`Não foi possível criar o usuário: ${erro.message}`);
    process.exit(1);
  }
  throw erro;
}
