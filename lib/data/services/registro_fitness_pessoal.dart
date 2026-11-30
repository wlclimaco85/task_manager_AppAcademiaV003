import '../models/auth_utility.dart';
import '../utils/fitness_access.dart';

/// Prescrições de alunos não são registros pessoais do profissional.
bool registroFitnessPessoal(Map<String, dynamic> registro) {
  if (!podeGerenciarAlunos()) return true;
  if (registro['alunoCadastroId'] != null) return false;
  final aluno = registro['alunoId']?.toString() ?? '';
  if (aluno.isNotEmpty && aluno != AuthUtility.userInfo.login?.id?.toString())
    return false;
  return true;
}
