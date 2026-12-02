# Clínica Psi

Aplicativo mobile em Flutter para a equipe de uma clínica de psicologia cadastrar pacientes, registrar anotações de sessão, editar os dados e excluir quem saiu da clínica. Os dados ficam em uma API própria, então todos os profissionais e a recepção enxergam as mesmas informações atualizadas.

Projeto semestral da disciplina Programação para Dispositivos Móveis (USCS).

> Todos os nomes, telefones e e-mails que aparecem neste repositório (protótipo, dados de demonstração e testes) são fictícios. Nunca use dados reais de pacientes em testes, apresentações ou no GitHub.

## Sumário

1. [Objetivo](#1-objetivo)
2. [Justificativa e pesquisa de campo](#2-justificativa-e-pesquisa-de-campo)
3. [Tecnologias](#3-tecnologias)
4. [Arquitetura](#4-arquitetura)
5. [Protótipo de baixa fidelidade](#5-protótipo-de-baixa-fidelidade)
6. [Endpoints da API](#6-endpoints-da-api)
7. [Como executar](#7-como-executar)
8. [Usuário de demonstração](#8-usuário-de-demonstração)
9. [Segurança e privacidade](#9-segurança-e-privacidade)
10. [Equipe](#10-equipe)
11. [Entrega](#11-entrega)

## 1. Objetivo

Auxiliar a rotina de uma clínica de psicologia com um aplicativo simples e direto, em que a equipe consegue:

- **Cadastrar pacientes** com nome, data de nascimento, telefone, e-mail, contato de emergência e observações (só o nome é obrigatório).
- **Registrar anotações de sessão** direto na ficha de cada paciente, com texto, autor (o nome de quem estava logado ao escrever) e a data e o horário do salvamento.
- **Buscar pacientes** por nome, telefone ou e-mail, sem diferenciar maiúsculas e acentos.
- **Editar** os dados de um paciente.
- **Excluir** um paciente que saiu da clínica (as anotações dele são apagadas junto) ou uma anotação específica.
- **Compartilhar os dados com toda a equipe**: cada pessoa entra com o próprio e-mail e senha, e todos consultam o mesmo servidor.

## 2. Justificativa e pesquisa de campo

Em muitas clínicas, as informações dos pacientes ficam espalhadas entre fichas de papel, planilhas e anotações pessoais de cada profissional, o que dificulta encontrar um dado na hora certa e faz com que a equipe nem sempre veja a mesma versão das informações. Este projeto parte dessa hipótese e a confronta com uma pesquisa de campo.

A pesquisa é feita com **no mínimo 15 profissionais da área** (psicólogos, estagiários e pessoas da equipe de clínicas, como recepção e coordenação), de forma anônima:

- **Questionário:** [`docs/pesquisa/questionario.md`](docs/pesquisa/questionario.md), com as perguntas, as alternativas e o passo a passo para montar o formulário no Google Forms.
- **Tabulação:** [`docs/pesquisa/planilha-pesquisa.xlsx`](docs/pesquisa/planilha-pesquisa.xlsx). As respostas entram na aba "Respostas" e a aba "Resumo" calcula as contagens de cada pergunta. A aba "Como usar" explica o preenchimento.

O questionário levanta onde a equipe registra as informações hoje, quanto tempo gasta com isso, se já perdeu informações, quantas pessoas precisam acessar os dados, quais funcionalidades são mais importantes e o nível de preocupação com o sigilo.

### Principais resultados

> Esta seção só deve ser preenchida com os números reais da aba "Resumo" da planilha, depois que a pesquisa tiver no mínimo 15 respostas.

- Número de respostas: [preencher após a pesquisa]
- Perfil dos participantes (cargo e tempo de atuação): [preencher após a pesquisa]
- Onde as informações são registradas hoje (P1): [preencher após a pesquisa]
- Tempo gasto por dia registrando ou procurando informações (P2): [preencher após a pesquisa]
- Perda ou demora para encontrar informações nos últimos 6 meses (P3): [preencher após a pesquisa]
- A equipe consegue consultar as mesmas informações atualizadas (P5): [preencher após a pesquisa]
- Usaria um aplicativo no celular para isso (P6): [preencher após a pesquisa]
- Funcionalidades mais importantes (P7): [preencher após a pesquisa]
- Preocupação com o sigilo e o que passa confiança (P8 e P9): [preencher após a pesquisa]
- Interesse médio em usar o aplicativo, de 1 a 5 (P11): [preencher após a pesquisa]
- Como os resultados influenciaram o projeto: [preencher após a pesquisa]

## 3. Tecnologias

| Parte | Tecnologia | Detalhes |
| --- | --- | --- |
| App | **Flutter 3 / Dart 3** | Material 3, tema claro e escuro. Única dependência externa: o pacote [`http`](https://pub.dev/packages/http) para chamar a API. |
| API | **Node.js** (sem dependências externas) | Usa só módulos nativos (`node:http`, `node:crypto`, `node:fs`). Não precisa de `npm install`. Testes com `node:test`. |
| Armazenamento | **Arquivo JSON** | Um único arquivo (`api/data/db.json`) com usuários, sessões, pacientes e anotações. Gravação atômica, fila de alterações e trava de arquivo, para que acessos simultâneos não se percam. |
| Autenticação | **Token de sessão** | Login com e-mail e senha devolve um token, enviado no cabeçalho `Authorization: Bearer <token>`. A sessão vale 12 horas. Senhas guardadas com hash scrypt e salt; no arquivo de dados fica só o hash SHA-256 do token. |

## 4. Arquitetura

O app não guarda os dados no aparelho: tudo fica no servidor da API. Assim, quando uma pessoa cadastra um paciente ou escreve uma anotação, as outras veem a mudança ao abrir a tela ou tocar em "Atualizar" (na lista também dá para puxar a tela para baixo).

```mermaid
flowchart LR
    subgraph Equipe["Equipe da clínica (um login por pessoa)"]
        U1["Profissional 1<br/>App Flutter no celular"]
        U2["Profissional 2<br/>App Flutter no celular"]
        U3["Recepção<br/>App Flutter no navegador ou Windows"]
    end
    API["API REST<br/>Node.js, pasta api"]
    DB[("Arquivo de dados<br/>api/data/db.json")]
    U1 -->|"HTTP + JSON<br/>Bearer token"| API
    U2 -->|"HTTP + JSON<br/>Bearer token"| API
    U3 -->|"HTTP + JSON<br/>Bearer token"| API
    API -->|"leitura e gravação atômica"| DB
```

Estrutura do repositório:

```text
clinica-psi-app/
  api/                          API REST em Node.js (detalhes em api/README.md)
    package.json                scripts start, test, seed e criar-usuario
    src/server.js               sobe o servidor HTTP
    src/rotas.js                rotas, autenticação, CORS e respostas de erro
    src/pacientes.js            validação, busca e ordenação de pacientes e anotações
    src/usuarios.js             cadastro de usuários da equipe
    src/auth.js                 hash de senha (scrypt) e tokens de sessão
    src/db.js                   arquivo JSON com gravação atômica, fila e trava
    src/util.js                 datas, normalização de texto e erros
    scripts/seed.js             dados de demonstração (fictícios)
    scripts/criar-usuario.js    cria usuários pela linha de comando
    test/api.test.js            testes automatizados da API
  app/                          app Flutter (detalhes em app/README.md)
    lib/main.dart               tema e tela inicial
    lib/config.dart             endereço da API (API_URL)
    lib/services/api_service.dart   chamadas HTTP e tratamento de erros
    lib/models/                 Paciente, Anotacao e Usuario
    lib/screens/                login, lista, formulário e ficha do paciente
    test/widget_test.dart       testes de unidade
  docs/
    prototipo/                  wireframes das 4 telas (SVG)
    pesquisa/                   questionário e planilha da pesquisa de campo
```

## 5. Protótipo de baixa fidelidade

Wireframes das quatro telas, em tons de cinza. O trabalho pede no mínimo três telas que consomem as APIs do projeto; o protótipo tem quatro e todas consomem a API. A descrição de cada tela e o fluxo de navegação estão em [`docs/prototipo/README.md`](docs/prototipo/README.md).

| 1. Login | 2. Lista de pacientes |
| --- | --- |
| ![Tela 1: Login](docs/prototipo/01-login.svg) | ![Tela 2: Lista de pacientes](docs/prototipo/02-lista-pacientes.svg) |

| 3. Cadastro e edição de paciente | 4. Detalhe do paciente e anotações |
| --- | --- |
| ![Tela 3: Cadastro de paciente](docs/prototipo/03-cadastro-paciente.svg) | ![Tela 4: Detalhe do paciente e anotações](docs/prototipo/04-detalhe-anotacoes.svg) |

### Telas e rotas da API consumidas

Todas as chamadas, menos o login, enviam o cabeçalho `Authorization: Bearer <token>`. Se a API responder 401 (sessão inválida ou expirada), o app volta para a tela de login.

| Tela | Rota consumida | Quando é chamada |
| --- | --- | --- |
| 1. Login | `POST /auth/login` | Ao tocar em "Entrar" |
| 2. Lista de pacientes | `GET /pacientes?busca=` | Ao abrir a tela, ao atualizar e ao digitar na busca |
| | `DELETE /pacientes/:id` | Ao confirmar a exclusão pela lixeira |
| | `POST /auth/logout` | Ao tocar em "Sair" |
| 3. Cadastro de paciente | `POST /pacientes` | Ao salvar um paciente novo |
| | `PUT /pacientes/:id` | Ao salvar a edição de um paciente |
| 4. Detalhe e anotações | `GET /pacientes/:id` | Ao abrir a tela e ao voltar da edição |
| | `GET /pacientes/:id/anotacoes` | Ao abrir a tela e depois de incluir ou excluir anotação |
| | `POST /pacientes/:id/anotacoes` | Ao salvar uma nova anotação |
| | `DELETE /pacientes/:id/anotacoes/:anotacaoId` | Ao confirmar a exclusão de uma anotação |
| | `DELETE /pacientes/:id` | Ao confirmar a exclusão do paciente |

## 6. Endpoints da API

Todas as respostas são JSON em UTF-8. Os erros sempre vêm no formato `{"erro": "mensagem em português"}`. As rotas marcadas com "sim" exigem o cabeçalho `Authorization: Bearer <token>`; sem ele, ou com o token vencido, a resposta é `401 {"erro":"Sessão inválida ou expirada. Faça login novamente."}`.

| Método | Rota | Token | Descrição |
| --- | --- | --- | --- |
| GET | `/health` | não | Verifica se a API está no ar. `200 {"status":"ok"}` |
| POST | `/auth/login` | não | Entra com `{"email","senha"}`. `200 {"token","usuario":{"id","nome","email"}}` ou `401` se as credenciais estiverem erradas |
| POST | `/auth/logout` | sim | Encerra a sessão do token enviado. `204` |
| GET | `/pacientes?busca=texto` | sim | Lista os pacientes em ordem alfabética. `busca` é opcional e filtra por nome, telefone ou e-mail, sem diferenciar maiúsculas e acentos. `200` |
| GET | `/pacientes/:id` | sim | Dados de um paciente. `200` ou `404 {"erro":"Paciente não encontrado."}` |
| POST | `/pacientes` | sim | Cadastra um paciente. `201` ou `400` se o nome estiver vazio ou a data de nascimento fora do formato AAAA-MM-DD |
| PUT | `/pacientes/:id` | sim | Substitui o cadastro inteiro (mesmos campos e regras do POST). `200`, `400` ou `404` |
| DELETE | `/pacientes/:id` | sim | Exclui o paciente e todas as anotações dele. `204` ou `404` |
| GET | `/pacientes/:id/anotacoes` | sim | Anotações do paciente, da mais recente para a mais antiga. `200` ou `404` |
| POST | `/pacientes/:id/anotacoes` | sim | Cria uma anotação com `{"texto","data"?}`. A data padrão é hoje, o autor é o usuário logado e o `criadoEm` guarda a data e o horário do salvamento (é o que o app mostra em cada anotação). `201`, `400` (texto vazio) ou `404` |
| DELETE | `/pacientes/:id/anotacoes/:anotacaoId` | sim | Exclui uma anotação. `204` ou `404` |

Outros comportamentos: qualquer rota inexistente responde `404 {"erro":"Rota não encontrada."}`; um corpo com JSON quebrado responde `400`; requisições `OPTIONS` respondem `204` com os cabeçalhos de CORS (`Access-Control-Allow-Origin: *`).

Formato dos dados:

```text
Paciente = { id, nome, dataNascimento ("AAAA-MM-DD" ou null), telefone, email,
             contatoEmergencia, observacoes, criadoEm, atualizadoEm }
Anotacao = { id, pacienteId, data ("AAAA-MM-DD"), texto, autor, criadoEm }
```

Exemplo de uso com `curl` (bash, com a API ligada):

```bash
curl -X POST http://localhost:3000/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"demo@clinica.local","senha":"demo123"}'

curl http://localhost:3000/pacientes -H "Authorization: Bearer TOKEN_RECEBIDO_NO_LOGIN"
```

## 7. Como executar

### Pré-requisitos

- **Node.js 22 ou mais novo** para a API (o `package.json` aceita a partir do 20; o projeto foi testado no Node 24). Confira com `node --version`.
- **Flutter 3** para o app, com `flutter doctor` sem erros para o alvo que você vai usar (Android, Chrome ou Windows).
- Git, para clonar o repositório.

### Passo 1: subir a API

A API não tem dependências, então não precisa de `npm install`.

```bash
cd api
npm run seed      # cria o usuário de demonstração e 2 pacientes fictícios (só na primeira vez)
npm start         # sobe a API em http://localhost:3000
```

Deixe esse terminal aberto enquanto usa o app. Para conferir, abra `http://localhost:3000/health` no navegador: deve aparecer `{"status":"ok"}`. Para rodar os testes automatizados da API: `npm test`.

Variáveis de ambiente opcionais:

| Variável | Padrão | Para que serve |
| --- | --- | --- |
| `PORT` | `3000` | Porta da API |
| `DB_PATH` | `api/data/db.json` | Arquivo onde os dados ficam guardados |
| `FUSO_HORARIO` | `America/Sao_Paulo` | Fuso usado para a data padrão das anotações |

No PowerShell: `$env:PORT="4000"; npm start`. No bash: `PORT=4000 npm start`.

### Passo 2: criar os usuários da equipe

Não existe cadastro aberto pelo app: cada pessoa da equipe recebe um usuário criado pela linha de comando, dentro da pasta `api`:

```bash
npm run criar-usuario -- --nome "Maria Exemplo" --email maria@clinica.com --senha minhasenha
```

- A senha precisa ter no mínimo 6 caracteres e o e-mail não pode se repetir.
- O comando pode ser rodado com a API ligada.
- Alternativa equivalente: `node scripts/criar-usuario.js --nome "Maria Exemplo" --email maria@clinica.com --senha minhasenha`.

### Passo 3: preparar o app Flutter

O repositório tem só o código do app (`lib/`, `test/`, `pubspec.yaml`). As pastas de plataforma são geradas pelo próprio Flutter, dentro da pasta `app`:

```bash
cd app
flutter create . --project-name clinica_psi --platforms=android,web,windows
flutter pub get
```

O `flutter create` não sobrescreve arquivos que já existem, então `lib/` e `test/` continuam como estão.

### Passo 4: liberar HTTP no Android

A API local usa `http://` (sem SSL), que o Android bloqueia por padrão. Abra `app/android/app/src/main/AndroidManifest.xml` e adicione `android:usesCleartextTraffic="true"` na tag `<application>`:

```xml
<application
    android:label="Clínica Psi"
    android:usesCleartextTraffic="true"
    ...>
```

Trocar o `android:label` para "Clínica Psi" é opcional (é o nome que aparece embaixo do ícone). Para gerar um APK de release, confira também se o mesmo arquivo tem `<uses-permission android:name="android.permission.INTERNET"/>`, fora da tag `<application>`.

### Passo 5: rodar o app apontando para a API

O endereço da API fica em `app/lib/config.dart` e pode ser trocado na hora de rodar com `--dart-define=API_URL=...`. O padrão é `http://10.0.2.2:3000`, que é o computador visto de dentro do emulador Android.

| Onde o app roda | Comando (dentro da pasta `app`) |
| --- | --- |
| Emulador Android | `flutter run` (ou `flutter run --dart-define=API_URL=http://10.0.2.2:3000`) |
| Chrome | `flutter run -d chrome --dart-define=API_URL=http://localhost:3000` |
| Windows | `flutter run -d windows --dart-define=API_URL=http://localhost:3000` |
| Celular físico na mesma rede Wi-Fi | `flutter run --dart-define=API_URL=http://IP_DO_COMPUTADOR:3000` |

No celular físico, troque `IP_DO_COMPUTADOR` pelo IP do computador na rede (no Windows, rode `ipconfig` e use o "Endereço IPv4", por exemplo `http://192.168.0.10:3000`) e libere a porta 3000 no firewall. A tela de login mostra, na parte de baixo, o endereço do servidor em uso, o que ajuda a conferir.

Para checar o código do app: `flutter test` (testes de unidade) e `flutter analyze` (análise estática).

## 8. Usuário de demonstração

Depois de rodar `npm run seed` na pasta `api`:

| E-mail | Senha |
| --- | --- |
| `demo@clinica.local` | `demo123` |

O seed também cria 2 pacientes fictícios ("Paciente Fictício Ana Exemplo" e "Paciente Fictício Bruno Teste"), cada um com uma anotação de exemplo. Rodar o seed de novo não duplica nada. Todos esses dados são fictícios e servem só para testes e apresentação. Em uso real, não mantenha o usuário de demonstração: crie um usuário por pessoa com `npm run criar-usuario`.

## 9. Segurança e privacidade

Informações de pacientes de psicologia são **dados pessoais sensíveis** pela LGPD (Lei nº 13.709/2018), por se referirem à saúde. O projeto já toma alguns cuidados:

- Senhas guardadas só como hash scrypt com salt; o token de sessão também é guardado só como hash.
- Sessões expiram em 12 horas e todas as rotas de pacientes e anotações exigem login.
- As respostas da API saem com `Cache-Control: no-store`, para não ficarem em cache.
- Cada anotação registra o autor (o usuário logado), o que ajuda a saber quem escreveu o quê.
- A pasta `api/data/` está no `.gitignore`, para o arquivo de dados nunca ir para o repositório.

Para usar de verdade na clínica, e não só como trabalho acadêmico:

- **HTTPS:** publique a API em um servidor com HTTPS (certificado SSL). O `http://` sem criptografia é só para testes na rede local.
- **Backup:** faça cópias de segurança frequentes do arquivo `api/data/db.json`, guardadas em local protegido.
- **Senhas fortes e um usuário por pessoa:** cada profissional e cada pessoa da recepção deve ter o próprio login, sem compartilhar senhas. Remova o usuário de demonstração.
- **Guarda dos registros:** a Resolução CFP nº 001/2009 determina que o registro documental dos serviços psicológicos seja guardado por **no mínimo 5 anos**. Hoje o app exclui de vez o paciente e as anotações dele; para uso real, avalie trocar a exclusão por "arquivar" (o paciente sai da lista, mas o registro é mantido pelo prazo exigido).
- **Nunca suba dados reais para o GitHub:** o repositório é público. Use apenas os dados fictícios do seed em testes, prints e apresentações.

## 10. Equipe

| Nome | RA |
| --- | --- |
| | |
| | |
| | |
| | |
| | |

## 11. Entrega

- O projeto é entregue em um **repositório público no GitHub**, com o código da API, o código do app Flutter, o protótipo de baixa fidelidade (`docs/prototipo/`) e a pesquisa de campo (`docs/pesquisa/`).
- O **link do repositório é enviado pelo Google Classroom**.
- Antes de publicar, confira que a pasta `api/data/` não foi enviada (ela contém os dados dos pacientes) e que a seção "Principais resultados" e a tabela da equipe estão preenchidas.
