import 'package:flutter/material.dart';
import '../../data/services/compartilhamento_aluno_service.dart';

Future<void> mostrarPermissoesAluno(
  BuildContext context,
  Map<String, dynamic> pedido, {
  bool somenteLeitura = false,
}) async {
  final permissoes = {
    for (final k in areasCompartilhadas.keys)
      k: k == 'treinos' || pedido['permissoes']?[k] == true,
  };
  bool salvando = false;
  String? erro;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, atualizar) => AlertDialog(
        title: Text('Acesso de ${pedido['personalNome'] ?? "seu personal"}'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Escolha quais dados seu personal pode consultar e acompanhar. Seus dados continuam separados dos dados dele. Você pode mudar esta autorização depois.',
                ),
                for (final area in areasCompartilhadas.entries)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(area.value),
                    subtitle: area.key == 'treinos'
                        ? const Text(
                            'Necessário para o acompanhamento do treino',
                          )
                        : null,
                    value: permissoes[area.key]!,
                    onChanged:
                        somenteLeitura || salvando || area.key == 'treinos'
                            ? null
                            : (v) => atualizar(() => permissoes[area.key] = v),
                  ),
                if (erro != null)
                  Text(
                    erro!,
                    style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          if (somenteLeitura)
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Fechar'),
            )
          else ...[
            TextButton(
              onPressed: salvando
                  ? null
                  : () async {
                      atualizar(() => salvando = true);
                      try {
                        await CompartilhamentoAlunoService().requisitar(
                          '/compartilhamento/pedidos/${pedido['alunoCadastroId']}',
                          dados: {
                            'permissoes': {
                              for (final k in areasCompartilhadas.keys)
                                k: k == 'treinos',
                            },
                          },
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                      } catch (e) {
                        if (!ctx.mounted) return;
                        atualizar(() {
                          erro = e is StateError
                              ? e.message.toString()
                              : 'Não foi possível salvar.';
                          salvando = false;
                        });
                      }
                    },
              child: const Text('Não, apenas treino'),
            ),
            FilledButton(
              onPressed: salvando
                  ? null
                  : () async {
                      atualizar(() => salvando = true);
                      try {
                        await CompartilhamentoAlunoService().requisitar(
                          '/compartilhamento/pedidos/${pedido['alunoCadastroId']}',
                          dados: {'permissoes': permissoes},
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                      } catch (e) {
                        if (!ctx.mounted) return;
                        atualizar(() {
                          erro = e is StateError
                              ? e.message.toString()
                              : 'Não foi possível salvar.';
                          salvando = false;
                        });
                      }
                    },
              child: Text(
                salvando ? 'Salvando...' : 'Sim, permitir selecionados',
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class PermissoesPersonalScreen extends StatefulWidget {
  const PermissoesPersonalScreen({super.key});
  @override
  State<PermissoesPersonalScreen> createState() =>
      _PermissoesPersonalScreenState();
}

class _PermissoesPersonalScreenState extends State<PermissoesPersonalScreen> {
  late Future<List<Map<String, dynamic>>> _dados;
  @override
  void initState() {
    super.initState();
    _carregar();
  }

  void _carregar() {
    _dados = CompartilhamentoAlunoService().listar('/compartilhamento/pedidos');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Acesso do meu personal')),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _dados,
          builder: (c, s) {
            if (s.hasError)
              return Center(
                child: TextButton(
                  onPressed: () => setState(_carregar),
                  child:
                      const Text('Não foi possível carregar. Tentar novamente'),
                ),
              );
            if (!s.hasData)
              return const Center(child: CircularProgressIndicator());
            if (s.data!.isEmpty)
              return const Center(
                child: Text('Nenhum personal vinculado à sua conta.'),
              );
            return ListView(
              children: [
                for (final p in s.data!)
                  ListTile(
                    title: Text(p['personalNome'] ?? 'Personal'),
                    subtitle: const Text('Revisar autorizações'),
                    trailing: const Icon(Icons.shield_outlined),
                    onTap: () async {
                      await mostrarPermissoesAluno(context, p);
                      if (mounted) setState(_carregar);
                    },
                  ),
              ],
            );
          },
        ),
      );
}
