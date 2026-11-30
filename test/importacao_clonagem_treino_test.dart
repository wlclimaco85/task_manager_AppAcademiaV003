import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:excel/excel.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:task_manager_flutter/data/models/fitness/exercicio_model.dart';
import 'package:task_manager_flutter/data/models/fitness/plano_treino_model.dart';
import 'package:task_manager_flutter/data/services/importacao_treino_parser.dart';
import 'package:task_manager_flutter/data/services/preparacao_ficha_treino.dart';

void main() {
  final parser = ImportacaoTreinoParser();
  Uint8List csv(String s) => Uint8List.fromList(utf8.encode(s));
  const header = ImportacaoTreinoParser.colunas;
  test('CSV preserva ordem, decimal brasileiro e observação com aspas',
      () async {
    final linhas = await parser.parse('mfit.csv',
        csv('$header\nA;Remada;Costas;4;8 a 12;12,5;60;"Controlar; descida"\nB;Tríceps;Tríceps;3;10;0;30;'));
    expect(linhas.map((l) => l.treino), ['A', 'B']);
    expect(linhas.first.carga, 12.5);
    expect(linhas.first.observacoes, 'Controlar; descida');
    expect(linhas.last.carga, 0);
  });
  test('não inventa colunas ausentes, nem converte valores inválidos em padrão',
      () async {
    await expectLater(parser.parse('x.csv', csv('treino;exercicio\nA;Remada')),
        throwsFormatException);
    for (final valor in ['-1', 'NaN', 'Infinity', 'abc']) {
      await expectLater(
          parser.parse(
              'x.csv', csv('$header\nA;Remada;Costas;4;8 a 12;$valor;60;')),
          throwsFormatException);
    }
    await expectLater(
        parser.parse('x.csv', csv('$header\nA;Remada;Costas;4;8 a 12;;60;')),
        throwsFormatException);
    await expectLater(
        parser.parse('x.csv',
            csv('$header;biset\nA;Remada;Costas;4;8 a 12;10;60;;Tríceps')),
        throwsFormatException);
  });
  test('Excel e PDF tabular usam o mesmo contrato', () async {
    final excel = Excel.createExcel();
    excel[excel.getDefaultSheet()!].appendRow(header.split(';'));
    excel[excel.getDefaultSheet()!]
        .appendRow(['A', 'Remada', 'Costas', 4, '8 a 12', 10, 60, '']);
    final linhas =
        await parser.parse('mycoach.xlsx', Uint8List.fromList(excel.encode()!));
    expect(linhas.single.series, 4);
    final pdf = PdfDocument();
    pdf.pages.add().graphics.drawString(
        '$header\nA;Remada;Costas;4;8 a 12;10;60;',
        PdfStandardFont(PdfFontFamily.helvetica, 7));
    final bytes = Uint8List.fromList(await pdf.save());
    pdf.dispose();
    expect((await parser.parse('treino.pdf', bytes)).single.descanso, 60);
    final vazio = PdfDocument()..pages.add();
    final scan = Uint8List.fromList(await vazio.save());
    vazio.dispose();
    await expectLater(parser.parse('scan.pdf', scan), throwsFormatException);
  });
  test(
      'clonar troca todos os IDs e destino sem compartilhar listas ou histórico',
      () {
    const e = ItemTreinoModel(
        id: 'i',
        exercicioId: 'ex',
        exercicioNome: 'Remada',
        grupoMuscular: 'Costas',
        series: 4,
        cargaSugeridaKg: 20,
        tecnica: 'Bi-set',
        exerciciosAlternativos: ['Puxada'],
        exercicioBiset: ItemTreinoModel(
            id: 'b',
            exercicioId: 'tr',
            exercicioNome: 'Tríceps',
            grupoMuscular: 'Tríceps',
            series: 4));
    const origem = PlanoTreinoModel(
        id: 'p',
        alunoId: 'origem',
        alunoNome: 'Origem',
        personalId: 'p1',
        titulo: 'ABC',
        objetivo: 'Força',
        dataInicio: '2020-01-01',
        dataValidade: '2020-02-01',
        ativo: false,
        isTemplate: true,
        divisoes: [
          DivisaoTreinoModel(
              id: 'd', letra: 'A', nome: 'Costas', exercicios: [e])
        ]);
    final clone = PreparacaoFichaTreino.clonar(origem,
        alunoId: 'destino',
        alunoNome: 'Destino',
        personalId: 'p2',
        titulo: 'Minha cópia',
        agora: DateTime(2026, 10, 16));
    expect(clone.id, isNot(origem.id));
    expect(clone.alunoId, 'destino');
    expect(clone.personalId, 'p2');
    expect(clone.dataValidade, isNull);
    expect(clone.ativo, isTrue);
    expect(clone.isTemplate, isFalse);
    expect(clone.dataInicio, '2026-10-16');
    final copia = clone.divisoes.single.exercicios.single;
    expect(clone.divisoes.single.id, isNot('d'));
    expect(copia.id, isNot('i'));
    expect(copia.exercicioBiset!.id, isNot('b'));
    expect(copia.cargaSugeridaKg, 20);
    copia.exerciciosAlternativos.add('Outra');
    expect(e.exerciciosAlternativos, ['Puxada']);
    clone.divisoes.single.exercicios.clear();
    expect(origem.divisoes.single.exercicios.length, 1);
  });
  test('importar cria ficha só no destino, preservando divisão e ordem',
      () async {
    final linhas = await parser.parse('x.csv',
        csv('$header\nB;Remada;Costas;4;8 a 12;20;60;\nA;Tríceps;Tríceps;3;10;10;30;'));
    final p = PreparacaoFichaTreino.importar(
        linhas,
        const [
          ExercicioModel(
              id: 'a', nome: 'Remada baixa', grupoMuscular: 'Costas'),
          ExercicioModel(
              id: 'b', nome: 'Tríceps corda', grupoMuscular: 'Tríceps')
        ],
        alunoId: 'destino',
        alunoNome: 'Destino',
        personalId: 'p',
        titulo: 'Ficha');
    expect(p.divisoes.map((d) => d.nome), ['B', 'A']);
    expect(p.divisoes.map((d) => d.letra), ['B', 'A']);
    expect(p.divisoes.first.exercicios.single.exercicioNome, 'Remada baixa');
    expect(p.alunoId, 'destino');
    expect(p.objetivo, isEmpty);
    expect(p.divisoes.first.exercicios.single.cargaSugeridaKg, 20);
  });
}
