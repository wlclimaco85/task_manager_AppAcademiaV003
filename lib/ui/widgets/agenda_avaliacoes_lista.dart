import 'package:flutter/material.dart';
import '../../data/services/compartilhamento_aluno_service.dart';
import '../../data/utils/fitness_access.dart';

class AgendaAvaliacoesLista extends StatefulWidget {
  const AgendaAvaliacoesLista({super.key});
  @override
  State<AgendaAvaliacoesLista> createState() => _AgendaAvaliacoesListaState();
}

class _AgendaAvaliacoesListaState extends State<AgendaAvaliacoesLista> {
  late final _dados = CompartilhamentoAlunoService().listar(
      podeGerenciarAlunos()
          ? '/personal/avaliacoes/agendamentos'
          : '/compartilhamento/agenda');
  @override
  Widget build(BuildContext context) =>
      FutureBuilder<List<Map<String, dynamic>>>(
          future: _dados,
          builder: (context, s) {
            if (s.hasError)
              return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                      'Agenda de avaliações indisponível. Atualize para tentar novamente.'));
            if (!s.hasData) return const LinearProgressIndicator();
            return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Avaliações físicas agendadas',
                          style: TextStyle(fontWeight: FontWeight.bold))),
                  if (s.data!.isEmpty)
                    const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('Nenhuma avaliação agendada.')),
                  for (final a in s.data!)
                    ListTile(
                        leading: const Icon(Icons.event_available),
                        title: Text(a['nomeAluno'] ??
                            a['personalNome'] ??
                            'Avaliação física'),
                        subtitle:
                            Text(_quando(a['dataHora']?.toString() ?? '')))
                ]);
          });
  String _quando(String valor) {
    final d = DateTime.tryParse(valor);
    return d == null
        ? valor
        : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} às ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }
}

class AgendaAvaliacoesScreen extends StatelessWidget {
  const AgendaAvaliacoesScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Agenda de avaliações')),
      body: ListView(children: const [AgendaAvaliacoesLista()]));
}
