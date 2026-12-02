# Protótipo de baixa fidelidade

Wireframes das quatro telas do app da clínica, em tons de cinza e no estilo de rascunho. Cada tela mostra, no rodapé, quais rotas da API ela consome. Os nomes, telefones e e-mails que aparecem nas telas são fictícios.

O trabalho pede no mínimo três telas que integram e consomem as APIs do projeto. O protótipo tem quatro, e todas consomem a API.

## Telas

### 1. Login

![Tela 1: Login](01-login.svg)

A pessoa da equipe entra com e-mail e senha. Se der certo, o app guarda o token da sessão e abre a lista de pacientes. Se der errado, aparece a mensagem de erro logo abaixo do campo de senha.

### 2. Lista de pacientes

![Tela 2: Lista de pacientes](02-lista-pacientes.svg)

Mostra todos os pacientes em ordem alfabética. O campo de busca filtra por nome, telefone ou e-mail. A lixeira exclui o paciente depois de uma confirmação, o botão "Novo paciente" abre o cadastro e o botão "Sair" encerra a sessão.

### 3. Cadastro e edição de paciente

![Tela 3: Cadastro de paciente](03-cadastro-paciente.svg)

O mesmo formulário serve para criar e para editar um paciente. Só o nome é obrigatório. A data de nascimento aparece como dd/mm/aaaa na tela e vai para a API no formato AAAA-MM-DD.

### 4. Detalhe do paciente e anotações

![Tela 4: Detalhe do paciente e anotações](04-detalhe-anotacoes.svg)

Mostra os dados do paciente, os botões para editar e excluir e a lista de anotações de sessão, da mais recente para a mais antiga. Cada anotação mostra a data e o horário do salvamento, o autor (quem estava logado ao escrever) e o texto. Logo abaixo do título "Anotações" fica o campo "Nova anotação": a pessoa escreve direto na ficha e toca em "Salvar anotação" para adicionar um registro. A lixeira de cada anotação a remove.

## Fluxo de navegação

```mermaid
flowchart TD
    L["01 Login"] -->|"Entrar: POST /auth/login"| P["02 Lista de pacientes"]
    P -->|"Novo paciente"| C["03 Cadastro de paciente"]
    P -->|"Toque no paciente"| D["04 Detalhe e anotações"]
    P -->|"Lixeira e confirmação: DELETE /pacientes/:id"| P
    C -->|"Salvar novo: POST /pacientes"| P
    D -->|"Editar"| C
    C -->|"Salvar edição: PUT /pacientes/:id"| D
    D -->|"Excluir e confirmação: DELETE /pacientes/:id"| P
    D -->|"Salvar anotação ou excluir anotação"| D
    P -->|"Sair: POST /auth/logout"| L
    X(["Qualquer tela recebe 401"]) -.->|"Sessão expirada"| L
```

## Telas e rotas da API consumidas

Todas as chamadas, menos o login, enviam o cabeçalho `Authorization: Bearer <token>`. Se a API responder 401 (sessão inválida ou expirada, depois de 12 horas), o app volta para a tela de login.

| Tela | Arquivo | Rotas consumidas | Quando a rota é chamada |
|---|---|---|---|
| 1. Login | `01-login.svg` | `POST /auth/login` | Ao tocar em "Entrar" |
| 2. Lista de pacientes | `02-lista-pacientes.svg` | `GET /pacientes?busca=` | Ao abrir a tela e ao digitar na busca |
| | | `DELETE /pacientes/:id` | Ao confirmar a exclusão pela lixeira |
| | | `POST /auth/logout` | Ao tocar em "Sair" |
| 3. Cadastro de paciente | `03-cadastro-paciente.svg` | `POST /pacientes` | Ao salvar um paciente novo |
| | | `PUT /pacientes/:id` | Ao salvar a edição de um paciente |
| 4. Detalhe e anotações | `04-detalhe-anotacoes.svg` | `GET /pacientes/:id` | Ao abrir a tela e ao voltar da edição |
| | | `GET /pacientes/:id/anotacoes` | Ao abrir a tela e depois de incluir ou excluir anotação |
| | | `POST /pacientes/:id/anotacoes` | Ao salvar uma nova anotação |
| | | `DELETE /pacientes/:id/anotacoes/:anotacaoId` | Ao confirmar a exclusão de uma anotação |
| | | `DELETE /pacientes/:id` | Ao confirmar a exclusão do paciente |

## Como gerar imagens PNG (para o relatório escrito)

Os arquivos SVG abrem em qualquer navegador. Para gerar um PNG de cada tela no Windows, use o Edge em modo headless:

```powershell
& "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe" --headless=new --disable-gpu --hide-scrollbars --window-size=400,880 --screenshot="C:\temp\01-login.png" "file:///C:/caminho/para/docs/prototipo/01-login.svg"
```

Troque o nome do arquivo para gerar as outras telas. Os PNG gerados não precisam ficar no repositório.
