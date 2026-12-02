# API da Clínica (clinica-psi-api)

API própria do app da clínica de psicologia. Guarda pacientes e anotações de sessão em um
arquivo central, para que toda a equipe (profissionais e recepção) veja os mesmos dados.

Feita só com módulos nativos do Node.js: **não precisa de `npm install`**.

## Requisitos

- Node.js 20 ou mais novo (testado no Node 24).

## Como rodar

```bash
cd api
npm run seed      # cria o usuário demo@clinica.local / demo123 e 2 pacientes fictícios
npm start         # sobe a API em http://localhost:3000
npm test          # roda os testes automatizados
```

Variáveis de ambiente (todas opcionais):

| Variável       | Padrão              | Para que serve                                |
|----------------|---------------------|-----------------------------------------------|
| `PORT`         | `3000`              | Porta da API                                  |
| `DB_PATH`      | `api/data/db.json`  | Arquivo onde os dados ficam guardados         |
| `FUSO_HORARIO` | `America/Sao_Paulo` | Fuso usado para a data padrão das anotações   |

No PowerShell: `$env:PORT="4000"; npm start`. No bash: `PORT=4000 npm start`.

### Acessando pelo celular

- Emulador Android: use `http://10.0.2.2:3000` no app.
- Celular de verdade: o celular e o computador precisam estar na mesma rede Wi-Fi; use
  `http://IP_DO_COMPUTADOR:3000` (descubra o IP com `ipconfig` no Windows).

## Usuários da equipe

Não existe cadastro aberto pelo app: os usuários são criados por linha de comando.

```bash
npm run criar-usuario -- --nome "Maria Exemplo" --email maria@clinica.com --senha minhasenha
```

- Senha com no mínimo 6 caracteres; e-mail único (maiúsculas não importam).
- A senha é guardada só como hash (scrypt com salt). O token de sessão também é guardado só como hash.
- A sessão vale 12 horas; depois disso o app precisa fazer login de novo.

## Rotas

Tudo em JSON (UTF-8). Erros sempre no formato `{"erro": "mensagem"}`.
As rotas com "sim" na coluna Token exigem o cabeçalho `Authorization: Bearer <token>`; sem ele,
ou com token vencido, a resposta é `401 {"erro":"Sessão inválida ou expirada. Faça login novamente."}`.

| Método | Rota                                     | Token | Resposta                                            |
|--------|------------------------------------------|-------|-----------------------------------------------------|
| GET    | `/health`                                | não   | `200 {"status":"ok"}`                               |
| POST   | `/auth/login` `{"email","senha"}`        | não   | `200 {"token","usuario":{"id","nome","email"}}` ou `401` |
| POST   | `/auth/logout`                           | sim   | `204`                                               |
| GET    | `/pacientes?busca=texto`                 | sim   | `200 [Paciente]` em ordem alfabética                |
| GET    | `/pacientes/:id`                         | sim   | `200 Paciente` ou `404`                             |
| POST   | `/pacientes`                             | sim   | `201 Paciente` ou `400`                             |
| PUT    | `/pacientes/:id`                         | sim   | `200 Paciente` ou `404` ou `400`                    |
| DELETE | `/pacientes/:id`                         | sim   | `204` (apaga também as anotações) ou `404`          |
| GET    | `/pacientes/:id/anotacoes`               | sim   | `200 [Anotacao]` da mais recente para a mais antiga |
| POST   | `/pacientes/:id/anotacoes` `{"texto","data"?}` | sim | `201 Anotacao` ou `400` ou `404`              |
| DELETE | `/pacientes/:id/anotacoes/:anotacaoId`   | sim   | `204` ou `404`                                      |

Qualquer outra rota: `404 {"erro":"Rota não encontrada."}`. JSON quebrado: `400`.
`OPTIONS` em qualquer rota responde `204` com os cabeçalhos de CORS.

```text
Paciente = { id, nome, dataNascimento ("AAAA-MM-DD" ou null), telefone, email,
             contatoEmergencia, observacoes, criadoEm, atualizadoEm }
Anotacao = { id, pacienteId, data ("AAAA-MM-DD"), texto, autor, criadoEm }
```

Detalhes:

- **Busca**: procura em nome, telefone e e-mail, sem diferenciar maiúsculas e acentos
  (`jose` encontra `José`). Números de telefone também são comparados só pelos dígitos.
- **POST /pacientes**: `nome` é obrigatório; `dataNascimento` precisa ser uma data real no
  formato `AAAA-MM-DD`. Campos opcionais vazios viram `null`.
- **PUT /pacientes/:id**: substitui o cadastro inteiro, com as mesmas regras do POST. Envie
  sempre todos os campos: `nome` é obrigatório e um campo opcional ausente, `null` ou `""`
  fica `null`. `id` e `criadoEm` não mudam; `atualizadoEm` recebe a hora da alteração.
- **Anotações**: `data` é opcional (padrão: hoje, no fuso da clínica). O `autor` é o nome do
  usuário logado.

## Dados e cuidados

- Os dados ficam em `api/data/db.json` (essa pasta está no `.gitignore`: **nunca** suba esse
  arquivo para o GitHub, ele contém dados de saúde).
- A gravação é atômica (arquivo temporário + renomear) e as alterações entram numa fila, então
  requisições simultâneas não se perdem. Dá para rodar `criar-usuario` com a API ligada.
- Faça cópias de segurança do `db.json` com frequência.
- Em produção, publique a API atrás de HTTPS (dados sensíveis, LGPD).

## Estrutura

```text
api/
  package.json
  src/server.js        cria o servidor (criarServidor) e sobe quando executado direto
  src/rotas.js         rotas HTTP, autenticação e respostas
  src/pacientes.js     validação, busca e ordenação de pacientes e anotações
  src/usuarios.js      cadastro de usuários
  src/auth.js          hash de senha (scrypt) e tokens de sessão
  src/db.js            arquivo JSON com escrita atômica, fila e trava
  src/util.js          datas, normalização de texto e ErroApi
  scripts/seed.js      dados de demonstração (fictícios)
  scripts/criar-usuario.js
  test/api.test.js     testes (node:test)
```
