import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task_manager_flutter/data/constants/custom_colors.dart';
import 'package:task_manager_flutter/data/services/fitness_offline_repository.dart';
import 'package:task_manager_flutter/ui/screens/fitness/biblioteca_exercicios_screen.dart';
void main() {
  testWidgets('captura tela real da seleção', (t) async {
    SharedPreferences.setMockInitialValues({});
    final catalogo = await t.runAsync(() => FitnessOfflineRepository().getExercicios());
    final id = catalogo!.first.id;
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(RepaintBoundary(key: const ValueKey('captura'),
      child: MaterialApp(theme: ThemeData(useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: GridColors.primary,
          primary: GridColors.primary)),
        home: BibliotecaExerciciosScreen(modoSelecao: true,
          tituloFicha: 'Prévia da seleção', divisaoDestino: 'Treino A',
          exerciciosNaDivisao: {id}, exerciciosNaFicha: {id: ['Treino A']},
          onPrescrever: (_) {}, onRemover: (_) {}))));
    await t.pumpAndSettle();
    final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('captura')));
    await t.runAsync(() async {
      final imagem = await boundary.toImage(pixelRatio: 1);
      final bytes = await imagem.toByteData(format: ui.ImageByteFormat.png);
      await File('C:/App_Academia/.worktrees/selecao-exercicios-mobile.png')
        .writeAsBytes(bytes!.buffer.asUint8List());
    });
    expect(t.takeException(), isNull);
  });
}
