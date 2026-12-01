import 'package:flutter/material.dart';
import '../../configuracoes/tema_app.dart';
import '../../modelos/edital.dart';
import '../../servicos/api_servico.dart';
import '../../servicos/formatadores.dart';
import 'modais_conta.dart';

typedef DashboardPage = TelaDashboard;

class _DashboardSnapshot {
  final Map<String, dynamic> resumo;
  final int qtdFunil;
  final int qtdDocsTotal;
  final int qtdDocsAlerta;
  final List<({Edital edital, int score})> destaquesPerfil;
  final List<({String titulo, String tipo, DateTime data, int dias})>
      proximosPrazos;

  const _DashboardSnapshot({
    required this.resumo,
    required this.qtdFunil,
    required this.qtdDocsTotal,
    required this.qtdDocsAlerta,
    required this.destaquesPerfil,
    required this.proximosPrazos,
  });
}

class TelaDashboard extends StatefulWidget {
  final ValueChanged<String>? aoSelecionarUf;
  final ValueChanged<Edital>? aoSelecionarEdital;
  final ValueChanged<int>? aoIrParaAba;

  const TelaDashboard({
    super.key,
    this.aoSelecionarUf,
    this.aoSelecionarEdital,
    this.aoIrParaAba,
  });

  @override
  State<TelaDashboard> createState() => _TelaDashboardState();
}

class _TelaDashboardState extends State<TelaDashboard> {
  late Future<_DashboardSnapshot> _dadosFuture;
  bool _sincronizando = false;
  String? _ufHover;

  @override
  void initState() {
    super.initState();
    _dadosFuture = _carregarTudo();
  }

  Future<_DashboardSnapshot> _carregarTudo() async {
    final resumo = await buscarDadosDashboard();

    int qtdFunil = 0;
    int qtdDocsTotal = 0;
    int qtdDocsAlerta = 0;
    final prazos = <({String titulo, String tipo, DateTime data, int dias})>[];
    final hoje = DateTime.now();
    final baseHoje = DateTime(hoje.year, hoje.month, hoje.day);

    try {
      final funil = await listarAcompanhamentosFunil();
      qtdFunil = funil.length;
      for (final item in funil) {
        final raw = item['dataEncerramentoProposta'] ??
            item['dataEncerramento'] ??
            item['prazo'];
        final dt = raw != null ? DateTime.tryParse('$raw') : null;
        if (dt != null) {
          final dias = DateTime(dt.year, dt.month, dt.day)
              .difference(baseHoje)
              .inDays;
          prazos.add((
            titulo: (item['orgao'] ?? item['titulo'] ?? 'Licitação no Funil')
                .toString(),
            tipo: 'Edital no Funil',
            data: dt,
            dias: dias,
          ));
        }
      }
    } catch (_) {}

    try {
      final docs = await listarDocumentosEmpresa();
      qtdDocsTotal = docs.length;
      for (final doc in docs) {
        if (doc.dataValidade != null) {
          final d = doc.dataValidade!;
          final dias =
              DateTime(d.year, d.month, d.day).difference(baseHoje).inDays;
          if (dias <= 15) qtdDocsAlerta++;
          prazos.add((
            titulo: doc.titulo,
            tipo: 'Certidão',
            data: d,
            dias: dias,
          ));
        }
      }
    } catch (_) {}

    prazos.sort((a, b) => a.data.compareTo(b.data));

    final destaques = <({Edital edital, int score})>[];
    try {
      final perfil = await PreferenciasConta.carregarPerfilLicitacoes();
      final editais = await buscarLicitacoes();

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

      for (final edital in editais) {
        int pts = 42;
        if (ufs.contains(edital.uf.toUpperCase())) pts += 26;
        final txt =
            '${edital.objeto} ${edital.orgao} ${edital.titulo}'.toLowerCase();
        int matches = 0;
        for (final p in palavras) {
          if (txt.contains(p)) matches++;
        }
        if (matches > 0) pts += (matches * 12).clamp(12, 24);
        if (modalidades.any((m) => edital.titulo.toLowerCase().contains(m))) {
          pts += 12;
        }
        final v = edital.valorEstimado;
        if (v > 0 &&
            (faixa == 'QUALQUER' ||
                (faixa == 'ATE_100K' && v <= 100000) ||
                (faixa == 'ACIMA_100K' && v >= 100000) ||
                (faixa == 'ACIMA_500K' && v >= 500000))) {
          pts += 8;
        }
        destaques.add((edital: edital, score: pts.clamp(38, 98)));
      }
      destaques.sort((a, b) => b.score.compareTo(a.score));
    } catch (_) {}

    return _DashboardSnapshot(
      resumo: resumo,
      qtdFunil: qtdFunil,
      qtdDocsTotal: qtdDocsTotal,
      qtdDocsAlerta: qtdDocsAlerta,
      destaquesPerfil: destaques.take(3).toList(),
      proximosPrazos: prazos.take(4).toList(),
    );
  }

  Future<void> _executarSyncManual() async {
    setState(() => _sincronizando = true);
    try {
      final res = await sincronizarPncpAgora();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['mensagem']?.toString() ?? 'Sincronização concluída.',
          ),
          backgroundColor: const Color(0xFF059669),
        ),
      );
      setState(() {
        _dadosFuture = _carregarTudo();
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } finally {
      if (mounted) setState(() => _sincronizando = false);
    }
  }

  String _formatarDataCurta(DateTime d) {
    final dia = d.day.toString().padLeft(2, '0');
    final mes = d.month.toString().padLeft(2, '0');
    return '$dia/$mes/${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final c = CoresPainel.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final largura = constraints.maxWidth;
        final isCompact = largura < 760;
        final empilharSecoes = largura < 940;
        final kpisEmQuatro = largura >= 1060;
        final paddingTela = isCompact ? 20.0 : 36.0;

        return FutureBuilder<_DashboardSnapshot>(
          future: _dadosFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return _DashboardSkeleton(
                padding: paddingTela,
                empilharKpis: isCompact,
                empilharSecoes: empilharSecoes,
              );
            }

            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.cloud_off, size: 48, color: c.textoSutil),
                      const SizedBox(height: 16),
                      Text(
                        'Não foi possível carregar os indicadores.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: c.texto,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${snapshot.error}',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: c.textoSecundario, fontSize: 13),
                      ),
                      const SizedBox(height: 16),
                      TextButton.icon(
                        onPressed: () =>
                            setState(() => _dadosFuture = _carregarTudo()),
                        icon: const Icon(Icons.refresh),
                        label: const Text('Tentar novamente'),
                      ),
                    ],
                  ),
                ),
              );
            }

            final snap = snapshot.data!;
            final dados = snap.resumo;
            final licitacoesAtivas =
                dados['licitacoesAtivas']?.toString() ?? '0';
            final disputasGanhas = formatarMoeda(dados['disputasGanhas']);
            final mensagemAlerta =
                dados['alerta']?.toString() ?? 'Base sincronizada com o PNCP.';
            final volumePorUf =
                (dados['volumePorUf'] as List<dynamic>?) ?? [];
            final ultimas =
                (dados['ultimasOportunidades'] as List<dynamic>?) ?? [];

            final maxQtd = volumePorUf.fold<int>(
              1,
              (max, item) => ((item['quantidade'] as num?)?.toInt() ?? 0) > max
                  ? (item['quantidade'] as num).toInt()
                  : max,
            );

            final labelCertidoes = snap.qtdDocsAlerta > 0
                ? '${snap.qtdDocsAlerta} alerta${snap.qtdDocsAlerta == 1 ? "" : "s"}'
                : (snap.qtdDocsTotal > 0 ? 'Em dia' : '0 cadastradas');

            final kpis = [
              _buildKpiCard(
                c,
                titulo: 'Licitações Ativas (PNCP)',
                valor: licitacoesAtivas,
                subtitulo: 'Ver editais disponíveis',
                icone: Icons.gavel_rounded,
                onTap: () => widget.aoIrParaAba?.call(2),
              ),
              _buildKpiCard(
                c,
                titulo: 'No Funil de Disputas',
                valor: '${snap.qtdFunil}',
                subtitulo: 'Oportunidades acompanhadas',
                icone: Icons.filter_alt_outlined,
                onTap: () => widget.aoIrParaAba?.call(3),
              ),
              _buildKpiCard(
                c,
                titulo: 'Certidões e Documentos',
                valor: labelCertidoes,
                subtitulo: snap.qtdDocsTotal > 0
                    ? '${snap.qtdDocsTotal} documento(s) monitorado(s)'
                    : 'Cadastre suas CNDs',
                icone: Icons.verified_user_outlined,
                corValor: snap.qtdDocsAlerta > 0 ? c.alertaIcone : c.texto,
                onTap: () => widget.aoIrParaAba?.call(5),
              ),
              _buildKpiCard(
                c,
                titulo: 'Disputas Ganhas',
                valor: disputasGanhas,
                subtitulo: 'Valor total conquistado',
                icone: Icons.emoji_events_outlined,
                corValor: c.sucesso,
                onTap: () => widget.aoIrParaAba?.call(3),
              ),
            ];

            final cardGrafico = _buildCardGraficoUf(
              c,
              volumePorUf: volumePorUf,
              maxQtd: maxQtd,
            );
            final cardRecentes = _buildCardRecentes(c, ultimas: ultimas);
            final cardDestaques = _buildCardDestaquesPerfil(
              c,
              destaques: snap.destaquesPerfil,
            );
            final cardPrazos = _buildCardProximosPrazos(
              c,
              prazos: snap.proximosPrazos,
            );

            return SingleChildScrollView(
              padding: EdgeInsets.all(paddingTela),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Cabeçalho executivo alinhado nas extremidades
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 16,
                      runSpacing: 12,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Olá, ${SessaoUsuario.nomeUsuario}!',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: TemaApp.fonteSerifada,
                                fontFamilyFallback: TemaApp.fallbackSerifada,
                                fontSize: isCompact ? 23 : 28,
                                fontWeight: FontWeight.bold,
                                color: c.texto,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Visão geral das licitações do PNCP, funil de disputas e certidões da empresa.',
                              style: TextStyle(
                                fontSize: 13.5,
                                color: c.textoSecundario,
                              ),
                            ),
                          ],
                        ),
                        ElevatedButton.icon(
                          onPressed:
                              _sincronizando ? null : _executarSyncManual,
                          icon: _sincronizando
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.sync_rounded, size: 18),
                          label: Text(
                            _sincronizando
                                ? 'Sincronizando PNCP...'
                                : 'Sincronizar PNCP',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF004CA3),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 2. Banner institucional refinado da última sincronização PNCP
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: c.destaqueFundo,
                      border: Border.all(
                        color: c.destaque.withValues(alpha: 0.28),
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF004CA3),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'PNCP',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            mensagemAlerta,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: c.texto,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        if (!isCompact && widget.aoIrParaAba != null) ...[
                          const SizedBox(width: 12),
                          TextButton(
                            onPressed: () => widget.aoIrParaAba!.call(2),
                            child: const Text(
                              'Explorar editais',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 3. Grade de 4 KPIs clicáveis
                  if (kpisEmQuatro)
                    Row(
                      children: [
                        for (int i = 0; i < kpis.length; i++) ...[
                          Expanded(child: kpis[i]),
                          if (i < kpis.length - 1) const SizedBox(width: 18),
                        ],
                      ],
                    )
                  else if (!isCompact)
                    Column(
                      children: [
                        Row(
                          children: [
                            Expanded(child: kpis[0]),
                            const SizedBox(width: 18),
                            Expanded(child: kpis[1]),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(child: kpis[2]),
                            const SizedBox(width: 18),
                            Expanded(child: kpis[3]),
                          ],
                        ),
                      ],
                    )
                  else
                    Column(
                      children: [
                        for (int i = 0; i < kpis.length; i++) ...[
                          kpis[i],
                          if (i < kpis.length - 1) const SizedBox(height: 14),
                        ],
                      ],
                    ),
                  const SizedBox(height: 24),

                  // 4. Linha principal: Gráfico BI de UF + Últimas Oportunidades
                  if (empilharSecoes)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        cardGrafico,
                        const SizedBox(height: 22),
                        cardRecentes,
                      ],
                    )
                  else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 3, child: cardGrafico),
                        const SizedBox(width: 22),
                        Expanded(flex: 2, child: cardRecentes),
                      ],
                    ),
                  const SizedBox(height: 24),

                  // 5. Segunda linha: Destaques para o Perfil + Próximos Prazos
                  if (empilharSecoes)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        cardDestaques,
                        const SizedBox(height: 22),
                        cardPrazos,
                      ],
                    )
                  else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 3, child: cardDestaques),
                        const SizedBox(width: 22),
                        Expanded(flex: 2, child: cardPrazos),
                      ],
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildCardGraficoUf(
    CoresPainel c, {
    required List<dynamic> volumePorUf,
    required int maxQtd,
  }) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: c.superficie,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.borda),
        boxShadow: [
          BoxShadow(
            color: c.sombra,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Distribuição de Licitações por Estado (UF)',
            style: TextStyle(
              fontFamily: TemaApp.fonteSerifada,
              fontFamilyFallback: TemaApp.fallbackSerifada,
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: c.texto,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Clique em um estado para filtrar os editais correspondentes.',
            style: TextStyle(color: c.textoSecundario, fontSize: 12.5),
          ),
          const SizedBox(height: 22),
          if (volumePorUf.isEmpty)
            SizedBox(
              height: 210,
              child: Center(
                child: Text(
                  'Aguardando primeira sincronização do PNCP.',
                  style: TextStyle(color: c.textoSecundario),
                ),
              ),
            )
          else
            SizedBox(
              height: 236,
              child: Stack(
                children: [
                  // Linhas horizontais sutis de grade (estilo BI)
                  Positioned.fill(
                    bottom: 28,
                    top: 16,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(
                        4,
                        (_) => Divider(
                          height: 1,
                          thickness: 1,
                          color: c.borda.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: volumePorUf.map((ponto) {
                      final qtd = (ponto['quantidade'] as num?)?.toInt() ?? 0;
                      final uf = ponto['label']?.toString() ?? '-';
                      final altura = (qtd / maxQtd) * 155.0;
                      return _buildBarraGrafico(
                        c,
                        altura: altura < 14 ? 14 : altura,
                        uf: uf,
                        qtd: qtd,
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCardRecentes(CoresPainel c, {required List<dynamic> ultimas}) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: c.superficie,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.borda),
        boxShadow: [
          BoxShadow(
            color: c.sombra,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Últimas Oportunidades Importadas',
            style: TextStyle(
              fontFamily: TemaApp.fonteSerifada,
              fontFamilyFallback: TemaApp.fallbackSerifada,
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: c.texto,
            ),
          ),
          const SizedBox(height: 14),
          if (ultimas.isEmpty)
            Text(
              'Nenhuma licitação importada ainda.',
              style: TextStyle(color: c.textoSecundario),
            )
          else
            for (int i = 0; i < ultimas.length; i++) ...[
              _buildItemRecente(
                c,
                ultimas[i] as Map<String, dynamic>,
              ),
              if (i < ultimas.length - 1) Divider(height: 14, color: c.borda),
            ],
        ],
      ),
    );
  }

  Widget _buildCardDestaquesPerfil(
    CoresPainel c, {
    required List<({Edital edital, int score})> destaques,
  }) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: c.superficie,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.borda),
        boxShadow: [
          BoxShadow(
            color: c.sombra,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Destaques para o seu Perfil',
                      style: TextStyle(
                        fontFamily: TemaApp.fonteSerifada,
                        fontFamilyFallback: TemaApp.fallbackSerifada,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: c.texto,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Editais com maior aderência às preferências da empresa.',
                      style: TextStyle(color: c.textoSecundario, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              if (widget.aoIrParaAba != null)
                TextButton.icon(
                  onPressed: () => widget.aoIrParaAba!.call(1),
                  icon: const Icon(Icons.arrow_forward_rounded, size: 15),
                  label: const Text('Ver todas'),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (destaques.isEmpty)
            Text(
              'Configure seu Perfil de Licitações para receber recomendações personalizadas.',
              style: TextStyle(color: c.textoSecundario, fontSize: 13),
            )
          else
            for (int i = 0; i < destaques.length; i++) ...[
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () =>
                      widget.aoSelecionarEdital?.call(destaques[i].edital),
                  borderRadius: BorderRadius.circular(8),
                  hoverColor: c.destaqueFundo.withValues(alpha: 0.55),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: (destaques[i].score >= 80
                                    ? c.sucesso
                                    : c.destaque)
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${destaques[i].score}%',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: destaques[i].score >= 80
                                  ? c.sucesso
                                  : c.destaque,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                destaques[i].edital.orgao,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                  color: c.texto,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${destaques[i].edital.titulo} • ${destaques[i].edital.valor}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: c.textoSecundario,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: c.textoSutil,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (i < destaques.length - 1) Divider(height: 12, color: c.borda),
            ],
        ],
      ),
    );
  }

  Widget _buildCardProximosPrazos(
    CoresPainel c, {
    required List<({String titulo, String tipo, DateTime data, int dias})>
        prazos,
  }) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: c.superficie,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.borda),
        boxShadow: [
          BoxShadow(
            color: c.sombra,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Próximos Prazos',
                  style: TextStyle(
                    fontFamily: TemaApp.fonteSerifada,
                    fontFamilyFallback: TemaApp.fallbackSerifada,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: c.texto,
                  ),
                ),
              ),
              if (widget.aoIrParaAba != null)
                TextButton.icon(
                  onPressed: () => widget.aoIrParaAba!.call(4),
                  icon: const Icon(Icons.calendar_month_outlined, size: 15),
                  label: const Text('Agenda'),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (prazos.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: c.sucesso.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.sucesso.withValues(alpha: 0.25)),
              ),
              child: Row(
                children: [
                  Icon(Icons.check_circle_outline_rounded,
                      color: c.sucesso, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Tudo em dia! Nenhum prazo de proposta ou certidão vencendo no momento.',
                      style: TextStyle(
                        fontSize: 13,
                        color: c.texto,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            for (int i = 0; i < prazos.length; i++) ...[
              Row(
                children: [
                  Icon(
                    prazos[i].tipo == 'Certidão'
                        ? Icons.description_outlined
                        : Icons.event_outlined,
                    size: 18,
                    color: prazos[i].dias <= 15 ? c.alertaIcone : c.destaque,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          prazos[i].titulo,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: c.texto,
                          ),
                        ),
                        Text(
                          '${prazos[i].tipo} • ${_formatarDataCurta(prazos[i].data)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: c.textoSecundario,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    prazos[i].dias < 0
                        ? 'Vencido'
                        : prazos[i].dias == 0
                            ? 'Hoje'
                            : '${prazos[i].dias}d',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: prazos[i].dias < 0
                          ? const Color(0xFFEF4444)
                          : prazos[i].dias <= 15
                              ? c.alertaIcone
                              : c.sucesso,
                    ),
                  ),
                ],
              ),
              if (i < prazos.length - 1) Divider(height: 16, color: c.borda),
            ],
        ],
      ),
    );
  }

  Widget _buildKpiCard(
    CoresPainel c, {
    required String titulo,
    required String valor,
    required String subtitulo,
    required IconData icone,
    Color? corValor,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: c.superficie,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: c.borda),
            boxShadow: [
              BoxShadow(
                color: c.sombra,
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      titulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: c.textoSecundario,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: c.destaqueFundo,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(icone, color: c.destaque, size: 19),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                valor,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: corValor ?? c.texto,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitulo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: c.textoSutil),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBarraGrafico(
    CoresPainel c, {
    required double altura,
    required String uf,
    required int qtd,
  }) {
    final isHovered = _ufHover == uf;
    final textoQtd = qtd == 1 ? '1 licitação' : '$qtd licitações';
    final podeFiltrar =
        widget.aoSelecionarUf != null && uf.isNotEmpty && uf != '-';

    return Tooltip(
      message: podeFiltrar
          ? '$uf: $textoQtd — clique para filtrar editais'
          : '$uf: $textoQtd',
      waitDuration: const Duration(milliseconds: 160),
      child: MouseRegion(
        cursor:
            podeFiltrar ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _ufHover = uf),
        onExit: (_) {
          if (_ufHover == uf) setState(() => _ufHover = null);
        },
        child: GestureDetector(
          onTap: podeFiltrar ? () => widget.aoSelecionarUf!.call(uf) : null,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                '$qtd',
                style: TextStyle(
                  color: isHovered ? c.destaque : c.textoSecundario,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                width: isHovered ? 40 : 36,
                height: isHovered ? altura + 4 : altura,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: isHovered
                        ? const [Color(0xFF93C5FD), Color(0xFF3B82F6)]
                        : (c.escuro
                            ? const [Color(0xFF60A5FA), Color(0xFF2563EB)]
                            : const [Color(0xFF3B82F6), Color(0xFF1D4ED8)]),
                  ),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(6)),
                  boxShadow: isHovered
                      ? [
                          BoxShadow(
                            color: const Color(0xFF3B82F6)
                                .withValues(alpha: 0.35),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                uf,
                style: TextStyle(
                  color: isHovered ? c.destaque : c.textoSecundario,
                  fontSize: 12,
                  fontWeight: isHovered ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildItemRecente(CoresPainel c, Map<String, dynamic> item) {
    final orgao = item['orgao']?.toString() ?? 'Órgão Público';
    final modalidade = item['modalidade']?.toString() ?? '';
    final edital = item['numeroEdital']?.toString() ?? '';
    final uf = item['uf']?.toString() ?? '';
    final podeAbrir = widget.aoSelecionarEdital != null;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: podeAbrir
            ? () {
                final editalObj = Edital.fromJson(item, formatarMoeda);
                widget.aoSelecionarEdital!.call(editalObj);
              }
            : null,
        borderRadius: BorderRadius.circular(8),
        hoverColor: c.destaqueFundo.withValues(alpha: 0.55),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: c.destaqueFundo,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.account_balance, color: c.destaque, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      orgao,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                        color: c.texto,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$modalidade $edital ${uf.isNotEmpty ? "• $uf" : ""}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.textoSecundario,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (podeAbrir) ...[
                const SizedBox(width: 6),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: c.textoSutil,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardSkeleton extends StatefulWidget {
  final double padding;
  final bool empilharKpis;
  final bool empilharSecoes;

  const _DashboardSkeleton({
    required this.padding,
    required this.empilharKpis,
    required this.empilharSecoes,
  });

  @override
  State<_DashboardSkeleton> createState() => _DashboardSkeletonState();
}

class _DashboardSkeletonState extends State<_DashboardSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _opacidade;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..repeat(reverse: true);
    _opacidade = Tween<double>(begin: 0.45, end: 0.92).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Widget _bloco(
    CoresPainel c, {
    double? width,
    required double height,
    double radius = 10,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: c.escuro ? const Color(0xFF1D2940) : const Color(0xFFE2E8F0),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }

  Widget _cardPlaceholder(CoresPainel c, {required double height}) {
    return Container(
      height: height,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: c.superficie,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.borda),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _bloco(c, width: 140, height: 13, radius: 6),
          const SizedBox(height: 14),
          _bloco(c, width: 90, height: 28, radius: 8),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = CoresPainel.of(context);

    return FadeTransition(
      opacity: _opacidade,
      child: SingleChildScrollView(
        padding: EdgeInsets.all(widget.padding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _bloco(c, width: 280, height: 32, radius: 8),
                _bloco(c, width: 160, height: 42, radius: 10),
              ],
            ),
            const SizedBox(height: 20),
            _bloco(c, width: double.infinity, height: 48, radius: 10),
            const SizedBox(height: 24),
            if (widget.empilharKpis)
              Column(
                children: [
                  _cardPlaceholder(c, height: 112),
                  const SizedBox(height: 14),
                  _cardPlaceholder(c, height: 112),
                ],
              )
            else
              Row(
                children: [
                  Expanded(child: _cardPlaceholder(c, height: 116)),
                  const SizedBox(width: 18),
                  Expanded(child: _cardPlaceholder(c, height: 116)),
                  const SizedBox(width: 18),
                  Expanded(child: _cardPlaceholder(c, height: 116)),
                  const SizedBox(width: 18),
                  Expanded(child: _cardPlaceholder(c, height: 116)),
                ],
              ),
            const SizedBox(height: 24),
            if (widget.empilharSecoes)
              Column(
                children: [
                  _cardPlaceholder(c, height: 300),
                  const SizedBox(height: 22),
                  _cardPlaceholder(c, height: 300),
                ],
              )
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: _cardPlaceholder(c, height: 320)),
                  const SizedBox(width: 22),
                  Expanded(flex: 2, child: _cardPlaceholder(c, height: 320)),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
