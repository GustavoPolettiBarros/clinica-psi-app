// Cria dados de demonstração (todos FICTÍCIOS), sem duplicar se rodar de novo:
// - usuário demo@clinica.local / senha demo123
// - 2 pacientes fictícios, cada um com uma anotação de exemplo
// Uso: npm run seed (arquivo de dados: variável DB_PATH, padrão api/data/db.json)

import { Banco, caminhoPadraoBanco } from '../src/db.js';
import { criarUsuario } from '../src/usuarios.js';
import { novoPaciente, novaAnotacao } from '../src/pacientes.js';
import { ErroApi, hojeISO, normalizarTexto } from '../src/util.js';

const USUARIO_DEMO = {
  nome: 'Usuário Demonstração',
  email: 'demo@clinica.local',
  senha: 'demo123',
};

const PACIENTES_FICTICIOS = [
  {
    paciente: {
      nome: 'Paciente Fictício Ana Exemplo',
      dataNascimento: '1990-05-21',
      telefone: '(11) 90000-0001',
      email: 'ana.exemplo@example.com',
      contatoEmergencia: 'Contato Fictício (11) 90000-0002',
      observacoes: 'Cadastro de demonstração. Dados fictícios.',
    },
    anotacao: 'Anotação de exemplo: primeira sessão de demonstração.',
  },
  {
    paciente: {
      nome: 'Paciente Fictício Bruno Teste',
      dataNascimento: '1985-11-03',
      telefone: '(11) 90000-0003',
      email: 'bruno.teste@example.com',
      contatoEmergencia: null,
      observacoes: 'Cadastro de demonstração. Dados fictícios.',
    },
    anotacao: 'Anotação de exemplo: sessão de acompanhamento fictícia.',
  },
];

const banco = new Banco(caminhoPadraoBanco());
console.log(`Arquivo de dados: ${banco.caminho}`);

try {
  await criarUsuario(banco, USUARIO_DEMO);
  console.log(`Usuário de demonstração criado: ${USUARIO_DEMO.email} / senha ${USUARIO_DEMO.senha}`);
} catch (erro) {
  if (!(erro instanceof ErroApi && erro.status === 409)) throw erro;
  console.log(`Usuário de demonstração já existia: ${USUARIO_DEMO.email}`);
}

const criados = await banco.transacao((dados) => {
  const nomes = [];
  for (const exemplo of PACIENTES_FICTICIOS) {
    const nomeNormalizado = normalizarTexto(exemplo.paciente.nome);
    if (dados.pacientes.some((p) => normalizarTexto(p.nome) === nomeNormalizado)) continue;

    const paciente = novoPaciente(exemplo.paciente);
    dados.pacientes.push(paciente);
    dados.anotacoes.push(
      novaAnotacao({
        pacienteId: paciente.id,
        texto: exemplo.anotacao,
        data: hojeISO(),
        autor: USUARIO_DEMO.nome,
      }),
    );
    nomes.push(paciente.nome);
  }
  return nomes;
});

if (criados.length > 0) {
  console.log(`Pacientes fictícios criados: ${criados.join(', ')}`);
} else {
  console.log('Os pacientes fictícios já existiam. Nada a fazer.');
}
