// Testes de unidade dos modelos e das funções de data.
//
// Todos os dados abaixo são fictícios e servem só para os testes.
// Para rodar: dentro da pasta app, execute "flutter test".

import 'package:clinica_psi/models/anotacao.dart';
import 'package:clinica_psi/models/paciente.dart';
import 'package:clinica_psi/models/usuario.dart';
import 'package:clinica_psi/utils/datas.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final pacienteJson = <String, dynamic>{
    'id': '00000000-0000-4000-8000-000000000001',
    'nome': 'Maria Exemplo da Silva',
    'dataNascimento': '1990-05-20',
    'telefone': '(11) 90000-0000',
    'email': 'maria.exemplo@exemplo.com',
    'contatoEmergencia': 'Pessoa Fictícia (11) 90000-0001',
    'observacoes': 'Paciente fictícia usada nos testes.',
    'criadoEm': '2026-01-10T12:00:00.000Z',
    'atualizadoEm': '2026-01-11T08:30:00.000Z',
  };

  final anotacaoJson = <String, dynamic>{
    'id': '00000000-0000-4000-8000-0000000000a1',
    'pacienteId': '00000000-0000-4000-8000-000000000001',
    'data': '2026-03-07',
    'texto': 'Sessão de exemplo com texto fictício.\nSegunda linha.',
    'autor': 'Usuária Demonstração',
    'criadoEm': '2026-03-07T14:00:00.000Z',
  };

  group('Paciente', () {
    test('fromJson e toJson fazem ida e volta sem perder dados', () {
      final paciente = Paciente.fromJson(pacienteJson);
      expect(paciente.toJson(), equals(pacienteJson));
    });

    test('lê os campos com os tipos certos', () {
      final paciente = Paciente.fromJson(pacienteJson);
      expect(paciente.id, '00000000-0000-4000-8000-000000000001');
      expect(paciente.nome, 'Maria Exemplo da Silva');
      expect(paciente.dataNascimento, '1990-05-20');
      expect(paciente.contatoEmergencia, 'Pessoa Fictícia (11) 90000-0001');
    });

    test('campos opcionais ausentes ou vazios viram null', () {
      final paciente = Paciente.fromJson(<String, dynamic>{
        'id': 'abc',
        'nome': 'Paciente Teste',
        'telefone': '',
        'email': null,
      });
      expect(paciente.dataNascimento, isNull);
      expect(paciente.telefone, isNull);
      expect(paciente.email, isNull);
      expect(paciente.contatoEmergencia, isNull);
      expect(paciente.observacoes, isNull);
      expect(paciente.idade, isNull);
      expect(paciente.dataNascimentoFormatada, isEmpty);
    });

    test('toJsonEnvio leva só os campos que o usuário preenche', () {
      final corpo = Paciente.fromJson(pacienteJson).toJsonEnvio();
      expect(corpo.containsKey('id'), isFalse);
      expect(corpo.containsKey('criadoEm'), isFalse);
      expect(corpo.containsKey('atualizadoEm'), isFalse);
      expect(corpo['nome'], 'Maria Exemplo da Silva');
      expect(corpo['dataNascimento'], '1990-05-20');
      expect(corpo['telefone'], '(11) 90000-0000');
    });

    test('formata a data de nascimento como dd/mm/aaaa', () {
      final paciente = Paciente.fromJson(pacienteJson);
      expect(paciente.dataNascimentoFormatada, '20/05/1990');
    });

    test('calcula a idade considerando o dia do aniversário', () {
      final paciente = Paciente.fromJson(pacienteJson);
      expect(paciente.idadeEm(DateTime(2026, 5, 19)), 35);
      expect(paciente.idadeEm(DateTime(2026, 5, 20)), 36);
      expect(paciente.idadeEm(DateTime(2026, 12, 31)), 36);
    });

    test('gera as iniciais do primeiro e do último nome', () {
      expect(Paciente.fromJson(pacienteJson).iniciais, 'MS');
      expect(const Paciente(nome: 'ana').iniciais, 'A');
      expect(const Paciente(nome: '   ').iniciais, '?');
    });
  });

  group('Anotacao', () {
    test('fromJson e toJson fazem ida e volta sem perder dados', () {
      final anotacao = Anotacao.fromJson(anotacaoJson);
      expect(anotacao.toJson(), equals(anotacaoJson));
    });

    test('formata a data da sessão como dd/mm/aaaa', () {
      expect(Anotacao.fromJson(anotacaoJson).dataFormatada, '07/03/2026');
    });
  });

  group('Usuario', () {
    test('fromJson e toJson fazem ida e volta', () {
      final json = <String, dynamic>{
        'id': 'u1',
        'nome': 'Usuária Demonstração',
        'email': 'demo@clinica.local',
      };
      expect(Usuario.fromJson(json).toJson(), equals(json));
    });
  });

  group('Funções de data', () {
    test('converte entre DateTime e YYYY-MM-DD', () {
      expect(dataParaIso(DateTime(2026, 3, 7)), '2026-03-07');
      expect(lerDataIso('2026-03-07'), DateTime(2026, 3, 7));
    });

    test('recusa datas inválidas ou em outro formato', () {
      expect(lerDataIso('2023-02-30'), isNull);
      expect(lerDataIso('07/03/2026'), isNull);
      expect(lerDataIso(''), isNull);
      expect(lerDataIso(null), isNull);
    });

    test('formata para o padrão brasileiro', () {
      expect(formatarDataBr('2026-03-07'), '07/03/2026');
      expect(formatarDataBr(null), '');
      expect(formatarDataBr('texto qualquer'), 'texto qualquer');
      expect(formatarDateTimeBr(DateTime(2026, 12, 2)), '02/12/2026');
    });

    test('idade de quem ainda não nasceu é nula', () {
      expect(
        calcularIdade('2030-01-01', referencia: DateTime(2026, 1, 1)),
        isNull,
      );
    });

    test('texto da idade no singular e no plural', () {
      expect(textoIdade(1), '1 ano');
      expect(textoIdade(0), '0 anos');
      expect(textoIdade(34), '34 anos');
    });

    test('formata data e horário do salvamento como dd/mm/aaaa às HH:mm', () {
      // Sem "Z" no final, o texto é lido no horário local do aparelho, então
      // o resultado não depende do fuso de quem roda o teste.
      final local = DateTime(2026, 3, 7, 9, 5).toIso8601String();
      expect(formatarInstanteComHoraBr(local), '07/03/2026 às 09:05');
      expect(formatarInstanteComHoraBr(null), '');
      expect(formatarInstanteComHoraBr('texto qualquer'), '');
    });

    test('anotação mostra data e horário, ou só a data sem criadoEm', () {
      final comHora = Anotacao(
        id: 'a1',
        pacienteId: 'p1',
        data: '2026-03-07',
        texto: 'Texto fictício.',
        autor: 'Usuária Demonstração',
        criadoEm: DateTime(2026, 3, 7, 14, 30).toIso8601String(),
      );
      expect(comHora.dataHoraFormatada, '07/03/2026 às 14:30');

      const semHora = Anotacao(
        id: 'a2',
        pacienteId: 'p1',
        data: '2026-03-07',
        texto: 'Texto fictício.',
        autor: 'Usuária Demonstração',
      );
      expect(semHora.dataHoraFormatada, '07/03/2026');
    });
  });
}
