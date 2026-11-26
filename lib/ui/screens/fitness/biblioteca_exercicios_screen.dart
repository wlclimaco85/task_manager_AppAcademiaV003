import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:task_manager_flutter/data/services/tela_ativa_service.dart';
import 'package:task_manager_flutter/ui/screens/fitness/meu_perfil_screen.dart';
import 'package:task_manager_flutter/data/services/exercicio_conta_sync.dart';
import 'package:task_manager_flutter/data/models/fitness/plano_treino_model.dart';
import 'package:task_manager_flutter/ui/widgets/prescricao_exercicio_inline.dart';
import 'package:task_manager_flutter/data/constants/custom_colors.dart';
import 'package:task_manager_flutter/data/models/fitness/exercicio_model.dart';
import 'package:task_manager_flutter/data/services/fitness_offline_repository.dart';
import 'package:task_manager_flutter/data/utils/exercicio_video_link.dart';
import 'package:task_manager_flutter/data/utils/app_logger.dart';
import 'package:task_manager_flutter/ui/widgets/exercicio_midia.dart';

/// Tela da Biblioteca de Exercícios (Padrão MFIT Personal)
/// Suporta visualização, filtros musculares, detalhes biomecânicos e modo seleção.
class BibliotecaExerciciosScreen extends StatefulWidget {
  final bool modoSelecao; // Quando aberta pelo montador de treinos
  final ValueChanged<ItemTreinoModel>? onPrescrever;
  final ValueChanged<String>? onRemover;
  final String? tituloFicha;
  final String? divisaoDestino;
  final Map<String, List<String>> exerciciosNaFicha;
  final Set<String> exerciciosNaDivisao;

  const BibliotecaExerciciosScreen({
    super.key,
    this.modoSelecao = false,
    this.onPrescrever,
    this.onRemover,
    this.tituloFicha,
    this.divisaoDestino,
    this.exerciciosNaFicha = const {},
    this.exerciciosNaDivisao = const {},
  });

  @override
  State<BibliotecaExerciciosScreen> createState() =>
      _BibliotecaExerciciosScreenState();
}

class _BibliotecaExerciciosScreenState
    extends State<BibliotecaExerciciosScreen> {
  final _repository = FitnessOfflineRepository();
  final _searchController = TextEditingController();

  String _grupoSelecionado = 'Todos';
  String _filtroTexto = '';
  List<ExercicioModel> _exercicios = [];
  List<ExercicioModel> _catalogo = [];
  bool _loading = true;
  String? _expandidoId;
  late final Map<String, List<String>> _naFicha;
  late final Set<String> _naDivisao;

  final List<String> _gruposMusculares = [
    'Todos',
    'Peitoral',
    'Costas',
    'Quadríceps',
    'Posterior',
    'Glúteo',
    'Ombros',
    'Bíceps',
    'Tríceps',
    'Antebraço',
    'Lombar',
    'Adutores e Abdutores',
    'Panturrilha',
    'Abdômen',
    'Cárdio',
    'Funcional',
    'Mobilidade',
  ];

  @override
  void initState() {
    super.initState();
    TelaAtivaService.manterLigada();
    _naFicha = {for (final e in widget.exerciciosNaFicha.entries) e.key: List.of(e.value)};
    _naDivisao = Set.of(widget.exerciciosNaDivisao);
    _carregarExercicios();
  }

  Future<void> _carregarExercicios() async {
    setState(() => _loading = true);
    try {
      final catalogo = await _repository.getExercicios();
      final lista = _grupoSelecionado == 'Todos' ? catalogo : catalogo
          .where((e) => e.grupoMuscular == _grupoSelecionado).toList();
      if (mounted) {
        setState(() {
          _exercicios = lista;
          _catalogo = catalogo;
          _loading = false;
        });
        if (ExercicioContaSync.ultimaLeituraFalhou) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sem conexão com o servidor. Mostrando os últimos dados salvos.')));
        }
      }
    } catch (error, stack) {
      AppLogger.i.error('Falha ao carregar exercícios da biblioteca.', stack);
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não foi possível carregar os exercícios.')));
      }
    }
  }

  List<ExercicioModel> get _exerciciosFiltrados {
    if (_filtroTexto.trim().isEmpty) return _exercicios;
    final query = _filtroTexto.toLowerCase().trim();
    return _exercicios.where((e) {
      return e.nome.toLowerCase().contains(query) ||
          e.grupoMuscular.toLowerCase().contains(query) ||
          (e.equipamento != null &&
              e.equipamento!.toLowerCase().contains(query));
    }).toList();
  }

  @override
  void dispose() {
    _searchController.dispose();
    TelaAtivaService.liberar();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isDesktopOrWeb = width >= 800;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: GridColors.background,
      appBar: AppBar(
        title: Text(
          widget.modoSelecao ? 'Selecionar Exercício' : 'Biblioteca de Exercícios',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        actions: [
          IconButton(
            tooltip: 'Novo Exercício',
            icon: Icon(Icons.add, color: GridColors.primary),
            onPressed: _abrirModalNovoExercicio,
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: isDesktopOrWeb ? 1100 : double.infinity),
          child: Column(
            children: [
              if (widget.onPrescrever != null && widget.tituloFicha != null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: GridColors.primarySubtle,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text('Ficha: ${widget.tituloFicha}\nDestino: ${widget.divisaoDestino ?? ""}',
                    style: TextStyle(
                      color: isDark
                          ? GridColors.textOnPrimary
                          : GridColors.primaryDark,
                      fontWeight: FontWeight.w700,
                    )),
                ),
              // 1. Barra de Pesquisa
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: TextField(
                  controller: _searchController,
                  onChanged: (val) => setState(() => _filtroTexto = val),
                  decoration: InputDecoration(
                    hintText: 'Buscar exercício por nome ou músculo...',
                    prefixIcon: Icon(Icons.search, color: GridColors.textSecondary),
                    suffixIcon: _filtroTexto.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 20),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _filtroTexto = '');
                            },
                          )
                        : null,
                  ),
                ),
              ),

              // 2. Chips de Grupos Musculares com quebra de linha
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * .22),
                  child: SingleChildScrollView(child: SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: _gruposMusculares.map((grupo) {
                      final isSelected = grupo == _grupoSelecionado;

                      return FilterChip(
                        selected: isSelected,
                        showCheckmark: false,
                        label: Text(
                          grupo,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected
                                ? GridColors.textOnPrimary
                                : GridColors.textPrimary,
                          ),
                        ),
                        backgroundColor: GridColors.card,
                        selectedColor: GridColors.primary,
                        side: BorderSide(
                          color: isSelected
                              ? GridColors.primary
                              : GridColors.divider,
                        ),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20)),
                        onSelected: (val) {
                          setState(() => _grupoSelecionado = grupo);
                          _carregarExercicios();
                        },
                      );
                    }).toList(),
                  ),
                ))),
              ),

              const SizedBox(height: 6),

              // 3. Lista de Exercícios Filtrada
              Expanded(
                child: _loading
                    ? Center(child: CircularProgressIndicator(color: GridColors.primary))
                    : _exerciciosFiltrados.isEmpty
                        ? _buildEstadoVazio()
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                            itemCount: _exerciciosFiltrados.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final ex = _exerciciosFiltrados[index];
                              return _buildCardExercicio(ex);
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: widget.onPrescrever == null ? null : SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Revise e salve a ficha na próxima tela.',
              style: TextStyle(color: GridColors.textSecondary, fontSize: 12)),
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, height: 52,
              child: FilledButton.icon(
                icon: const Icon(Icons.check_circle_outline),
                label: Text('Concluir seleção (${_naDivisao.length})',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                onPressed: () => Navigator.pop(context),
              )),
          ]),
        ),
      ),
      floatingActionButton: widget.onPrescrever != null ? null : FloatingActionButton.extended(
        backgroundColor: GridColors.buttonBackground,
        foregroundColor: GridColors.buttonText,
        icon: const Icon(Icons.add),
        label: const Text('Novo Exercício', style: TextStyle(fontWeight: FontWeight.w600)),
        onPressed: _abrirModalNovoExercicio,
      ),
    );
  }

  Widget _buildCardExercicio(ExercicioModel ex) {
    if (widget.onPrescrever != null) {
      final incluido = _naDivisao.contains(ex.id);
      final divisoes = _naFicha[ex.id] ?? const <String>[];
      return Card(key: ValueKey(ex.id),
        color: incluido ? GridColors.primarySubtle : GridColors.card,
        child: Column(children: [
        ListTile(title: Text(ex.nome),
          subtitle: Text([
            ex.grupoMuscular,
            if (divisoes.isNotEmpty) 'Na ficha • ${divisoes.join(", ")}',
          ].join('\n')),
          leading: incluido ? Icon(Icons.check_circle, color: GridColors.primary) : null,
          trailing: incluido ? Text('Incluído', style: TextStyle(color: GridColors.primaryDark)) : Icon(_expandidoId == ex.id ? Icons.expand_less : Icons.add_circle_outline),
          onTap: incluido ? null : () => setState(() => _expandidoId = _expandidoId == ex.id ? null : ex.id)),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Wrap(spacing: 8, children: [
            TextButton.icon(
              icon: const Icon(Icons.info_outline, size: 20),
              label: const Text('Descrição e vídeo'),
              onPressed: () => _mostrarDetalhesExercicio(ex),
            ),
            if (incluido && widget.onRemover != null)
              TextButton.icon(
                icon: const Icon(Icons.remove_circle_outline, size: 20),
                label: const Text('Remover'),
                onPressed: () {
                  widget.onRemover!(ex.id);
                  setState(() {
                    _naDivisao.remove(ex.id);
                    _naFicha[ex.id]?.removeWhere((d) =>
                        d == (widget.divisaoDestino ?? 'Treino atual'));
                    _expandidoId = null;
                  });
                },
              ),
          ]),
        ),
        if (_expandidoId == ex.id)
          PrescricaoExercicioInline(exercicio: ex, catalogo: _catalogo,
            grupoAlternativas: _grupoSelecionado == 'Todos' ? ex.grupoMuscular : _grupoSelecionado,
            onAdicionar: (item) {
              widget.onPrescrever!(item);
              setState(() {
                _naDivisao.add(ex.id);
                (_naFicha[ex.id] ??= []).add(widget.divisaoDestino ?? 'Treino atual');
                _expandidoId = null;
              });
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(
                  backgroundColor: GridColors.primary,
                  content: Text('${item.exercicioNome} adicionado ao treino.',
                    style: const TextStyle(color: Colors.white)),
                ));
            }),
      ]));
    }
    return Card(
      elevation: 0,
      color: GridColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: GridColors.divider, width: 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          if (widget.modoSelecao) {
            Navigator.pop(context, ex);
          } else {
            _mostrarDetalhesExercicio(ex);
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              // Avatar / Ícone de Equipamento
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: GridColors.primarySubtle,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _iconePorGrupo(ex.grupoMuscular),
                  color: GridColors.primary,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),

              // Título e Detalhes
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ex.nome,
                      style: TextStyle(
                        color: GridColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: GridColors.primarySubtle,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            ex.grupoMuscular,
                            style: TextStyle(
                              color: GridColors.primaryDark,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (ex.equipamento != null) ...[
                          const SizedBox(width: 8),
                          Text(
                            '• ${ex.equipamento}',
                            style: TextStyle(
                              color: GridColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),

              // Ação de Seleção ou Seta
              Icon(
                widget.modoSelecao ? Icons.add_circle_outline : Icons.chevron_right,
                color: GridColors.primary,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEstadoVazio() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.fitness_center_outlined, size: 54, color: GridColors.textMuted),
            const SizedBox(height: 14),
            Text(
              'Nenhum exercício encontrado',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: GridColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Tente buscar outro termo ou cadastre um novo exercício personalizado.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: GridColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  void _mostrarDetalhesExercicio(ExercicioModel ex) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return SafeArea(child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .85),
          child: SingleChildScrollView(child: Container(
          decoration: BoxDecoration(
            color: GridColors.card,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: GridColors.divider,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      ex.nome,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: GridColors.textPrimary,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: GridColors.primarySubtle,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      ex.grupoMuscular,
                      style: TextStyle(
                        color: GridColors.primaryDark,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              if (ex.equipamento != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Equipamento: ${ex.equipamento}',
                  style: TextStyle(color: GridColors.textSecondary, fontSize: 13),
                ),
              ],
              if (ex.nivelTexto != null)
                Text(
                  'Nível: ${ex.nivelTexto}',
                  style: TextStyle(color: GridColors.textSecondary, fontSize: 13),
                ),
              Divider(height: 28, color: GridColors.divider),
              Wrap(spacing: 8, children: [
                if (ex.midiaUrl != null)
                  TextButton.icon(
                    icon: const Icon(Icons.play_circle_outline),
                    label: const Text('Assistir demonstração'),
                    onPressed: () => showDialog(
                      context: context,
                      builder: (videoContext) => AlertDialog(
                        title: Text(ex.nome),
                        content: SizedBox(width: 600,
                          child: ExercicioMidia(url: ex.midiaUrl!)),
                        actions: [TextButton(onPressed: () => Navigator.pop(videoContext),
                          child: const Text('Fechar'))],
                      ),
                    ),
                  ),
                TextButton.icon(
                  icon: const Icon(Icons.video_library_outlined),
                  label: Text(ex.videoUrl == null ? 'Adicionar vídeo' : 'Alterar vídeo'),
                  onPressed: () { Navigator.pop(context); _editarVideoExercicio(ex); },
                ),
                TextButton.icon(
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text('Fotos (${ex.fotos.length}/3)'),
                  onPressed: () { Navigator.pop(context); _editarFotosExercicio(ex); },
                ),
              ]),
              if (ex.midiaUrl == null)
                Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text('Vídeo ainda não cadastrado.',
                    style: TextStyle(color: GridColors.textSecondary)),
                ),
              Text(
                'Execução Biomecânica:',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: GridColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                ex.instrucoes.isNotEmpty
                    ? ex.instrucoes
                    : 'Execute o movimento com controle e amplitude completa.',
                style: TextStyle(fontSize: 13, height: 1.4, color: GridColors.textSecondary),
              ),
              if (ex.descricao.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  'Passo a Passo:',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: GridColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  ex.descricao,
                  style: TextStyle(fontSize: 13, height: 1.5, color: GridColors.textSecondary),
                ),
              ],
              if (ex.errosComuns != null && ex.errosComuns!.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text(
                  'Erros Comuns a Evitar:',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: GridColors.error,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  ex.errosComuns!,
                  style: TextStyle(fontSize: 13, height: 1.35, color: GridColors.textSecondary),
                ),
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Fechar Detalhes'),
                ),
              ),
            ],
          ),
        ))));
      },
    );
  }

  void _abrirModalNovoExercicio() {
    final nomeCtrl = TextEditingController();
    final equipCtrl = TextEditingController();
    final instrucaoCtrl = TextEditingController();
    final descricaoCtrl = TextEditingController();
    final videoCtrl = TextEditingController();
    String? erroVideo;
    String grupo = _grupoSelecionado == 'Todos' ? 'Peitoral' : _grupoSelecionado;

    final route = DialogRoute<void>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Text('Cadastrar Novo Exercício', style: TextStyle(fontWeight: FontWeight.w700)),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nomeCtrl,
                      decoration: const InputDecoration(labelText: 'Nome do Exercício *'),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: grupo,
                      decoration: const InputDecoration(labelText: 'Grupo Muscular'),
                      items: _gruposMusculares
                          .where((g) => g != 'Todos')
                          .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setModalState(() => grupo = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: equipCtrl,
                      decoration: const InputDecoration(labelText: 'Equipamento (Ex: Halteres, Barra)'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: instrucaoCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: 'Instruções de Execução'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: descricaoCtrl,
                      maxLines: 6,
                      decoration: const InputDecoration(
                        labelText: 'Descrição - passo a passo',
                        hintText: '1. Posicione a barra na altura do ombro...\n2. Feche as escápulas...',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: videoCtrl,
                      keyboardType: TextInputType.url,
                      decoration: InputDecoration(
                        labelText: 'Vídeo do YouTube ou Google Drive',
                        helperText: 'Opcional. No Drive, permita acesso pelo link.',
                        errorText: erroVideo,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (nomeCtrl.text.trim().isEmpty) return;
                    final erro = validarLinkVideoExercicio(videoCtrl.text);
                    if (erro != null) { setModalState(() => erroVideo = erro); return; }
                    final novo = ExercicioModel(
                      id: 'ex_custom_${DateTime.now().millisecondsSinceEpoch}',
                      nome: nomeCtrl.text.trim(),
                      grupoMuscular: grupo,
                      equipamento: equipCtrl.text.trim().isNotEmpty ? equipCtrl.text.trim() : null,
                      instrucoes: instrucaoCtrl.text.trim(),
                      descricao: descricaoCtrl.text.trim(),
                      videoUrl: videoCtrl.text.trim().isEmpty ? null : videoCtrl.text.trim(),
                      isCustom: true,
                    );
                    try {
                      await _repository.addExercicio(novo);
                      if (!context.mounted) return;
                      Navigator.pop(context);
                      _carregarExercicios();
                    } catch (error, stack) {
                      AppLogger.i.error('Falha ao salvar exercicio.', stack);
                      if (context.mounted) setModalState(() => erroVideo = 'Não foi possível salvar. Tente novamente.');
                    }
                  },
                  child: const Text('Salvar'),
                ),
              ],
            );
          },
        );
      },
    );
    Navigator.of(context).push(route);
    route.completed.then((_) {
      nomeCtrl.dispose(); equipCtrl.dispose(); instrucaoCtrl.dispose(); videoCtrl.dispose();
    });
  }

  /// Miniatura de uma foto salva. Foto corrompida vira placeholder em vez de derrubar o dialogo.
  Widget _miniaturaFoto(String foto) {
    try {
      return Image.memory(base64Decode(foto.split(',').last),
          width: 96, height: 96, fit: BoxFit.cover);
    } on FormatException {
      return const SizedBox(
          width: 96, height: 96, child: Icon(Icons.broken_image_outlined));
    }
  }

  /// Ate 3 fotos do exercicio. Salva so para esta conta; o catalogo geral nao muda.
  Future<void> _editarFotosExercicio(ExercicioModel ex) async {
    final fotos = List<String>.from(ex.fotos);
    bool salvando = false;
    final route = DialogRoute<void>(context: context, builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setModalState) => AlertDialog(
        title: Text('Fotos: ${ex.nome}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (fotos.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text('Nenhuma foto cadastrada.'),
                ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < fotos.length; i++)
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: _miniaturaFoto(fotos[i]),
                        ),
                        Positioned(
                          top: 0,
                          right: 0,
                          child: InkWell(
                            onTap: salvando ? null : () => setModalState(() => fotos.removeAt(i)),
                            child: const CircleAvatar(
                              radius: 13,
                              child: Icon(Icons.close, size: 16),
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              if (fotos.length < 3) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: Text('Adicionar foto (${fotos.length}/3)'),
                  onPressed: salvando ? null : () async {
                    final arquivo = await ImagePicker().pickImage(
                      source: ImageSource.gallery, maxWidth: 1200, maxHeight: 1200);
                    if (arquivo == null) return;
                    try {
                      final foto = prepararFotoPerfil(await arquivo.readAsBytes());
                      setModalState(() => fotos.add(foto));
                    } on FormatException catch (erro) {
                      if (dialogContext.mounted) {
                        ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(content: Text(erro.message)));
                      }
                    }
                  },
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: salvando ? null : () => Navigator.pop(dialogContext), child: const Text('Cancelar')),
          FilledButton(onPressed: salvando ? null : () async {
            setModalState(() => salvando = true);
            try {
              await _repository.atualizarFotosExercicio(ex.id, fotos);
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              if (mounted) await _carregarExercicios();
            } catch (error, stack) {
              AppLogger.i.error('Falha ao atualizar fotos do exercicio.', stack);
              if (dialogContext.mounted) {
                setModalState(() => salvando = false);
                ScaffoldMessenger.of(dialogContext).showSnackBar(const SnackBar(content: Text('Não foi possível salvar as fotos. Tente novamente.')));
              }
            }
          }, child: Text(salvando ? 'Salvando...' : 'Salvar')),
        ],
      ),
    ));
    await Navigator.of(context).push(route);
    await route.completed;
  }

  Future<void> _editarVideoExercicio(ExercicioModel ex) async {
    final controller = TextEditingController(text: ex.videoUrl ?? '');
    final formKey = GlobalKey<FormState>();
    bool salvando = false;
    final route = DialogRoute<void>(context: context, builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setModalState) => AlertDialog(
        title: Text('Vídeo: ${ex.nome}'),
        content: Form(key: formKey, child: TextFormField(
          controller: controller, keyboardType: TextInputType.url,
          validator: validarLinkVideoExercicio,
          decoration: const InputDecoration(labelText: 'Link do YouTube ou Google Drive',
            helperText: 'No Drive, permita acesso pelo link. Apague para remover.',
            helperMaxLines: 3),
        )),
        actions: [
          if (!ex.isCustom)
            TextButton(
              onPressed: salvando ? null : () async {
                if (!ExercicioContaSync.autenticado) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(const SnackBar(content: Text('Entre na conta para restaurar o padrão.')));
                  return;
                }
                setModalState(() => salvando = true);
                try {
                  final confirmado = await _repository.restaurarExercicio(ex.id);
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                  if (mounted) await _carregarExercicios();
                  if (!confirmado && mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Padrão restaurado aqui. A alteração no servidor será concluída quando houver conexão.')));
                  }
                } catch (error, stack) {
                  AppLogger.i.error('Falha ao restaurar o padrao do exercicio.', stack);
                  if (dialogContext.mounted) {
                    setModalState(() => salvando = false);
                    ScaffoldMessenger.of(dialogContext).showSnackBar(const SnackBar(content: Text('Não foi possível restaurar o padrão. Tente novamente.')));
                  }
                }
              },
              child: const Text('Restaurar padrão'),
            ),
          TextButton(onPressed: salvando ? null : () => Navigator.pop(dialogContext), child: const Text('Cancelar')),
          FilledButton(onPressed: salvando ? null : () async {
            if (!formKey.currentState!.validate()) return;
            setModalState(() => salvando = true);
            try {
              final url = controller.text.trim();
              await _repository.atualizarVideoExercicio(ex.id, url.isEmpty ? null : url);
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              if (mounted) await _carregarExercicios();
            } catch (error, stack) {
              AppLogger.i.error('Falha ao atualizar video do exercicio.', stack);
              if (dialogContext.mounted) {
                setModalState(() => salvando = false);
                ScaffoldMessenger.of(dialogContext).showSnackBar(const SnackBar(content: Text('Não foi possível salvar o vídeo. Tente novamente.')));
              }
            }
          }, child: Text(salvando ? 'Salvando...' : 'Salvar')),
        ],
      ),
    ));
    await Navigator.of(context).push(route);
    await route.completed;
    controller.dispose();
  }

  IconData _iconePorGrupo(String grupo) {
    switch (grupo.toLowerCase()) {
      case 'peitoral':
        return Icons.fitness_center;
      case 'costas':
        return Icons.accessibility_new;
      case 'quadríceps':
      case 'posterior':
      case 'glúteo':
        return Icons.directions_walk;
      case 'ombros':
        return Icons.shield_outlined;
      case 'bíceps':
      case 'tríceps':
        return Icons.sports_gymnastics;
      case 'cárdio':
        return Icons.directions_run;
      default:
        return Icons.fitness_center;
    }
  }
}
