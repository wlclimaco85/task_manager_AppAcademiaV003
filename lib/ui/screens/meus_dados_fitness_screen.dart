import 'package:flutter/material.dart';
import 'fitness_personal_screens.dart';
import 'fitness/avaliacao_fisica_pro_screen.dart';
import 'fitness/nutricao_protocolos_hub_screen.dart';
import 'fitness/treinos_hub_screen.dart';
import 'fitness/exames_clinicos_hub_screen.dart';

class MeusDadosFitnessScreen extends StatelessWidget {
  const MeusDadosFitnessScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final telas = <String, Widget>{
      'Meus treinos': const TreinosHubScreen(),
      'Minha dieta, suplementação e medicamentos':
          const NutricaoProtocolosHubScreen(),
      'Minha atividade': const AtividadeScreen(),
      'Meu corpo': const CorpoScreen(),
      'Minhas metas': const MetasScreen(),
      'Minha avaliação física': const AvaliacaoFisicaProScreen(),
      'Meus exames': const ExamesClinicosHubScreen(),
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Meus dados pessoais')),
      body: ListView(
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Esta área contém somente os seus registros. Os dados dos alunos ficam na gestão de alunos.',
            ),
          ),
          for (final t in telas.entries)
            ListTile(
              title: Text(t.key),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => t.value),
              ),
            ),
        ],
      ),
    );
  }
}
