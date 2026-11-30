import 'package:flutter/material.dart';
import 'package:task_manager_flutter/data/constants/custom_colors.dart';
import 'package:task_manager_flutter/data/services/fitness_offline_repository.dart';
import 'package:task_manager_flutter/ui/screens/fitness/biblioteca_exercicios_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final catalogo = await FitnessOfflineRepository().getExercicios();
  final id = catalogo.first.id;
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true,
      scaffoldBackgroundColor: GridColors.background,
      colorScheme: ColorScheme.fromSeed(seedColor: GridColors.primary,
        primary: GridColors.primary)),
    home: BibliotecaExerciciosScreen(modoSelecao: true,
      tituloFicha: 'Prévia da seleção', divisaoDestino: 'Treino A',
      exerciciosNaDivisao: {id}, exerciciosNaFicha: {id: ['Treino A']},
      onPrescrever: (_) {}, onRemover: (_) {}),
  ));
}
