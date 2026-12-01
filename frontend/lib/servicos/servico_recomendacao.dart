import '../modelos/edital.dart';

class EditalRecomendado {
  final Edital edital;
  final int score;
  final List<String> motivos;

  const EditalRecomendado({
    required this.edital,
    required this.score,
    required this.motivos,
  });
}

/// Motor único de pontuação e ranqueamento de editais com base no Perfil de Licitações.
class ServicoRecomendacao {
  const ServicoRecomendacao._();

  static List<EditalRecomendado> ranquear({
    required List<Edital> editais,
    required Map<String, dynamic> perfil,
  }) {
    final ufs = ((perfil['ufs'] as List<dynamic>?) ?? [])
        .map((e) => e.toString().toUpperCase())
        .toSet();
    final modalidades = ((perfil['modalidades'] as List<dynamic>?) ?? [])
        .map((e) => e.toString().toLowerCase())
        .toList();
    final palavras = (perfil['palavrasChave']?.toString() ?? '')
        .split(',')
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.length >= 2)
        .toList();
    final faixa = perfil['faixaValor']?.toString() ?? 'QUALQUER';

    final lista = editais.map((edital) {
      int pontos = 42;
      final motivos = <String>[];

      if (ufs.contains(edital.uf.toUpperCase())) {
        pontos += 26;
        motivos.add('UF ${edital.uf}');
      }

      final textoBusca =
          '${edital.objeto} ${edital.orgao} ${edital.titulo}'.toLowerCase();
      int palavrasMatch = 0;
      for (final p in palavras) {
        if (textoBusca.contains(p)) {
          palavrasMatch++;
        }
      }
      if (palavrasMatch > 0) {
        pontos += (palavrasMatch * 12).clamp(12, 24);
        motivos.add('Segmento compatível');
      }

      final tituloLower = edital.titulo.toLowerCase();
      if (modalidades.any((m) => tituloLower.contains(m))) {
        pontos += 12;
        motivos.add('Modalidade');
      }

      final v = edital.valorEstimado;
      final faixaOk = faixa == 'QUALQUER' ||
          (faixa == 'ATE_100K' && v > 0 && v <= 100000) ||
          (faixa == 'ACIMA_100K' && v >= 100000) ||
          (faixa == 'ACIMA_500K' && v >= 500000);
      if (faixaOk && v > 0) {
        pontos += 8;
        motivos.add('Faixa de valor');
      }

      if (motivos.isEmpty) {
        motivos.add('Oportunidade PNCP');
      }

      return EditalRecomendado(
        edital: edital,
        score: pontos.clamp(38, 98),
        motivos: motivos,
      );
    }).toList()
      ..sort((a, b) => b.score.compareTo(a.score));

    return lista;
  }
}
