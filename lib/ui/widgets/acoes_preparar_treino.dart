import 'package:flutter/material.dart';
import '../../data/models/auth_utility.dart';
import '../../data/models/fitness/plano_treino_model.dart';
import '../../data/services/fitness_offline_repository.dart';
import '../../data/services/personal_gestao_offline_repository.dart';
import '../../data/services/preparacao_ficha_treino.dart';
import '../../data/services/registro_fitness_pessoal.dart';
import '../../data/utils/fitness_access.dart';
import '../screens/fitness/montador_treino_screen.dart';
import 'preparar_ficha_treino_dialog.dart';

Future<PlanoTreinoModel?> prepararTreinoParaDestino(BuildContext context,
    {String? alunoId, String? alunoNome, bool importar = false}) async {
  final conta = AuthUtility.userInfo.login?.id?.toString();
  if (conta == null) return null;
  final repo = PersonalGestaoOfflineRepository();
  try {
    final origens = <PlanoTreinoModel>[];
    if (!importar) {
      origens.addAll((await FitnessOfflineRepository().getPlanosTreino())
          .where((p) => registroFitnessPessoal(p.toMap())));
      if (podeGerenciarAlunos()) {
        final alunos = await repo.getAlunos();
        for (final a in alunos) {
          origens.addAll(await repo.getFichasAluno(a.id));
        }
      }
    }
    if (!context.mounted || AuthUtility.userInfo.login?.id?.toString() != conta)
      return null;
    final preparada = await showDialog<FichaTreinoPreparada>(
        context: context,
        builder: (_) => PrepararFichaTreinoDialog(
            alunoId: alunoId ?? conta,
            alunoNome: alunoNome ?? AuthUtility.userInfo.login?.nome ?? '',
            personalId: alunoId == null ? '' : conta,
            origens: origens,
            importar: importar));
    if (preparada == null ||
        !context.mounted ||
        AuthUtility.userInfo.login?.id?.toString() != conta) return null;
    return await Navigator.push<PlanoTreinoModel>(
        context,
        MaterialPageRoute(
            builder: (_) => MontadorTreinoScreen(
                planoParaEditar: preparada.plano,
                alunoId: alunoId,
                alunoNome: alunoNome,
                novosExercicios: preparada.novosExercicios,
                contaDoRascunho: conta)));
  } catch (e) {
    if (context.mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e is StateError
              ? e.message.toString()
              : 'Não foi possível carregar as fichas autorizadas. Verifique a conexão.')));
    return null;
  }
}
