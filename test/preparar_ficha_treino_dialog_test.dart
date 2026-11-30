import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task_manager_flutter/data/models/fitness/exercicio_model.dart';
import 'package:task_manager_flutter/data/models/fitness/plano_treino_model.dart';
import 'package:task_manager_flutter/data/services/importacao_treino_parser.dart';
import 'package:task_manager_flutter/data/services/preparacao_ficha_treino.dart';
import 'package:task_manager_flutter/ui/widgets/preparar_ficha_treino_dialog.dart';

void main() {
  const origem = PlanoTreinoModel(
      id: 'p',
      alunoId: 'origem',
      alunoNome: 'Aluno origem',
      personalId: 'personal',
      titulo: 'Ficha origem',
      dataInicio: '2026-01-01',
      divisoes: [
        DivisaoTreinoModel(id: 'd', letra: 'A', nome: 'Costas', exercicios: [
          ItemTreinoModel(
              id: 'i',
              exercicioId: 'r',
              exercicioNome: 'Remada',
              grupoMuscular: 'Costas')
        ])
      ]);
  const conhec =
      ExercicioModel(id: 'r', nome: 'Remada', grupoMuscular: 'Costas');
  const linhas = [
    LinhaImportacaoTreino(
        numero: 2,
        treino: 'A',
        exercicio: 'Remada',
        grupo: 'Costas',
        series: 4,
        repeticoes: '8 a 12',
        carga: 10,
        descanso: 60),
    LinhaImportacaoTreino(
        numero: 3,
        treino: 'A',
        exercicio: 'Novo',
        grupo: 'Costas',
        series: 3,
        repeticoes: '10',
        carga: 5,
        descanso: 30),
  ];
  Future<void> tocar(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets(
      'clonar exige aluno e ficha, retorna destino sem salvar na prévia',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    FichaTreinoPreparada? resultado;
    await t.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => TextButton(
                onPressed: () async {
                  resultado = await showDialog<FichaTreinoPreparada>(
                      context: context,
                      builder: (_) => const PrepararFichaTreinoDialog(
                          alunoId: 'destino',
                          alunoNome: 'Aluno destino',
                          personalId: 'personal',
                          origens: [origem]));
                },
                child: const Text('Abrir')))));
    await tocar(t, find.text('Abrir'));
    await tocar(
        t,
        find.widgetWithText(
            DropdownButtonFormField<String>, 'Aluno de origem'));
    await tocar(t, find.text('Aluno origem').last);
    await tocar(
        t,
        find.widgetWithText(
            DropdownButtonFormField<String>, 'Ficha de origem'));
    await tocar(t, find.text('Ficha origem').last);
    await tocar(t, find.text('Revisar no montador'));
    expect(resultado!.plano.alunoId, 'destino');
    expect(resultado!.plano.id, isNot('p'));
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
  });
  testWidgets(
      'importação só confirma exercício novo após revisão explícita e não grava',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    FichaTreinoPreparada? resultado;
    await t.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => TextButton(
                onPressed: () async {
                  resultado = await showDialog<FichaTreinoPreparada>(
                      context: context,
                      builder: (_) => PrepararFichaTreinoDialog(
                          alunoId: 'destino',
                          alunoNome: 'Aluno destino',
                          personalId: 'personal',
                          origens: const [],
                          importar: true,
                          catalogo: const [conhec],
                          selecionarArquivo: () async => PlatformFile(
                              name: 'treino.csv', size: 1, bytes: Uint8List(1)),
                          interpretarArquivo: (_) async => linhas));
                },
                child: const Text('Abrir')))));
    await tocar(t, find.text('Abrir'));
    await tocar(t, find.text('Selecionar arquivo'));
    await tocar(t, find.text('Revisar no montador'));
    expect(resultado, isNull);
    expect(find.text('Revise os exercícios pendentes antes de continuar.'),
        findsOneWidget);
    await t.drag(
        find.byType(SingleChildScrollView).first, const Offset(0, -400));
    await t.pumpAndSettle();
    await tocar(t, find.byType(Checkbox));
    await tocar(t, find.text('Revisar no montador'));
    expect(resultado!.novosExercicios.single.nome, 'Novo');
    expect(resultado!.plano.divisoes.single.exercicios.first.exercicioId, 'r');
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    expect(t.takeException(), isNull);
  });
}
