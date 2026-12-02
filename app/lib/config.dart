// Configuração do endereço da API da clínica.
//
// O valor padrão, http://10.0.2.2:3000, é o endereço do computador visto de
// dentro do emulador Android (10.0.2.2 aponta para o "localhost" do PC).
//
// Para outros alvos, informe o endereço na hora de rodar o app:
//   * Chrome ou Windows, com a API no mesmo computador:
//       flutter run -d chrome --dart-define=API_URL=http://localhost:3000
//       flutter run -d windows --dart-define=API_URL=http://localhost:3000
//   * Celular físico na mesma rede Wi-Fi: use o IP do computador na rede,
//     por exemplo:
//       flutter run --dart-define=API_URL=http://192.168.0.10:3000

/// Endereço base da API (sem barra no final).
const String apiBaseUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://10.0.2.2:3000',
);
