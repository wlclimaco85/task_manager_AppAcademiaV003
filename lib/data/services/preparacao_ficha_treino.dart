import 'dart:math';
import '../models/fitness/exercicio_model.dart';
import '../models/fitness/plano_treino_model.dart';
import 'importacao_treino_parser.dart';

String normalizarExercicioImportado(String texto) => texto
    .toLowerCase()
    .trim()
    .replaceAll(RegExp(r'[áàãâ]'), 'a')
    .replaceAll(RegExp(r'[éê]'), 'e')
    .replaceAll('í', 'i')
    .replaceAll(RegExp(r'[óôõ]'), 'o')
    .replaceAll('ú', 'u')
    .replaceAll('ç', 'c')
    .replaceAll(RegExp(r'\s+'), ' ');

String gerarIdTreinoImportado() {
  final random = Random.secure();
  return List.generate(
          8, (_) => random.nextInt(0x10000).toRadixString(16).padLeft(4, '0'))
      .join();
}

class FichaTreinoPreparada {
  final PlanoTreinoModel plano;
  final List<ExercicioModel> novosExercicios;
  const FichaTreinoPreparada(this.plano, [this.novosExercicios = const []]);
}

class PreparacaoFichaTreino {
  static String _id() => gerarIdTreinoImportado();

  /// Clona prescrições; não copia sessões, progresso, vigência ou permissões.
  static PlanoTreinoModel clonar(
    PlanoTreinoModel origem, {
    required String alunoId,
    required String alunoNome,
    required String personalId,
    required String titulo,
    DateTime? agora,
  }) {
    if (alunoId.trim().isEmpty || titulo.trim().isEmpty) {
      throw ArgumentError('Informe o destino e o título da nova ficha.');
    }
    ItemTreinoModel item(ItemTreinoModel e) => ItemTreinoModel(
          id: _id(),
          exercicioId: e.exercicioId,
          exercicioNome: e.exercicioNome,
          grupoMuscular: e.grupoMuscular,
          videoUrl: e.videoUrl,
          series: e.series,
          repeticoes: e.repeticoes,
          cargaSugeridaKg: e.cargaSugeridaKg,
          descansoSegundos: e.descansoSegundos,
          tecnica: e.tecnica,
          observacoes: e.observacoes,
          exerciciosAlternativos: List.of(e.exerciciosAlternativos),
          exercicioBiset:
              e.exercicioBiset == null ? null : item(e.exercicioBiset!),
        );
    return PlanoTreinoModel(
      id: _id(),
      alunoId: alunoId,
      alunoNome: alunoNome,
      personalId: personalId,
      titulo: titulo.trim(),
      objetivo: origem.objetivo,
      dataInicio: (agora ?? DateTime.now()).toIso8601String().split('T').first,
      ativo: true,
      isTemplate: false,
      divisoes: [
        for (final d in origem.divisoes)
          DivisaoTreinoModel(
            id: _id(),
            letra: d.letra,
            nome: d.nome,
            exercicios: d.exercicios.map(item).toList(),
          ),
      ],
    );
  }

  static PlanoTreinoModel importar(
    List<LinhaImportacaoTreino> linhas,
    List<ExercicioModel> exercicios, {
    required String alunoId,
    required String alunoNome,
    required String personalId,
    required String titulo,
  }) {
    if (linhas.isEmpty ||
        linhas.length != exercicios.length ||
        alunoId.trim().isEmpty ||
        titulo.trim().isEmpty) {
      throw ArgumentError('Revise os exercícios, destino e título.');
    }
    final grupos = <String, List<ItemTreinoModel>>{};
    for (var i = 0; i < linhas.length; i++) {
      final l = linhas[i], e = exercicios[i];
      (grupos[l.treino] ??= []).add(
        ItemTreinoModel(
          id: _id(),
          exercicioId: e.id,
          exercicioNome: e.nome,
          grupoMuscular: e.grupoMuscular,
          videoUrl: e.videoUrl,
          series: l.series,
          repeticoes: l.repeticoes,
          cargaSugeridaKg: l.carga,
          descansoSegundos: l.descanso,
          observacoes: l.observacoes,
        ),
      );
    }
    if (grupos.length > 6) throw ArgumentError('Máximo de 6 divisões.');
    final letras = <String, String>{};
    final disponiveis = ['A', 'B', 'C', 'D', 'E', 'F'];
    for (final nome in grupos.keys) {
      final match = RegExp(r'^(?:treino\s*)?([a-f])$', caseSensitive: false)
          .firstMatch(nome.trim());
      final letra = match?.group(1)?.toUpperCase();
      if (letra != null && disponiveis.remove(letra)) letras[nome] = letra;
    }
    for (final nome in grupos.keys.where((nome) => !letras.containsKey(nome))) {
      letras[nome] = disponiveis.removeAt(0);
    }
    return PlanoTreinoModel(
      id: _id(),
      alunoId: alunoId,
      alunoNome: alunoNome,
      personalId: personalId,
      titulo: titulo.trim(),
      objetivo: '',
      dataInicio: DateTime.now().toIso8601String().split('T').first,
      divisoes: [
        for (var i = 0; i < grupos.length; i++)
          DivisaoTreinoModel(
            id: _id(),
            letra: letras[grupos.keys.elementAt(i)]!,
            nome: grupos.keys.elementAt(i),
            exercicios: grupos.values.elementAt(i),
          ),
      ],
    );
  }
}
