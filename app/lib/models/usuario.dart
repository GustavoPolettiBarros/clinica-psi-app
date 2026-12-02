import '../utils/json.dart';

/// Usuário da equipe da clínica (profissional ou recepção) que está logado.
class Usuario {
  const Usuario({
    required this.id,
    required this.nome,
    required this.email,
  });

  final String id;
  final String nome;
  final String email;

  factory Usuario.fromJson(Map<String, dynamic> json) {
    return Usuario(
      id: textoOuNull(json['id']) ?? '',
      nome: textoOuNull(json['nome']) ?? '',
      email: textoOuNull(json['email']) ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{'id': id, 'nome': nome, 'email': email};
  }

  @override
  String toString() => 'Usuario($id, $nome)';
}
