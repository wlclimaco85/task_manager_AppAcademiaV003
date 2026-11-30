import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task_manager_flutter/data/models/auth_utility.dart';
import 'package:task_manager_flutter/data/models/login_model.dart';
import 'package:task_manager_flutter/data/services/registro_fitness_pessoal.dart';
import 'package:task_manager_flutter/data/services/compartilhamento_aluno_service.dart';
import 'package:task_manager_flutter/ui/widgets/permissoes_aluno_dialog.dart';
import 'package:task_manager_flutter/ui/screens/fitness/avaliacao_fisica_pro_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AuthUtility.userInfo = LoginModel(
        token: 't', login: Login(id: 101, tipoLogin: LoginEnum.APP_PERSONAL));
  });
  tearDown(() => AuthUtility.userInfo = LoginModel());
  test('dados pessoais do personal excluem prescricoes de alunos', () {
    expect(registroFitnessPessoal({'alunoId': '101'}), true);
    expect(registroFitnessPessoal({'alunoId': '202'}), false);
    expect(registroFitnessPessoal({'alunoId': '101', 'alunoCadastroId': 101}),
        false);
  });
  test('403 nao vira lista vazia nem revela dados privados', () async {
    await http.runWithClient(() async {
      await expectLater(
          CompartilhamentoAlunoService().dados('9', 'medicamentos'),
          throwsStateError);
    }, () => MockClient((_) async => http.Response('{}', 403)));
  });
  testWidgets('popup deixa treino marcado e bloqueado e respeita escolhas',
      (t) async {
    t.view.physicalSize = const Size(390, 1000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    Map? enviado;
    await http.runWithClient(() async {
      await t.pumpWidget(MaterialApp(
          home: Builder(
              builder: (c) => Scaffold(
                  body: TextButton(
                      onPressed: () => mostrarPermissoesAluno(c, {
                            'alunoCadastroId': 9,
                            'personalNome': 'Personal vinculado',
                            'permissoes': {}
                          }),
                      child: const Text('Abrir'))))));
      await t.tap(find.text('Abrir'));
      await t.pumpAndSettle();
      final treino = t.widget<SwitchListTile>(
          find.widgetWithText(SwitchListTile, 'Treinos'));
      expect(treino.value, true);
      expect(treino.onChanged, isNull);
      expect(
          t
              .widget<SwitchListTile>(
                  find.widgetWithText(SwitchListTile, 'Medicamentos'))
              .value,
          false);
      await t.tap(find.text('Dieta'));
      await t.pumpAndSettle();
      await t.tap(find.text('Sim, permitir selecionados'));
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)));
      await t.pumpAndSettle();
      expect(enviado!['permissoes']['treinos'], true);
      expect(enviado!['permissoes']['dietas'], true);
      expect(enviado!['permissoes']['medicamentos'], false);
      expect(t.takeException(), isNull);
    },
        () => MockClient((q) async {
              enviado = jsonDecode(q.body);
              return http.Response('{}', 200);
            }));
  });
  testWidgets('avaliacao inicia sem medidas ficticias e nao salva incompleta',
      (t) async {
    Map<String, dynamic>? salvo;
    await t.pumpWidget(MaterialApp(
        home: AvaliacaoFisicaProScreen(
            alunoNome: 'Aluno',
            alunoId: '9',
            onSalvar: (d) async {
              salvo = d;
            })));
    await t.pumpAndSettle();
    expect(find.textContaining('Informe idade'), findsOneWidget);
    expect(find.text('78.5'), findsNothing);
    final botao = find.byTooltip('Salvar Avaliação');
    await t.tap(botao);
    await t.pumpAndSettle();
    expect(salvo, isNull);
    expect(find.textContaining('preencha todas as dobras'), findsOneWidget);
  });
}
