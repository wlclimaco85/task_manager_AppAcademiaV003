import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import '../../data/models/auth_utility.dart';
import '../../data/models/fitness/exercicio_model.dart';
import '../../data/models/fitness/plano_treino_model.dart';
import '../../data/services/fitness_offline_repository.dart';
import '../../data/services/importacao_treino_parser.dart';
import '../../data/services/preparacao_ficha_treino.dart';
import 'fechamento_modal_seguro.dart';

Future<List<LinhaImportacaoTreino>> _lerTreino(PlatformFile arquivo) =>
    ImportacaoTreinoParser().parse(arquivo.name, arquivo.bytes!);

/// Retorna apenas um rascunho. O montador revisa e salva/publica depois.
/// As origens devem vir exclusivamente dos alunos autorizados pelo chamador.
class PrepararFichaTreinoDialog extends StatefulWidget {
  final String alunoId, alunoNome, personalId;
  final List<PlanoTreinoModel> origens;
  final bool importar;
  final Future<PlatformFile?> Function()? selecionarArquivo;
  final List<ExercicioModel>? catalogo;
  final Future<List<LinhaImportacaoTreino>> Function(PlatformFile)?
      interpretarArquivo;
  const PrepararFichaTreinoDialog(
      {super.key,
      required this.alunoId,
      required this.alunoNome,
      required this.personalId,
      required this.origens,
      this.importar = false,
      this.selecionarArquivo,
      this.catalogo,
      this.interpretarArquivo});
  @override
  State<PrepararFichaTreinoDialog> createState() =>
      _PrepararFichaTreinoDialogState();
}

class _PrepararFichaTreinoDialogState extends State<PrepararFichaTreinoDialog> {
  final _titulo = TextEditingController();
  late bool _importar;
  late final String? _conta;
  String? _alunoOrigem, _fichaId, _erro;
  bool _ocupado = false;
  List<LinhaImportacaoTreino> _linhas = [];
  List<ExercicioModel> _catalogo = [];
  final _escolhas = <String, ExercicioModel>{};
  final _novos = <String, ExercicioModel>{};
  PlanoTreinoModel? get _origem {
    for (final p in widget.origens) {
      if (p.id == _fichaId && p.alunoId == _alunoOrigem) return p;
    }
    return null;
  }

  String _chave(LinhaImportacaoTreino l) =>
      '${normalizarExercicioImportado(l.exercicio)}|${normalizarExercicioImportado(l.grupo)}';

  @override
  void initState() {
    super.initState();
    _conta = AuthUtility.userInfo.login?.id?.toString();
    _importar = widget.importar;
    _titulo.text = 'Nova ficha';
  }

  @override
  void dispose() {
    _titulo.dispose();
    super.dispose();
  }

  Future<void> _selecionar() async {
    setState(() {
      _ocupado = true;
      _erro = null;
    });
    try {
      final arquivo = await (widget.selecionarArquivo?.call() ?? _arquivo());
      if (arquivo == null) return;
      if (arquivo.bytes == null ||
          arquivo.size > ImportacaoTreinoParser.limiteBytes) {
        throw const FormatException('Escolha um arquivo de até 10 MB.');
      }
      final linhas = await (widget.interpretarArquivo?.call(arquivo) ??
          compute(_lerTreino, arquivo));
      final catalogo =
          widget.catalogo ?? await FitnessOfflineRepository().getExercicios();
      if (!mounted) return;
      if (_conta != AuthUtility.userInfo.login?.id?.toString()) {
        throw StateError(
            'Sua conta mudou. Feche e abra a importação novamente.');
      }
      final escolhas = <String, ExercicioModel>{};
      for (final l in linhas) {
        final candidatos = catalogo
            .where((e) =>
                normalizarExercicioImportado(e.nome) ==
                    normalizarExercicioImportado(l.exercicio) &&
                normalizarExercicioImportado(e.grupoMuscular) ==
                    normalizarExercicioImportado(l.grupo))
            .toList();
        if (candidatos.length == 1) escolhas[_chave(l)] = candidatos.single;
      }
      setState(() {
        _linhas = linhas;
        _catalogo = catalogo;
        _escolhas
          ..clear()
          ..addAll(escolhas);
        _novos.clear();
        _titulo.text = arquivo.name.replaceFirst(RegExp(r'\.[^.]+$'), '');
      });
    } catch (e) {
      if (mounted) {
        setState(() => _erro = e is FormatException
            ? e.message.toString()
            : e is StateError
                ? e.message
                : 'Não foi possível ler o treino. Confira o formato do arquivo.');
      }
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<PlatformFile?> _arquivo() async {
    final resultado = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'xlsx', 'pdf'],
        withData: true);
    return resultado?.files.single;
  }

  void _continuar() {
    if (_conta != AuthUtility.userInfo.login?.id?.toString()) {
      setState(() => _erro = 'Sua conta mudou. Abra a tela novamente.');
      return;
    }
    if (_titulo.text.trim().isEmpty || widget.alunoId.trim().isEmpty) {
      setState(() => _erro = 'Informe o título e um destino válido.');
      return;
    }
    if (!_importar) {
      final origem = _origem;
      if (origem == null ||
          origem.divisoes.isEmpty ||
          origem.divisoes.every((d) => d.exercicios.isEmpty)) {
        setState(() => _erro = 'Escolha uma ficha com exercícios.');
        return;
      }
      final plano = PreparacaoFichaTreino.clonar(origem,
          alunoId: widget.alunoId,
          alunoNome: widget.alunoNome,
          personalId: widget.personalId,
          titulo: _titulo.text);
      Navigator.pop(context, FichaTreinoPreparada(plano));
      return;
    }
    if (_linhas.isEmpty ||
        _linhas.any((l) => !_escolhas.containsKey(_chave(l)))) {
      setState(
          () => _erro = 'Revise os exercícios pendentes antes de continuar.');
      return;
    }
    final plano = PreparacaoFichaTreino.importar(
        _linhas, _linhas.map((l) => _escolhas[_chave(l)]!).toList(),
        alunoId: widget.alunoId,
        alunoNome: widget.alunoNome,
        personalId: widget.personalId,
        titulo: _titulo.text);
    final usados = _escolhas.values.map((e) => e.id).toSet();
    Navigator.pop(
        context,
        FichaTreinoPreparada(
            plano, _novos.values.where((e) => usados.contains(e.id)).toList()));
  }

  Future<void> _escolherCatalogo(String chave) async {
    final escolhido = await showDialog<ExercicioModel>(
        context: context,
        builder: (_) => _EscolherExercicioImportado(catalogo: _catalogo));
    if (escolhido != null && mounted) {
      setState(() => _escolhas[chave] = escolhido);
    }
  }

  Widget _previewImportacao() =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(
              onPressed: _ocupado ? null : _selecionar,
              icon: const Icon(Icons.upload_file),
              label: Text(_ocupado ? 'Lendo arquivo…' : 'Selecionar arquivo')),
          TextButton(
              onPressed: _formato, child: const Text('Formato e modelo CSV')),
        ]),
        const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
                'Aceita exportações do MFIT, MyCoach ou outro app quando estiverem no modelo tabular. '
                'PDF precisa ter texto selecionável; arquivos escaneados e layouts livres precisam ser adaptados.')),
        if (_ocupado) const LinearProgressIndicator(),
        if (_linhas.isEmpty && !_ocupado)
          const Text('Nenhum arquivo importado.'),
        for (final l in _linhas)
          Card(
              child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${l.treino} • ${l.exercicio}',
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        Text(
                            '${l.grupo} • ${l.series} séries • ${l.repeticoes} repetições • ${l.carga} kg • ${l.descanso}s'),
                        if (l.observacoes.isNotEmpty) Text(l.observacoes),
                        if (_escolhas[_chave(l)] case final ExercicioModel e)
                          Text(
                              '${_novos.containsKey(_chave(l)) && _novos[_chave(l)]!.id == e.id ? "Novo exercício" : "Catálogo"}: ${e.nome}',
                              style: TextStyle(
                                  color: Theme.of(context).colorScheme.primary))
                        else
                          const Text(
                              'Pendente: escolha um exercício ou confirme o novo cadastro.'),
                        TextButton.icon(
                            onPressed: () => _escolherCatalogo(_chave(l)),
                            icon: const Icon(Icons.search),
                            label: const Text('Escolher no catálogo')),
                        if (!_escolhas.containsKey(_chave(l)) ||
                            _novos.containsKey(_chave(l)))
                          CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                  'Cadastrar "${l.exercicio}" em ${l.grupo}'),
                              subtitle: const Text(
                                  'Será cadastrado somente ao salvar a ficha. Descrição e vídeo ficam em branco.'),
                              value: _novos[_chave(l)]?.id ==
                                      _escolhas[_chave(l)]?.id &&
                                  _novos.containsKey(_chave(l)),
                              onChanged: (v) => setState(() {
                                    final chave = _chave(l);
                                    if (v == true) {
                                      final e = _novos.putIfAbsent(
                                          chave,
                                          () => ExercicioModel(
                                              id: 'ex_${gerarIdTreinoImportado()}',
                                              nome: l.exercicio,
                                              grupoMuscular: l.grupo,
                                              isCustom: true));
                                      _escolhas[chave] = e;
                                    } else {
                                      _escolhas.remove(chave);
                                    }
                                  })),
                      ]))),
      ]);

  Widget _previewClone() {
    final alunos = <String, String>{
      for (final p in widget.origens) p.alunoId: p.alunoNome
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (alunos.isEmpty)
        const Text('Nenhuma ficha disponível para clonar entre seus alunos.'),
      if (alunos.isNotEmpty) ...[
        DropdownButtonFormField<String>(
            initialValue: _alunoOrigem,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Aluno de origem'),
            items: [
              for (final a in alunos.entries)
                DropdownMenuItem(
                    value: a.key,
                    child: Text(a.value, overflow: TextOverflow.ellipsis))
            ],
            onChanged: (id) => setState(() {
                  _alunoOrigem = id;
                  _fichaId = null;
                })),
        const SizedBox(height: 12),
        if (_alunoOrigem != null)
          DropdownButtonFormField<String>(
              key: ValueKey(_alunoOrigem),
              initialValue: _fichaId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Ficha de origem'),
              items: [
                for (final p
                    in widget.origens.where((p) => p.alunoId == _alunoOrigem))
                  DropdownMenuItem(
                      value: p.id,
                      child: Text(p.titulo, overflow: TextOverflow.ellipsis))
              ],
              onChanged: (id) => setState(() {
                    _fichaId = id;
                    if (_origem != null) {
                      _titulo.text = '${_origem!.titulo} — cópia';
                    }
                  })),
        if (_origem case final PlanoTreinoModel p) ...[
          const SizedBox(height: 12),
          Text('Objetivo: ${p.objetivo}'),
          for (final d in p.divisoes)
            ExpansionTile(
                title: Text('Treino ${d.letra} • ${d.nome}'),
                subtitle: Text('${d.exercicios.length} exercícios'),
                children: [
                  for (final e in d.exercicios)
                    ListTile(
                        title: Text(e.exercicioNome),
                        subtitle: Text(
                            '${e.series} séries • ${e.repeticoes} • ${e.cargaSugeridaKg} kg'
                            '${e.exercicioBiset == null ? "" : " • Biset: ${e.exercicioBiset!.exercicioNome}"}'))
                ]),
        ],
      ],
    ]);
  }

  Future<void> _formato() => showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
              title: const Text('Importar treino'),
              content: const SingleChildScrollView(
                  child: Text(
                      'Excel .xlsx: uma aba preenchida. CSV: cabeçalho e uma linha por exercício. '
                      'PDF: tabela com texto selecionável, colunas separadas por ponto e vírgula, tabulação ou espaços duplos.\n\n'
                      'Colunas obrigatórias: treino;exercicio;grupo;series;repeticoes;carga_kg;descanso_s\n'
                      'Opcional: observacoes. Carga em kg e descanso em segundos; sem valores estimados.\n\n'
                      'Limites: 10 MB, 500 exercícios, 6 divisões e 50 páginas. Técnicas como biset/drop-set '
                      'e alternativas devem ser configuradas no montador. Exportações em outros layouts precisam ser adaptadas.')),
              actions: [
                TextButton(
                    onPressed: () async {
                      await Clipboard.setData(const ClipboardData(
                          text: ImportacaoTreinoParser.colunas));
                      if (context.mounted) Navigator.pop(context);
                    },
                    child: const Text('Copiar cabeçalho CSV')),
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Fechar')),
              ]));

  @override
  Widget build(BuildContext context) => FechamentoModalSeguro(
      child: Dialog(
          child: SizedBox(
              width: 760,
              height: MediaQuery.sizeOf(context).height * .85,
              child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Clonar ou importar treino',
                            style: Theme.of(context).textTheme.titleLarge),
                        Text('Destino: ${widget.alunoNome}'),
                        const SizedBox(height: 8),
                        const Text(
                            'Revise no montador antes de salvar. O histórico da origem permanece separado.'),
                        Wrap(spacing: 8, children: [
                          ChoiceChip(
                              label: const Text('Clonar ficha'),
                              selected: !_importar,
                              onSelected: _ocupado
                                  ? null
                                  : (_) => setState(() => _importar = false)),
                          ChoiceChip(
                              label: const Text('Importar arquivo'),
                              selected: _importar,
                              onSelected: _ocupado
                                  ? null
                                  : (_) => setState(() => _importar = true)),
                        ]),
                        const SizedBox(height: 8),
                        TextField(
                            controller: _titulo,
                            decoration: const InputDecoration(
                                labelText: 'Título da nova ficha')),
                        if (_erro != null)
                          Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(_erro!,
                                  style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .error))),
                        const SizedBox(height: 8),
                        Expanded(
                            child: SingleChildScrollView(
                                child: _importar
                                    ? _previewImportacao()
                                    : _previewClone())),
                        const SizedBox(height: 8),
                        Wrap(alignment: WrapAlignment.end, children: [
                          TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Cancelar')),
                          const SizedBox(width: 8),
                          FilledButton(
                              onPressed: _ocupado ? null : _continuar,
                              child: const Text('Revisar no montador')),
                        ]),
                      ])))));
}

class _EscolherExercicioImportado extends StatefulWidget {
  final List<ExercicioModel> catalogo;
  const _EscolherExercicioImportado({required this.catalogo});
  @override
  State<_EscolherExercicioImportado> createState() =>
      _EscolherExercicioImportadoState();
}

class _EscolherExercicioImportadoState
    extends State<_EscolherExercicioImportado> {
  String _busca = '';
  @override
  Widget build(BuildContext context) => FechamentoModalSeguro(
          child: AlertDialog(
        title: const Text('Escolher exercício existente'),
        content: SizedBox(
            width: 500,
            height: 400,
            child: Column(children: [
              TextField(
                  decoration:
                      const InputDecoration(labelText: 'Buscar nome ou grupo'),
                  onChanged: (v) =>
                      setState(() => _busca = normalizarExercicioImportado(v))),
              Expanded(
                  child: ListView(children: [
                for (final e in widget.catalogo.where((e) =>
                    normalizarExercicioImportado('${e.nome} ${e.grupoMuscular}')
                        .contains(_busca)))
                  ListTile(
                      title: Text(e.nome),
                      subtitle: Text(e.grupoMuscular),
                      onTap: () => Navigator.pop(context, e)),
              ])),
            ])),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'))
        ],
      ));
}
