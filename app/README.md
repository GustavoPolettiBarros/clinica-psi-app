# Clínica Psi: app Flutter

App da clínica de psicologia para a equipe cadastrar, editar e excluir pacientes e registrar anotações de sessão. Os dados ficam na API da pasta `../api`, então todos os usuários enxergam as mesmas informações.

## Pré-requisitos

- Flutter 3 instalado (`flutter doctor` sem erros para o alvo que você vai usar).
- A API rodando (veja `../api/README.md`). Para ter um usuário de teste: dentro de `api`, rode `npm run seed` (cria `demo@clinica.local` com a senha `demo123` e 2 pacientes fictícios).

## 1. Gerar as pastas de plataforma

O app foi criado só com o código (`lib/`, `test/`, `pubspec.yaml`), sem as pastas `android/`, `web/` e `windows/`. Para gerá-las, dentro da pasta `app`:

```bash
flutter create . --project-name clinica_psi --platforms=android,web,windows
flutter pub get
```

O `flutter create` não sobrescreve arquivos que já existem, então `lib/` e `test/` ficam como estão.

## 2. Liberar HTTP no Android

A API local usa `http://` (sem SSL), que o Android bloqueia por padrão. Abra `android/app/src/main/AndroidManifest.xml` e adicione `android:usesCleartextTraffic="true"` na tag `<application>`:

```xml
<application
    android:label="Clínica Psi"
    android:usesCleartextTraffic="true"
    ...>
```

(Trocar `android:label` para "Clínica Psi" é opcional: é o nome que aparece embaixo do ícone no celular.)

Para gerar um APK de release, confira também se o mesmo arquivo tem `<uses-permission android:name="android.permission.INTERNET"/>` (fora da tag `<application>`).

## 3. Rodar apontando para a API

O endereço da API vem de `lib/config.dart`. O padrão é `http://10.0.2.2:3000`, que é o computador visto de dentro do emulador Android. Para outros alvos, use `--dart-define=API_URL=...`:

| Onde o app roda | Comando |
| --- | --- |
| Emulador Android | `flutter run` |
| Chrome | `flutter run -d chrome --dart-define=API_URL=http://localhost:3000` |
| Windows | `flutter run -d windows --dart-define=API_URL=http://localhost:3000` |
| Celular físico (mesmo Wi-Fi) | `flutter run --dart-define=API_URL=http://IP_DO_COMPUTADOR:3000` |

No celular físico, troque `IP_DO_COMPUTADOR` pelo IP do PC na rede (no Windows, `ipconfig`) e libere a porta 3000 no firewall. A tela de login mostra o endereço em uso na parte de baixo, o que ajuda a conferir.

## Testes e análise

```bash
flutter test      # testes dos modelos e das funções de data
flutter analyze   # verificação estática do código
```

## Estrutura

```
lib/
  main.dart                     tema e tela inicial
  config.dart                   endereço da API
  models/                       Paciente, Anotacao, Usuario (fromJson/toJson)
  services/api_service.dart     chamadas HTTP, token em memória, erros
  screens/                      login, lista, formulário e ficha do paciente
  utils/                        datas, mensagens, diálogos de confirmação
  widgets/                      componentes reutilizados
test/widget_test.dart           testes de unidade
```

## Observações

- O login vale por 12 horas. Quando a sessão expira, o app avisa e volta para a tela de login.
- Para ver o que outros usuários mudaram, toque no botão "Atualizar" (setas circulares) na barra do topo da lista e da ficha do paciente. No celular também dá para puxar a lista para baixo.
- O calendário de data de nascimento aparece em inglês porque o app não usa pacotes de localização. Para traduzi-lo, adicione `flutter_localizations` e configure `localizationsDelegates` e `supportedLocales` no `MaterialApp`.
- Use apenas dados fictícios em testes e apresentações.
