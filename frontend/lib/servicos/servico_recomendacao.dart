import '../modelos/edital.dart';

class EditalRecomendado {
  final Edital edital;
  final int score;
  final List<String> motivos;
  final bool bloqueadoPorNegativa;

  const EditalRecomendado({
    required this.edital,
    required this.score,
    required this.motivos,
    this.bloqueadoPorNegativa = false,
  });
}

/// Motor inteligente de pontuação e ranqueamento de editais com base no
/// Perfilamento Empresarial Completo (UFs/Nacional, CNAEs, palavras positivas
/// e negativas, esferas, modalidades, tickets mínimo/máximo e porte ME/EPP).
class ServicoRecomendacao {
  const ServicoRecomendacao._();

  static List<EditalRecomendado> ranquear({
    required List<Edital> editais,
    required Map<String, dynamic> perfil,
    bool ocultarExcluidosPorNegativa = true,
  }) {
    final atuacaoNacional = perfil['atuacaoNacional'] == true;
    final ufs = ((perfil['ufs'] as List<dynamic>?) ?? [])
        .map((e) => e.toString().toUpperCase())
        .toSet();
    final modalidades = ((perfil['modalidades'] as List<dynamic>?) ?? [])
        .map((e) => e.toString().toLowerCase())
        .toList();
    final esferas = ((perfil['esferas'] as List<dynamic>?) ?? [])
        .map((e) => e.toString().toUpperCase())
        .toSet();
    final palavrasPositivas = (perfil['palavrasChave']?.toString() ?? '')
        .split(',')
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.length >= 2)
        .toList();
    final palavrasNegativas = (perfil['palavrasNegativas']?.toString() ?? '')
        .split(',')
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.length >= 2)
        .toList();

    final faixa = perfil['faixaValor']?.toString() ?? 'QUALQUER';
    final vlMin = (perfil['valorMinimo'] as num?)?.toDouble();
    final vlMax = (perfil['valorMaximo'] as num?)?.toDouble();
    final porte = (perfil['porte']?.toString() ?? '').toUpperCase();
    final beneficioMeEpp = perfil['beneficioMeEpp'] != false;

    final avaliados = editais.map((edital) {
      int pontos = 38;
      final motivos = <String>[];
      bool bateuNegativa = false;

      final textoBusca =
          '${edital.objeto} ${edital.orgao} ${edital.titulo}'.toLowerCase();

      // 1. Filtro de exclusão por palavras-chave negativas
      for (final neg in palavrasNegativas) {
        if (textoBusca.contains(neg)) {
          bateuNegativa = true;
          pontos -= 45;
          motivos.add('Fora do escopo ($neg)');
          break;
        }
      }

      // 2. Abrangência geográfica (UF específica ou Atuação Nacional)
      final ufEdital = edital.uf.toUpperCase();
      if (ufs.contains(ufEdital)) {
        pontos += 24;
        motivos.add('UF $ufEdital');
      } else if (atuacaoNacional && ufEdital.isNotEmpty) {
        pontos += 14;
        motivos.add('Atuação Nacional');
      }

      // 3. Segmento, CNAE e palavras-chave positivas
      int palavrasMatch = 0;
      String? primeiroTermoMatch;
      for (final p in palavrasPositivas) {
        if (textoBusca.contains(p)) {
          palavrasMatch++;
          primeiroTermoMatch ??= p;
        }
      }
      if (palavrasMatch > 0) {
        pontos += (palavrasMatch * 11).clamp(12, 28);
        motivos.add('Segmento compatível');
      }

      // 4. Modalidade licitatória
      final tituloLower = edital.titulo.toLowerCase();
      if (modalidades.any((m) => tituloLower.contains(m))) {
        pontos += 12;
        motivos.add('Modalidade');
      }

      // 5. Esfera governamental inferida pelo nome do órgão comprador
      if (esferas.isNotEmpty) {
        final esferaEdital = _inferirEsferaOrgao(edital.orgao, edital.uf);
        if (esferaEdital != null && esferas.contains(esferaEdital)) {
          pontos += 8;
          motivos.add('Esfera ${_rotuloEsfera(esferaEdital)}');
        }
      }

      // 6. Capacidade financeira (Ticket Mínimo / Ticket Máximo ou Faixa)
      final v = edital.valorEstimado;
      if (v > 0) {
        if (vlMin != null || vlMax != null) {
          final acimaDoMin = vlMin == null || v >= vlMin;
          final abaixoDoMax = vlMax == null || v <= vlMax;
          if (acimaDoMin && abaixoDoMax) {
            pontos += 12;
            motivos.add('Dentro do ticket');
          } else if (vlMax != null && v > vlMax * 1.25) {
            pontos -= 16;
          }
        } else {
          final faixaOk = faixa == 'QUALQUER' ||
              (faixa == 'ATE_100K' && v <= 100000) ||
              (faixa == 'ACIMA_100K' && v >= 100000) ||
              (faixa == 'ACIMA_500K' && v >= 500000);
          if (faixaOk) {
            pontos += 8;
            motivos.add('Faixa de valor');
          }
        }

        // 7. Benefício LC 123/2006 (contratações até R$ 80 mil exclusivas ME/EPP)
        final ehPequenoPorte =
            porte == 'MEI' || porte == 'ME' || porte == 'EPP';
        if (ehPequenoPorte && beneficioMeEpp && v <= 80000) {
          pontos += 6;
          motivos.add('Vantagem ME/EPP (LC 123)');
        }
      }

      if (motivos.isEmpty) {
        motivos.add('Oportunidade PNCP');
      }

      return EditalRecomendado(
        edital: edital,
        score: pontos.clamp(15, 99),
        motivos: motivos,
        bloqueadoPorNegativa: bateuNegativa,
      );
    }).where((item) {
      if (ocultarExcluidosPorNegativa && item.bloqueadoPorNegativa) {
        return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.score.compareTo(a.score));

    return avaliados;
  }

  static String? _inferirEsferaOrgao(String orgao, String uf) {
    final o = orgao.toLowerCase();
    if (o.contains('ministério') ||
        o.contains('ministerio') ||
        o.contains('universidade federal') ||
        o.contains('instituto federal') ||
        o.contains('união') ||
        o.contains('comando d') ||
        o.contains('exército') ||
        o.contains('marinha') ||
        o.contains('aeronáutica')) {
      return 'FEDERAL';
    }
    if (o.contains('prefeitura') ||
        o.contains('município') ||
        o.contains('municipio') ||
        o.contains('municipal') ||
        o.contains('câmara municipal')) {
      return 'MUNICIPAL';
    }
    if (uf.toUpperCase() == 'DF' && o.contains('distrit')) {
      return 'DISTRITAL';
    }
    if (o.contains('estado') ||
        o.contains('estadual') ||
        o.contains('secretaria de estado') ||
        o.contains('tribunal de justiça')) {
      return 'ESTADUAL';
    }
    return null;
  }

  static String _rotuloEsfera(String esfera) {
    switch (esfera) {
      case 'FEDERAL':
        return 'Federal';
      case 'ESTADUAL':
        return 'Estadual';
      case 'MUNICIPAL':
        return 'Municipal';
      case 'DISTRITAL':
        return 'Distrital';
      default:
        return esfera;
    }
  }
}
