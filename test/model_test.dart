import 'package:flutter_test/flutter_test.dart';

import 'package:gestao_financeira/main.dart';

void main() {
  group('Projeto', () {
    test('lê início e fim da vigência', () {
      final p = Projeto(
        id: '1',
        nome: 'Teste',
        vigencia: '01/03/2024 a 28/02/2026',
        fonte: 'CNPq',
        responsavel: 'Fulano',
        orcamento: 1000,
      );
      expect(p.inicioVigencia, DateTime(2024, 3, 1));
      expect(p.fimVigencia, DateTime(2026, 2, 28));
    });

    test('vigência em formato inválido retorna nulo', () {
      final p = Projeto(
        id: '1',
        nome: 'Teste',
        vigencia: 'indefinida',
        fonte: 'CNPq',
        responsavel: 'Fulano',
        orcamento: 1000,
      );
      expect(p.inicioVigencia, isNull);
      expect(p.fimVigencia, isNull);
    });
  });

  group('Rubrica', () {
    test('usa o limite quando informado', () {
      final r = Rubrica(id: '1', nome: 'Diárias', limite: 1600);
      expect(r.limiteEfetivo, 1600);
    });

    test('usa a soma das subrubricas quando não há limite', () {
      final r = Rubrica(
        id: '2',
        nome: 'Passagens',
        limite: 0,
        subrubricas: [
          Subrubrica(
              id: 's1',
              rubricaId: '2',
              nome: 'Ônibus',
              valorUnitario: 200,
              quantidade: 1),
          Subrubrica(
              id: 's2',
              rubricaId: '2',
              nome: 'Avião',
              valorUnitario: 1800,
              quantidade: 1),
        ],
      );
      expect(r.limiteEfetivo, 2000);
    });
  });

  group('Mock', () {
    test('o dashboard ignora lançamentos cancelados', () async {
      Api.usarApiReal = false;
      final antes = await Api.getDashboard('1');
      final rubrica =
          Mock.rubricasPorProjeto['1']!.firstWhere((r) => r.id == '1');
      final l = await Api.criarLancamento(
        projetoId: '1',
        tipo: 'DESPESA',
        data: DateTime(2025, 4, 1),
        descricao: 'Cancelado',
        rubrica: rubrica,
        quantidade: 1,
        valorUnit: 500,
        situacao: 'CANCELADO',
      );
      final depois = await Api.getDashboard('1');
      expect(depois.despesa, antes.despesa);
      Mock.lancamentos.removeWhere((e) => e.id == l.id);
    });
  });
}
