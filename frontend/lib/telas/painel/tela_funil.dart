import 'dart:async';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../componentes/page_header.dart';
import '../../modelos/edital.dart';
import '../../servicos/api_servico.dart';
import '../../servicos/formatadores.dart';

typedef FunnelPage = TelaFunil;
typedef DragTargetFunil = DragTarget<RegistroJson>;
typedef DraggableFunil = Draggable<RegistroJson>;

class TelaFunil extends StatefulWidget {
  final ValueChanged<Edital>? onSimularDisputa;

  const TelaFunil({super.key, this.onSimularDisputa});

  @override
  State<TelaFunil> createState() => _TelaFunilState();
}

class _TelaFunilState extends State<TelaFunil> {
  bool _carregando = true;
  String? _erro;
  ListaRegistros _cards = [];

  final ScrollController _scrollHorizontalCtrl = ScrollController();
  final GlobalKey _boardViewportKey = GlobalKey();
  late final Map<String, GlobalKey> _colunaKeys = {
    for (final etapa in _etapas) etapa['chave'] as String: GlobalKey(),
  };
  Timer? _autoScrollTimer;
  int _direcaoAutoScroll = 0; // -1 esquerda, 0 parado, 1 direita

  static const ListaRegistros _etapas = [
    {
      'chave': 'INTERESSE',
      'titulo': 'Interesse',
      'cor': Color(0xFF2563EB),
    },
    {
      'chave': 'ANALISANDO',
      'titulo': 'Em Análise',
      'cor': Color(0xFF0284C7),
    },
    {
      'chave': 'PROPOSTA_EM_PREPARO',
      'titulo': 'Preparando Proposta',
      'cor': Color(0xFFD97706),
    },
    {
      'chave': 'PARTICIPANDO',
      'titulo': 'Proposta Enviada',
      'cor': Color(0xFF1D4ED8),
    },
    {
      'chave': 'GANHOU',
      'titulo': 'Ganha',
      'cor': Color(0xFF16A34A),
    },
    {
      'chave': 'PERDEU',
      'titulo': 'Perdida',
      'cor': Color(0xFFDC2626),
    },
  ];

  @override
  void initState() {
    super.initState();
    _carregarFunil();
  }

  @override
  void dispose() {
    _pararAutoScroll();
    _scrollHorizontalCtrl.dispose();
    super.dispose();
  }

  void _rolarParaEtapa(String chave) {
    final ctx = _colunaKeys[chave]?.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      alignment: 0.1,
    );
  }

  void _tratarScrollComShift(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    if (!HardwareKeyboard.instance.isShiftPressed) return;
    if (!_scrollHorizontalCtrl.hasClients) return;

    final delta = event.scrollDelta.dy != 0
        ? event.scrollDelta.dy
        : event.scrollDelta.dx;
    final destino = (_scrollHorizontalCtrl.offset + delta).clamp(
      0.0,
      _scrollHorizontalCtrl.position.maxScrollExtent,
    );
    _scrollHorizontalCtrl.jumpTo(destino);
  }

  void _atualizarAutoScroll(Offset globalPos) {
    final box =
        _boardViewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !_scrollHorizontalCtrl.hasClients) {
      _pararAutoScroll();
      return;
    }

    final topLeft = box.localToGlobal(Offset.zero);
    final leftEdge = topLeft.dx;
    final rightEdge = topLeft.dx + box.size.width;
    const zonaBorda = 60.0;

    int novaDirecao = 0;
    if (globalPos.dx <= leftEdge + zonaBorda) {
      novaDirecao = -1;
    } else if (globalPos.dx >= rightEdge - zonaBorda) {
      novaDirecao = 1;
    }

    if (novaDirecao == 0) {
      _pararAutoScroll();
      return;
    }

    if (_direcaoAutoScroll == novaDirecao && _autoScrollTimer != null) {
      return;
    }

    _direcaoAutoScroll = novaDirecao;
    _autoScrollTimer?.cancel();
    _autoScrollTimer = Timer.periodic(
      const Duration(milliseconds: 50),
      (_) {
        if (!mounted || !_scrollHorizontalCtrl.hasClients) {
          _pararAutoScroll();
          return;
        }
        final passo = _direcaoAutoScroll * 28.0;
        final destino = (_scrollHorizontalCtrl.offset + passo).clamp(
          0.0,
          _scrollHorizontalCtrl.position.maxScrollExtent,
        );
        if ((destino - _scrollHorizontalCtrl.offset).abs() < 0.5) return;
        _scrollHorizontalCtrl.animateTo(
          destino,
          duration: const Duration(milliseconds: 70),
          curve: Curves.linear,
        );
      },
    );
  }

  void _pararAutoScroll() {
    _direcaoAutoScroll = 0;
    _autoScrollTimer?.cancel();
    _autoScrollTimer = null;
  }

  Future<void> _carregarFunil() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final dados = await listarAcompanhamentosFunil();
      if (!mounted) return;
      setState(() => _cards = dados);
    } catch (e) {
      if (!mounted) return;
      setState(() => _erro = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  String _normalizarStatus(dynamic statusRaw) {
    final s = (statusRaw ?? 'INTERESSE').toString().toUpperCase().trim();
    if (s.contains('ANALIS')) return 'ANALISANDO';
    if (s == 'PROPOSTA_EM_PREPARO' ||
        s.contains('PREPARO') ||
        s.contains('EMPAC') ||
        s.contains('PENDEN')) {
      return 'PROPOSTA_EM_PREPARO';
    }
    if (s == 'PARTICIPANDO' || s.contains('ENVIADA')) return 'PARTICIPANDO';
    if (s.contains('GANH')) return 'GANHOU';
    if (s.contains('PERD') || s.contains('DESCART') || s.contains('CANCEL')) {
      return 'PERDEU';
    }
    return 'INTERESSE';
  }

  int _extrairId(RegistroJson card) {
    final raw = card['id'] ?? card['idAcompanhamento'] ?? 0;
    return raw is int ? raw : int.tryParse(raw.toString()) ?? 0;
  }

  Future<void> _moverCard(RegistroJson card, String novaEtapa) async {
    final id = _extrairId(card);
    setState(() {
      final idx = _cards.indexWhere((c) => _extrairId(c) == id);
      if (idx != -1) {
        _cards[idx] = {..._cards[idx], 'status': novaEtapa};
      }
    });
    await moverCardFunil(id, novaEtapa);
  }

  Future<void> _confirmarExclusao(RegistroJson card) async {
    final titulo = (card['objeto'] ??
            card['titulo'] ??
            card['orgao'] ??
            'esta licitação')
        .toString();

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir licitação do funil?'),
        content: Text(
          'Deseja remover "$titulo" do seu funil de acompanhamento?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );

    if (confirmar != true) return;
    final id = _extrairId(card);
    await excluirCardFunil(id);
    if (!mounted) return;
    setState(() {
      _cards.removeWhere((c) => _extrairId(c) == id);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Licitação removida do funil.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final largura = MediaQuery.of(context).size.width;

    return Padding(
      padding: EdgeInsets.all(largura < 760 ? 20.0 : 36.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Funil de Disputas',
            subtitle:
                'Arraste os cards livremente entre etapas ou use o menu de 3 pontinhos para mover e excluir.',
            actions: [
              OutlinedButton.icon(
                onPressed: _carregando ? null : _carregarFunil,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Atualizar Funil'),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (!_carregando && _erro == null) ...[
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: _etapas.map((etapa) {
                final chave = etapa['chave'] as String;
                final titulo = etapa['titulo'] as String;
                final corEtapa = etapa['cor'] as Color;
                final count = _cards
                    .where((c) => _normalizarStatus(c['status']) == chave)
                    .length;
                final ativo = count > 0;

                return ActionChip(
                  key: Key('chip_resumo_funil_$chave'),
                  backgroundColor:
                      ativo ? corEtapa.withValues(alpha: 0.12) : null,
                  side: ativo ? BorderSide(color: corEtapa) : null,
                  avatar: ativo
                      ? Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: corEtapa,
                            shape: BoxShape.circle,
                          ),
                        )
                      : null,
                  label: Text(
                    '$titulo ($count)',
                    style: ativo
                        ? TextStyle(
                            color: corEtapa,
                            fontWeight: FontWeight.w700,
                          )
                        : null,
                  ),
                  onPressed: () => _rolarParaEtapa(chave),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
          ],
          if (_carregando)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else if (_erro != null)
            Expanded(
              child: Center(
                child: Text(
                  _erro!,
                  style: const TextStyle(color: Color(0xFFDC2626)),
                ),
              ),
            )
          else
            Expanded(
              child: Listener(
                key: _boardViewportKey,
                onPointerSignal: _tratarScrollComShift,
                child: Scrollbar(
                  controller: _scrollHorizontalCtrl,
                  thumbVisibility: true,
                  trackVisibility: true,
                  interactive: true,
                  child: SingleChildScrollView(
                    controller: _scrollHorizontalCtrl,
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _etapas.map((etapa) {
                        final chave = etapa['chave'] as String;
                        final titulo = etapa['titulo'] as String;
                        final cor = etapa['cor'] as Color;
                        final itensColuna = _cards
                            .where(
                              (c) => _normalizarStatus(c['status']) == chave,
                            )
                            .toList();

                        return _buildColunaKanban(
                          chave: chave,
                          titulo: titulo,
                          cor: cor,
                          itens: itensColuna,
                          isDark: isDark,
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildColunaKanban({
    required String chave,
    required String titulo,
    required Color cor,
    required ListaRegistros itens,
    required bool isDark,
  }) {
    final corColuna =
        isDark ? const Color(0xFF131C2E) : const Color(0xFFEFF4FA);
    final corBorda =
        isDark ? const Color(0xFF243049) : const Color(0xFFD6E0EE);

    return DragTargetFunil(
      key: _colunaKeys[chave],
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) {
        _pararAutoScroll();
        _moverCard(details.data, chave);
      },
      builder: (context, candidateData, _) {
        final destacando = candidateData.isNotEmpty;
        return Container(
          width: 280,
          margin: const EdgeInsets.only(right: 16),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: destacando ? cor.withValues(alpha: 0.14) : corColuna,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: destacando ? cor : corBorda,
              width: destacando ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: cor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      titulo,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: cor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${itens.length}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: cor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: itens.isEmpty
                    ? Center(
                        child: Text(
                          'Arraste um edital para cá',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark
                                ? const Color(0xFF64748B)
                                : const Color(0xFF94A3B8),
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: itens.length,
                        itemBuilder: (context, index) {
                          final card = itens[index];
                          return _buildCardArrastavel(card, isDark);
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCardArrastavel(RegistroJson card, bool isDark) {
    final widgetCard = _buildCardVisual(card, isDark);
    return DraggableFunil(
      data: card,
      onDragUpdate: (details) => _atualizarAutoScroll(details.globalPosition),
      onDragEnd: (_) => _pararAutoScroll(),
      onDraggableCanceled: (_, _) => _pararAutoScroll(),
      onDragCompleted: _pararAutoScroll,
      feedback: Material(
        elevation: 6,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(width: 256, child: widgetCard),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: widgetCard),
      child: widgetCard,
    );
  }

  Widget _buildCardVisual(RegistroJson card, bool isDark) {
    final orgao =
        (card['orgao'] ?? card['nomeOrgao'] ?? 'Órgão Público').toString();
    final objeto =
        (card['objeto'] ?? card['descricao'] ?? 'Edital em acompanhamento')
            .toString();
    final uf = (card['uf'] ?? '').toString();
    final valor = card['valorEstimado'] ?? card['valorTotalEstimado'];
    final valorFormatado =
        (valor is num && valor > 0) ? formatarMoeda(valor) : 'Valor a definir';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A2540) : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDark ? const Color(0xFF2C3B59) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  orgao,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Opções do card',
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.more_vert,
                  size: 18,
                  color: isDark
                      ? const Color(0xFF94A3B8)
                      : const Color(0xFF64748B),
                ),
                onSelected: (opcao) {
                  if (opcao == 'EXCLUIR') {
                    _confirmarExclusao(card);
                  } else if (opcao == 'SIMULAR_SANDBOX') {
                    final valorNum = (valor is num) ? valor.toDouble() : 0.0;
                    final idLic = int.tryParse(
                          (card['idLicitacao'] ?? card['id'] ?? '0').toString(),
                        ) ??
                        0;
                    widget.onSimularDisputa?.call(
                      Edital(
                        id: idLic,
                        numeroControlePncp:
                            (card['numeroControlePncp'] ?? '').toString(),
                        titulo: (card['modalidade'] ??
                                card['titulo'] ??
                                'Pregão Eletrônico')
                            .toString(),
                        orgao: orgao,
                        objeto: objeto,
                        valorEstimado: valorNum,
                        valor: valorFormatado,
                        uf: uf,
                        dataEncerramento: card['dataEncerramentoProposta']
                            ?.toString(),
                      ),
                    );
                  } else {
                    _moverCard(card, opcao);
                  }
                },
                itemBuilder: (context) => [
                  if (widget.onSimularDisputa != null) ...[
                    const PopupMenuItem<String>(
                      value: 'SIMULAR_SANDBOX',
                      child: Row(
                        children: [
                          Icon(
                            Icons.gavel_rounded,
                            size: 18,
                            color: Color(0xFF004CA3),
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Disputar',
                            style: TextStyle(
                              color: Color(0xFF004CA3),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const PopupMenuDivider(),
                  ],
                  ..._etapas.map(
                    (e) => PopupMenuItem<String>(
                      value: e['chave'] as String,
                      child: Text('Mover para: ${e['titulo']}'),
                    ),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem<String>(
                    value: 'EXCLUIR',
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: Color(0xFFDC2626),
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Excluir do funil',
                          style: TextStyle(
                            color: Color(0xFFDC2626),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            objeto,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color:
                  isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                valorFormatado,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: isDark
                      ? const Color(0xFF34D399)
                      : const Color(0xFF16A34A),
                ),
              ),
              if (uf.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: (isDark
                            ? const Color(0xFF60A5FA)
                            : const Color(0xFF2563EB))
                        .withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    uf,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? const Color(0xFF93C5FD)
                          : const Color(0xFF2563EB),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}