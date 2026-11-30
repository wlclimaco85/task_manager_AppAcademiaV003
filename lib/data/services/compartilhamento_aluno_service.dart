import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/auth_utility.dart';
import '../utils/api_links.dart';
import '../utils/tenant_context.dart';

class CompartilhamentoAlunoService {
  String get _base => ApiLinks.fitnessResumo.replaceFirst('/resumo', '');
  Future<dynamic> requisitar(
    String caminho, {
    Map<String, dynamic>? dados,
    String? metodo,
  }) async {
    final conta = AuthUtility.userInfo;
    final headers = {
      ...TenantContext.headers,
      'Content-Type': 'application/json',
    };
    final uri = Uri.parse('$_base$caminho');
    final resposta = await (dados == null
            ? http.get(uri, headers: headers)
            : metodo == 'POST'
                ? http.post(uri, headers: headers, body: jsonEncode(dados))
                : http.put(uri, headers: headers, body: jsonEncode(dados)))
        .timeout(const Duration(seconds: 20));
    if (!identical(AuthUtility.userInfo, conta) &&
        (AuthUtility.userInfo.login?.id != conta.login?.id ||
            AuthUtility.userInfo.token != conta.token))
      throw StateError('A conta mudou. Abra a tela novamente.');
    if (resposta.statusCode == 403)
      throw StateError('O aluno ainda não autorizou o acesso a esta área.');
    if (resposta.statusCode != 200 && resposta.statusCode != 201)
      throw StateError(
        'Não foi possível concluir. Confira a conexão e tente novamente.',
      );
    return jsonDecode(utf8.decode(resposta.bodyBytes));
  }

  Future<List<Map<String, dynamic>>> listar(String caminho) async {
    final json = await requisitar(caminho);
    return (json['data'] as List)
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<List<Map<String, dynamic>>> dados(String aluno, String tipo) =>
      listar('/personal/alunos/$aluno/dados/$tipo');
  Future<void> salvar(
    String aluno,
    String tipo,
    Map<String, dynamic> dados,
  ) async {
    await requisitar('/personal/alunos/$aluno/dados/$tipo', dados: dados);
  }
}

const areasCompartilhadas = <String, String>{
  'treinos': 'Treinos',
  'dietas': 'Dieta',
  'suplementos': 'Suplementação',
  'medicamentos': 'Medicamentos',
  'avaliacoes': 'Avaliações físicas',
  'atividade': 'Atividade',
  'metas': 'Metas',
  'corpo': 'Corpo',
  'exames': 'Exames',
};
