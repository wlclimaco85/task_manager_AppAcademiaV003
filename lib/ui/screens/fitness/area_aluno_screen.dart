import 'package:flutter/material.dart';
import '../../../data/models/fitness/personal_gestao_model.dart';
import '../../../data/models/fitness/nutricao_farmaco_model.dart';
import '../../../data/models/auth_utility.dart';
import '../../../data/services/compartilhamento_aluno_service.dart';
import '../../../data/services/personal_gestao_offline_repository.dart';
import '../../../data/services/nutricao_farmaco_offline_repository.dart';
import '../../widgets/permissoes_aluno_dialog.dart';
import 'avaliacao_fisica_pro_screen.dart';

class SelecionarAlunoAreaScreen extends StatefulWidget {
  final String tipo;
  const SelecionarAlunoAreaScreen({super.key, required this.tipo});
  @override
  State<SelecionarAlunoAreaScreen> createState() =>
      _SelecionarAlunoAreaScreenState();
}

class _SelecionarAlunoAreaScreenState extends State<SelecionarAlunoAreaScreen> {
  late final _alunos = PersonalGestaoOfflineRepository().getAlunos();
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text('${areasCompartilhadas[widget.tipo]} dos alunos'),
        ),
        body: FutureBuilder<List<PersonalAlunoGestaoModel>>(
          future: _alunos,
          builder: (c, s) {
            if (s.hasError)
              return const Center(
                child: Text('Não foi possível carregar os alunos.'),
              );
            if (!s.hasData)
              return const Center(child: CircularProgressIndicator());
            if (s.data!.isEmpty)
              return const Center(child: Text('Nenhum aluno vinculado.'));
            return ListView(
              children: [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Selecione o aluno. Seus dados pessoais ficam em Conta → Meus dados.',
                  ),
                ),
                for (final a in s.data!)
                  ListTile(
                    title: Text(a.nome),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            AreaAlunoScreen(aluno: a, tipo: widget.tipo),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      );
}

class AreaAlunoScreen extends StatefulWidget {
  final PersonalAlunoGestaoModel aluno;
  final String tipo;
  const AreaAlunoScreen({super.key, required this.aluno, required this.tipo});
  @override
  State<AreaAlunoScreen> createState() => _AreaAlunoScreenState();
}

class _AreaAlunoScreenState extends State<AreaAlunoScreen> {
  final _service = CompartilhamentoAlunoService();
  late Future<List<Map<String, dynamic>>> _dados;
  @override
  void initState() {
    super.initState();
    _carregar();
  }

  void _carregar() {
    _dados = _service.dados(widget.aluno.id, widget.tipo);
  }

  Future<void> _clonar(Map<String, dynamic> origem) async {
    try {
      final conta = AuthUtility.userInfo.login?.id?.toString();
      if (conta == null) throw StateError('Entre novamente.');
      final copia = Map<String, dynamic>.from(origem)
        ..['id'] = 'copia_${DateTime.now().microsecondsSinceEpoch}'
        ..['alunoId'] = conta;
      final repo = NutricaoFarmacoOfflineRepository();
      switch (widget.tipo) {
        case 'dietas':
          await repo.salvarDieta(DietaProtocoloModel.fromMap(copia));
          break;
        case 'suplementos':
          await repo.salvarSuplemento(SuplementoProtocoloModel.fromMap(copia));
          break;
        case 'medicamentos':
          await repo.salvarMedicamento(
            MedicamentoProtocoloModel.fromMap(copia),
          );
          break;
        default:
          throw StateError('Tipo não disponível para clonagem.');
      }
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cópia salva nos seus dados pessoais.')),
        );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is StateError
                  ? e.message.toString()
                  : 'Não foi possível clonar.',
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(
            '${areasCompartilhadas[widget.tipo] ?? widget.tipo} • ${widget.aluno.nome}',
          ),
          actions: [
            IconButton(
              tooltip: 'Atualizar',
              onPressed: () => setState(_carregar),
              icon: const Icon(Icons.refresh),
            ),
            IconButton(
              tooltip: 'Permissões do aluno',
              onPressed: () async {
                try {
                  final p = await _service.requisitar(
                    '/personal/alunos/${widget.aluno.id}/compartilhamento',
                  );
                  if (context.mounted)
                    await mostrarPermissoesAluno(
                      context,
                      Map<String, dynamic>.from(p),
                      somenteLeitura: true,
                    );
                } catch (e) {
                  if (context.mounted)
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content:
                            Text('Não foi possível carregar as permissões.'),
                      ),
                    );
                }
              },
              icon: const Icon(Icons.shield_outlined),
            ),
          ],
        ),
        floatingActionButton: widget.tipo == 'avaliacoes'
            ? FutureBuilder<List<Map<String, dynamic>>>(
                future: _dados,
                builder: (context, snapshot) => !snapshot.hasData
                    ? const SizedBox.shrink()
                    : FloatingActionButton.extended(
                        onPressed: () async {
                          final ok = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AvaliacaoFisicaProScreen(
                                alunoNome: widget.aluno.nome,
                                alunoId: widget.aluno.id,
                                onSalvar: (d) => _service.salvar(
                                    widget.aluno.id, 'avaliacoes', d),
                              ),
                            ),
                          );
                          if (ok == true && mounted) setState(_carregar);
                        },
                        icon: const Icon(Icons.add),
                        label: const Text('Nova avaliação'),
                      ))
            : null,
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _dados,
          builder: (c, s) {
            if (s.hasError)
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        s.error is StateError
                            ? (s.error as StateError).message.toString()
                            : 'Não foi possível carregar.',
                      ),
                      TextButton(
                        onPressed: () => setState(_carregar),
                        child: const Text('Tentar novamente'),
                      ),
                    ],
                  ),
                ),
              );
            if (!s.hasData)
              return const Center(child: CircularProgressIndicator());
            if (s.data!.isEmpty)
              return const Center(
                child: Text('Nenhum registro cadastrado para este aluno.'),
              );
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final d in s.data!)
                  Card(
                    child: ExpansionTile(
                      title: Text(
                        (d['titulo'] ?? d['nome'] ?? d['title'] ?? 'Registro')
                            .toString(),
                      ),
                      subtitle: Text(
                        (d['dataInicio'] ?? d['createdAt'] ?? d['data'] ?? '')
                            .toString(),
                      ),
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ..._campos(d),
                              if ([
                                'dietas',
                                'suplementos',
                                'medicamentos',
                              ].contains(widget.tipo))
                                TextButton.icon(
                                  onPressed: () => _clonar(d),
                                  icon: const Icon(Icons.copy),
                                  label: const Text('Clonar para mim'),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      );
  String _rotulo(String campo) =>
      const {
        'titulo': 'Título',
        'nome': 'Nome',
        'title': 'Registro',
        'value': 'Valor',
        'createdAt': 'Data',
        'refeicoes': 'Refeições',
        'itens': 'Alimentos',
        'alimentoNome': 'Alimento',
        'quantidadeGramas': 'Quantidade (g)',
        'calorias': 'Calorias (kcal)',
        'proteinas': 'Proteínas (g)',
        'carboidratos': 'Carboidratos (g)',
        'gorduras': 'Gorduras (g)',
        'dosagem': 'Dosagem',
        'horario': 'Horário',
        'marca': 'Marca',
        'quantidadePote': 'Quantidade do pote',
        'unidadePote': 'Unidade',
        'observacoes': 'Observações',
        'dataInicio': 'Início',
        'dataFim': 'Fim',
        'protocolo': 'Protocolo',
        'gorduraPercentual': 'Gordura (%)',
        'pesoKg': 'Peso (kg)',
        'alturaCm': 'Altura (cm)',
        'perimetriaCm': 'Medidas (cm)',
        'type': 'Tipo',
        'note': 'Observação',
        'ativo': 'Ativo',
        'ativa': 'Ativa',
        'dobrasMm': 'Dobras (mm)',
        'massaMagraKg': 'Massa magra (kg)',
        'imc': 'IMC'
      }[campo] ??
      campo.replaceAllMapped(
          RegExp(r'[A-Z]'), (m) => ' ${m[0]!.toLowerCase()}');
  List<Widget> _campos(Map dados) => [
        for (final e in dados.entries.where(
          (e) =>
              !['id', 'alunoId', 'personalId', 'alunoCadastroId']
                  .contains(e.key) &&
              e.value != null,
        ))
          if (e.value is List) ...[
            Text(_rotulo(e.key.toString()),
                style: const TextStyle(fontWeight: FontWeight.bold)),
            for (final item in e.value as List)
              if (item is Map)
                Padding(
                  padding: const EdgeInsets.only(left: 12, bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: _campos(item),
                  ),
                )
              else
                Text(item.toString()),
          ] else if (e.value is Map)
            ..._campos(e.value as Map)
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text('${_rotulo(e.key.toString())}: ${e.value}'),
            ),
      ];
}

Future<void> agendarAvaliacaoAluno(
  BuildContext context,
  PersonalAlunoGestaoModel aluno,
) async {
  final hoje = DateTime.now();
  final dia = await showDatePicker(
    context: context,
    initialDate: hoje,
    firstDate: DateTime(hoje.year, hoje.month, hoje.day),
    lastDate: hoje.add(const Duration(days: 730)),
  );
  if (dia == null || !context.mounted) return;
  final hora = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.now(),
  );
  if (hora == null || !context.mounted) return;
  final data = DateTime(dia.year, dia.month, dia.day, hora.hour, hora.minute);
  try {
    await CompartilhamentoAlunoService().requisitar(
      '/personal/alunos/${aluno.id}/avaliacoes/agendamentos',
      metodo: 'POST',
      dados: {
        'dataHora': data.toIso8601String(),
        'observacao': 'Avaliação física',
      },
    );
    if (context.mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Avaliação agendada. O lembrete aparecerá na agenda e nos alertas.',
          ),
        ),
      );
  } catch (e) {
    if (context.mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is StateError
                ? e.message.toString()
                : 'Não foi possível agendar.',
          ),
        ),
      );
  }
}
