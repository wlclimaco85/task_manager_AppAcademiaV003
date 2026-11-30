import 'dart:convert';
import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

class LinhaImportacaoTreino {
  final int numero;
  final String treino, exercicio, grupo, repeticoes, observacoes;
  final int series, descanso;
  final double carga;
  const LinhaImportacaoTreino({
    required this.numero,
    required this.treino,
    required this.exercicio,
    required this.grupo,
    required this.series,
    required this.repeticoes,
    required this.carga,
    required this.descanso,
    this.observacoes = '',
  });
}

/// Lê tabelas explícitas; não interpreta treinos livres nem executa OCR.
class ImportacaoTreinoParser {
  static const limiteBytes = 10 * 1024 * 1024;
  static const limitePaginas = 50;
  static const colunas =
      'treino;exercicio;grupo;series;repeticoes;carga_kg;descanso_s;observacoes';
  Future<List<LinhaImportacaoTreino>> parse(
    String nomeArquivo,
    Uint8List bytes,
  ) async {
    if (bytes.isEmpty) throw const FormatException('O arquivo está vazio.');
    if (bytes.length > limiteBytes) {
      throw const FormatException('O arquivo deve ter no máximo 10 MB.');
    }
    final extensao = nomeArquivo.toLowerCase().split('.').last;
    List<List<String>> tabela;
    try {
      switch (extensao) {
        case 'csv':
          String texto;
          try {
            texto = utf8.decode(bytes);
          } on FormatException {
            texto = latin1.decode(bytes);
          }
          tabela = _texto(texto);
          break;
        case 'xlsx':
          final arquivo = Excel.decodeBytes(bytes);
          final candidatas = arquivo.tables.values
              .where(
                (s) => s.rows.any(
                  (r) => r.any(
                    (v) => v?.value.toString().trim().isNotEmpty == true,
                  ),
                ),
              )
              .toList();
          if (candidatas.length != 1) {
            throw const FormatException(
              'Use uma única aba preenchida na planilha.',
            );
          }
          tabela = candidatas.single.rows
              .map((r) => r.map((v) => v?.value.toString() ?? '').toList())
              .toList();
          break;
        case 'pdf':
          final documento = PdfDocument(inputBytes: bytes);
          try {
            if (documento.pages.count > limitePaginas) {
              throw const FormatException(
                'O PDF deve ter no máximo 50 páginas.',
              );
            }
            final texto = PdfTextExtractor(documento).extractText();
            if (texto.trim().isEmpty) {
              throw const FormatException(
                'PDF sem texto selecionável. PDFs escaneados não são aceitos; exporte uma tabela CSV ou Excel.',
              );
            }
            tabela = _texto(texto, pdf: true);
          } finally {
            documento.dispose();
          }
          break;
        default:
          throw const FormatException(
            'Formato não suportado. Escolha Excel (.xlsx), CSV ou PDF com texto selecionável.',
          );
      }
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException(
        'Não foi possível ler o arquivo. Verifique se está íntegro e no formato indicado.',
      );
    }
    return _validar(tabela);
  }

  List<List<String>> _texto(String texto, {bool pdf = false}) {
    texto = texto
        .replaceFirst('\uFEFF', '')
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n');
    final primeira = texto
        .split('\n')
        .firstWhere((l) => l.trim().isNotEmpty, orElse: () => '');
    if (primeira.isEmpty) return [];
    // O cabeçalho define o separador; vírgulas decimais nas linhas não interferem.
    var separador = ';';
    if (primeira.contains('\t')) {
      separador = '\t';
    } else if (!primeira.contains(';') && primeira.contains(',')) {
      separador = ',';
    } else if (pdf && !primeira.contains(';')) {
      final linhas = texto
          .split('\n')
          .where((l) => l.trim().isNotEmpty)
          .map((l) => l.trim().split(RegExp(r'\s{2,}')))
          .toList();
      if (linhas.first.length < 7) {
        throw const FormatException(
          'PDF sem tabela reconhecível. Use o modelo com colunas treino;exercicio;grupo;series;repeticoes;carga_kg;descanso_s, ou importe CSV/Excel.',
        );
      }
      return linhas;
    }
    return _csv(texto, separador);
  }

  List<List<String>> _csv(String texto, String separador) {
    final linhas = <List<String>>[];
    var linha = <String>[];
    var campo = StringBuffer();
    var aspas = false;
    var fechouAspas = false;
    for (var i = 0; i < texto.length; i++) {
      final c = texto[i];
      if (aspas) {
        if (c == '"') {
          if (i + 1 < texto.length && texto[i + 1] == '"') {
            campo.write('"');
            i++;
          } else {
            aspas = false;
            fechouAspas = true;
          }
        } else {
          campo.write(c);
        }
      } else if (c == separador || c == '\n') {
        linha.add(campo.toString());
        campo = StringBuffer();
        fechouAspas = false;
        if (c == '\n') {
          linhas.add(linha);
          linha = [];
        }
      } else if (c == '"' && campo.isEmpty && !fechouAspas) {
        aspas = true;
      } else {
        if (c == '"' || (fechouAspas && c.trim().isNotEmpty)) {
          throw const FormatException(
            'CSV com aspas inválidas. Exporte novamente usando o modelo.',
          );
        }
        if (!fechouAspas) campo.write(c);
      }
    }
    if (aspas) {
      throw const FormatException('CSV com campo entre aspas não fechado.');
    }
    linha.add(campo.toString());
    linhas.add(linha);
    return linhas;
  }

  List<LinhaImportacaoTreino> _validar(List<List<String>> tabela) {
    tabela = tabela.where((r) => r.any((v) => v.trim().isNotEmpty)).toList();
    if (tabela.length < 2 || tabela.length > 501) {
      throw const FormatException('Use cabeçalho e de 1 a 500 exercícios.');
    }
    String normalizar(String v) {
      v = v
          .toLowerCase()
          .trim()
          .replaceAll(RegExp(r'[áàãâ]'), 'a')
          .replaceAll(RegExp(r'[éê]'), 'e')
          .replaceAll('í', 'i')
          .replaceAll(RegExp(r'[óôõ]'), 'o')
          .replaceAll('ú', 'u')
          .replaceAll('ç', 'c')
          .replaceAll(RegExp(r'[^a-z0-9]+'), '_');
      return const {
            'divisao': 'treino',
            'nome': 'exercicio',
            'grupo_muscular': 'grupo',
            'carga': 'carga_kg',
            'descanso': 'descanso_s',
            'descanso_segundos': 'descanso_s',
          }[v] ??
          v;
    }

    final headers = tabela.first.map(normalizar).toList();
    if (headers.toSet().length != headers.length) {
      throw const FormatException('Há colunas repetidas.');
    }
    for (final coluna in colunas.split(';').where((c) => c != 'observacoes')) {
      if (!headers.contains(coluna)) {
        throw FormatException(
          'Coluna ausente: $coluna. Adapte a exportação ao modelo exibido.',
        );
      }
    }
    final resultado = <LinhaImportacaoTreino>[];
    final treinos = <String>{};
    for (var i = 1; i < tabela.length; i++) {
      final row = tabela[i];
      String ler(String key) {
        final pos = headers.indexOf(key);
        return pos < 0 || pos >= row.length ? '' : row[pos].trim();
      }

      if (row.length > headers.length) {
        throw FormatException('Linha ${i + 1}: há valores além do cabeçalho.');
      }
      for (final coluna in headers.where(
        (c) => !colunas.split(';').contains(c),
      )) {
        if (ler(coluna).isNotEmpty) {
          throw FormatException(
            'Linha ${i + 1}: coluna não suportada "$coluna". '
            'Técnicas e alternativas devem ser configuradas no montador após a importação.',
          );
        }
      }
      for (final coluna
          in colunas.split(';').where((c) => c != 'observacoes')) {
        if (ler(coluna).isEmpty) {
          throw FormatException(
            'Linha ${i + 1}: informe $coluna. Nenhum valor será estimado.',
          );
        }
      }
      int? inteiro(String valor) {
        final n = double.tryParse(valor.replaceAll(',', '.'));
        return n != null && n.isFinite && n == n.truncateToDouble()
            ? n.toInt()
            : null;
      }

      final series = inteiro(ler('series'));
      final descanso = inteiro(ler('descanso_s'));
      final carga = double.tryParse(ler('carga_kg').replaceAll(',', '.'));
      if (series == null ||
          series < 1 ||
          series > 100 ||
          descanso == null ||
          descanso < 0 ||
          descanso > 86400 ||
          carga == null ||
          !carga.isFinite ||
          carga < 0) {
        throw FormatException(
          'Linha ${i + 1}: séries, carga ou descanso inválidos.',
        );
      }
      treinos.add(ler('treino'));
      if (treinos.length > 6) {
        throw const FormatException(
          'O montador aceita até 6 divisões por ficha.',
        );
      }
      resultado.add(
        LinhaImportacaoTreino(
          numero: i + 1,
          treino: ler('treino'),
          exercicio: ler('exercicio'),
          grupo: ler('grupo'),
          series: series,
          repeticoes: ler('repeticoes'),
          carga: carga,
          descanso: descanso,
          observacoes: ler('observacoes'),
        ),
      );
    }
    return resultado;
  }
}
