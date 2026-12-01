import 'package:flutter/material.dart';
import '../../configuracoes/tema_app.dart';
import '../../modelos/edital.dart';
import '../../servicos/api_servico.dart';
import 'modais_conta.dart';

class TelaRecomendacoes extends StatefulWidget {
  final ValueChanged<Edital> onAnalisar;
  final VoidCallback? onAbrirPerfilLicitacoes;

  const TelaRecomendacoes({
    super.key,
    required this.onAnalisar,
    this.onAbrirPerfilLicitacoes,
  });

  @override
  State<TelaRecomendacoes> createState() => _TelaRecomendacoesState();
}

class _EditalRecomendado {
  final Edital edital;
  final int score;
  final List<String> motivos;

  const _EditalRecomendado({
    required this.edital,
    required this.score,
    required this.motivos,
  });
}

class _TelaRecomendacoesState extends State<TelaRecomendacoes> {
  bool _carregando = true;
  String? _erro;
  Map<String, dynamic> _perfil = {};
  List<_EditalRecomendado> _recomendados = [];

  @override
  void initState() {
    super.initState();
    _carregarRecomendacoes();
  }

  Future<void> _carregarRecomendacoes() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final resultados = await Future.wait([
        PreferenciasConta.carregarPerfilLicitacoes(),
        buscarLicitacoes(),
      ]);

      final perfil = resultados[0] as Map<String, dynamic>;
      final editais = resultados[1] as List<Edital>;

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
      final faixa = (perfil['faixaValor']?.toString() ?? 'QUALQUER');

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

        return _EditalRecomendado(
          edital: edital,
          score: pontos.clamp(38, 98),
          motivos: motivos,
        );
      }).toList()
        ..sort((a, b) => b.score.compareTo(a.score));

      if (!mounted) return;
      setState(() {
        _perfil = perfil;
        _recomendados = lista;
        _carregando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erro = e.toString().replaceFirst('Exception: ', '');
        _carregando = false;
      });
    }
  }

  Color _corScore(int score, CoresPainel c) {
    if (score >= 80) return c.sucesso;
    if (score >= 62) return c.destaque;
    return c.alertaIcone;
  }

  @override
  Widget build(BuildContext context) {
    final c = CoresPainel.of(context);
    final isCompact = MediaQuery.of(context).size.width < 760;

    final ufs = ((_perfil['ufs'] as List<dynamic>?) ?? []).join(', ');
    final palavras = (_perfil['palavrasChave']?.toString() ?? '').trim();

    return Padding(
      padding: EdgeInsets.all(isCompact ? 20.0 : 40.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 12,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Recomendações Inteligentes',
                    style: TextStyle(
                      fontFamily: TemaApp.fonteSerifada,
                      fontFamilyFallback: TemaApp.fallbackSerifada,
                      fontSize: isCompact ? 22 : 26,
                      fontWeight: FontWeight.bold,
                      color: c.texto,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Editais do PNCP ranqueados conforme o perfil de atuação da sua empresa.',
                    style: TextStyle(color: c.textoSecundario, fontSize: 13.5),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.onAbrirPerfilLicitacoes != null)
                    OutlinedButton.icon(
                      onPressed: () {
                        widget.onAbrirPerfilLicitacoes!();
                      },
                      icon: const Icon(Icons.tune_rounded, size: 17),
                      label: const Text('Ajustar Perfil'),
                    ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    onPressed: _carregarRecomendacoes,
                    icon: const Icon(Icons.refresh_rounded, size: 17),
                    label: const Text('Recalcular'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF004CA3),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: c.superficie,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: c.borda),
            ),
            child: Row(
              children: [
                Icon(Icons.auto_awesome_outlined, size: 19, color: c.destaque),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Critérios ativos — UFs: ${ufs.isNotEmpty ? ufs : "Todas"}'
                    '${palavras.isNotEmpty ? " • Segmentos: $palavras" : ""}',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: c.textoSecundario,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Expanded(
            child: _carregando
                ? const Center(child: CircularProgressIndicator())
                : _erro != null
                    ? Center(
                        child: Text(
                          'Erro ao carregar recomendações: $_erro',
                          style: TextStyle(color: c.textoSecundario),
                        ),
                      )
                    : _recomendados.isEmpty
                        ? Center(
                            child: Text(
                              'Nenhum edital sincronizado ainda. Sincronize o PNCP no Dashboard.',
                              style: TextStyle(color: c.textoSecundario),
                            ),
                          )
                        : ListView.separated(
                            itemCount: _recomendados.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 14),
                            itemBuilder: (context, index) {
                              final rec = _recomendados[index];
                              final edital = rec.edital;
                              final cor = _corScore(rec.score, c);

                              return Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: c.superficie,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: c.borda),
                                  boxShadow: [
                                    BoxShadow(
                                      color: c.sombra,
                                      blurRadius: 10,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: cor.withValues(alpha: 0.14),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            border: Border.all(
                                              color: cor.withValues(alpha: 0.35),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.auto_awesome_rounded,
                                                size: 14,
                                                color: cor,
                                              ),
                                              const SizedBox(width: 5),
                                              Text(
                                                '${rec.score}% compatível',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  color: cor,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Wrap(
                                            spacing: 6,
                                            runSpacing: 6,
                                            children: rec.motivos.map((m) {
                                              return Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 4,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: c.destaqueFundo,
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  m,
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: c.destaque,
                                                  ),
                                                ),
                                              );
                                            }).toList(),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      '${edital.orgao} • ${edital.titulo}',
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w700,
                                        color: c.texto,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      edital.objeto.isNotEmpty
                                          ? edital.objeto
                                          : 'Objeto não informado no PNCP.',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        color: c.textoSecundario,
                                        height: 1.45,
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          edital.valor,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            color: c.sucesso,
                                          ),
                                        ),
                                        ElevatedButton.icon(
                                          onPressed: () =>
                                              widget.onAnalisar(edital),
                                          icon: const Icon(
                                            Icons.arrow_forward_rounded,
                                            size: 16,
                                          ),
                                          label: const Text('Analisar Edital'),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor:
                                                const Color(0xFF004CA3),
                                            foregroundColor: Colors.white,
                                            elevation: 0,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 10,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}
