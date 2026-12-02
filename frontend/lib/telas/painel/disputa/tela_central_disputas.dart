import 'package:flutter/material.dart';
import '../../../componentes/page_header.dart';
import '../../../configuracoes/tema_app.dart';
import '../../../modelos/disputa_modelos.dart';
import '../../../modelos/edital.dart';
import '../../../servicos/api_servico.dart';
import '../../../servicos/disputa_sandbox_servico.dart';
import '../../../servicos/formatadores.dart';
import '../../../servicos/servico_recomendacao.dart';
import '../../../util/format_edital.dart';
import '../modais_conta.dart';
import 'tela_sala_disputa.dart';

/// Lobby da Sandbox de Pregão Eletrônico: lista salas ativas/recentes e todas as
/// licitações vigentes do PNCP prontas para simulação em tempo real.
class TelaCentralDisputas extends StatefulWidget {
  final Edital? editalPreSelecionado;
  final int selecaoNonce;
  final VoidCallback? onIrParaFunil;

  const TelaCentralDisputas({
    super.key,
    this.editalPreSelecionado,
    this.selecaoNonce = 0,
    this.onIrParaFunil,
  });

  @override
  State<TelaCentralDisputas> createState() => _TelaCentralDisputasState();
}

class _TelaCentralDisputasState extends State<TelaCentralDisputas> {
  final TextEditingController _buscaCtrl = TextEditingController();

  bool _carregando = true;
  bool _sincronizandoPncp = false;
  EstadoSalaDisputa? _salaAbertaNaTela;
  List<SalaDisputaResumo> _salas = [];
  List<EditalRecomendado> _vigentesRanqueadas = [];
  int _ultimoNonceProcessado = -1;

  @override
  void initState() {
    super.initState();
    _carregarTudo();
  }

  @override
  void didUpdateWidget(covariant TelaCentralDisputas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.editalPreSelecionado != null &&
        widget.selecaoNonce != _ultimoNonceProcessado) {
      _ultimoNonceProcessado = widget.selecaoNonce;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.editalPreSelecionado != null) {
          _abrirModalConfigurarSala(widget.editalPreSelecionado!);
        }
      });
    }
  }

  @override
  void dispose() {
    _buscaCtrl.dispose();
    super.dispose();
  }

  Future<void> _carregarTudo() async {
    setState(() => _carregando = true);
    try {
      final resultados = await Future.wait([
        DisputaSandboxServico.listarSalas(),
        DisputaSandboxServico.listarLicitacoesVigentes(limite: 60),
        PreferenciasConta.carregarPerfilLicitacoes(),
      ]);

      final salas = resultados[0] as List<SalaDisputaResumo>;
      final vigentes = resultados[1] as List<Edital>;
      final perfil = resultados[2] as Map<String, dynamic>;

      final ranqueadas = ServicoRecomendacao.ranquear(
        editais: vigentes,
        perfil: perfil,
        ocultarExcluidosPorNegativa: false,
      );

      if (!mounted) return;
      setState(() {
        _salas = salas;
        _vigentesRanqueadas = ranqueadas;
        _carregando = false;
      });

      if (widget.editalPreSelecionado != null &&
          widget.selecaoNonce != _ultimoNonceProcessado) {
        _ultimoNonceProcessado = widget.selecaoNonce;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && widget.editalPreSelecionado != null) {
            _abrirModalConfigurarSala(widget.editalPreSelecionado!);
          }
        });
      }
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  Future<void> _sincronizarPncp() async {
    setState(() => _sincronizandoPncp = true);
    try {
      await sincronizarPncpAgora();
      await _carregarTudo();
    } catch (_) {
      await _carregarTudo();
    } finally {
      if (mounted) setState(() => _sincronizandoPncp = false);
    }
  }

  Future<void> _entrarSalaExistente(int idSala) async {
    final est = await DisputaSandboxServico.obterEstadoSala(idSala);
    if (est != null && mounted) {
      setState(() => _salaAbertaNaTela = est);
    }
  }

  Future<void> _abrirModalConfigurarSala(Edital edital) async {
    int cenarioIdx = 0;
    String modoTempo = 'DEMO_90S';
    int qtdBots = 3;

    const cenarios = [
      (
        titulo: 'Apresentação',
        subtitulo: '90s · 3 robôs',
        modoTempo: 'DEMO_90S',
        qtdBots: 3,
        descricao: '90s + prorrogação de 20s com perfis equilibrados.',
        robos: [
          (
            nome: 'Conservador',
            dica: 'Lances cautelosos com margem alta; recua quando o preço cai demais.',
          ),
          (
            nome: 'Competitivo',
            dica: 'Acompanha o ritmo do mercado com descontos moderados e constantes.',
          ),
          (
            nome: 'Agressivo',
            dica: 'Disputa até o limite mínimo, pressionando nos segundos finais.',
          ),
        ],
      ),
      (
        titulo: 'Robô sob pressão',
        subtitulo: '90s · 4 robôs',
        modoTempo: 'DEMO_90S',
        qtdBots: 4,
        descricao: '90s + prorrogação de 20s em nível acirrado com 4 robôs.',
        robos: [
          (
            nome: 'Conservador',
            dica: 'Lances cautelosos com margem alta; recua quando o preço cai demais.',
          ),
          (
            nome: 'Competitivo',
            dica: 'Acompanha o ritmo do mercado com descontos moderados e constantes.',
          ),
          (
            nome: 'Agressivo',
            dica: 'Disputa até o limite mínimo, pressionando nos segundos finais.',
          ),
          (
            nome: 'Competitivo #2',
            dica: 'Concorrente extra que intensifica a disputa e acelera a cobertura de lances.',
          ),
        ],
      ),
      (
        titulo: 'Pregão real',
        subtitulo: '10 min · 3 robôs',
        modoTempo: 'OFICIAL_10M',
        qtdBots: 3,
        descricao: '10 min de etapa aberta + prorrogação oficial de 2 min.',
        robos: [
          (
            nome: 'Conservador',
            dica: 'Lances cautelosos com margem alta; recua quando o preço cai demais.',
          ),
          (
            nome: 'Competitivo',
            dica: 'Acompanha o ritmo do mercado com descontos moderados e constantes.',
          ),
          (
            nome: 'Agressivo',
            dica: 'Disputa até o limite mínimo, pressionando nos segundos finais.',
          ),
        ],
      ),
    ];

    final vlBasePadrao =
        edital.valorEstimado > 0 ? edital.valorEstimado : 100000.0;
    final vlRefCtrl = TextEditingController(
      text: formatarValorPtBrSemSimbolo(vlBasePadrao),
    );
    final propInicialCtrl = TextEditingController(
      text: formatarValorPtBrSemSimbolo(vlBasePadrao),
    );

    final confirmar = await showDialog<bool>(
      context: context,
      barrierColor: const Color(0xFF0F172A).withValues(alpha: 0.6),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final cenarioAtual = cenarios[cenarioIdx];
          final tetoAtual = edital.valorEstimado > 0
              ? edital.valorEstimado
              : (parseValorPtBr(vlRefCtrl.text) ?? vlBasePadrao);
          final propAtual = parseValorPtBr(propInicialCtrl.text);
          final acimaDoTeto = propAtual == null || propAtual > tetoAtual + 0.005;

          final String feedbackTexto;
          final Color feedbackCor;
          if (propAtual == null) {
            feedbackTexto = 'Informe um valor válido';
            feedbackCor = const Color(0xFFDC2626);
          } else if (propAtual > tetoAtual + 0.005) {
            feedbackTexto = 'Acima do teto';
            feedbackCor = const Color(0xFFDC2626);
          } else if ((propAtual - tetoAtual).abs() <= 0.005) {
            feedbackTexto = 'Sem desconto sobre o teto';
            feedbackCor = const Color(0xFFD97706);
          } else {
            final pct = tetoAtual > 0
                ? ((tetoAtual - propAtual) / tetoAtual * 100)
                    .toStringAsFixed(1)
                    .replaceAll('.', ',')
                : '0,0';
            feedbackTexto = '−$pct% abaixo do teto';
            feedbackCor = const Color(0xFF059669);
          }

          return AlertDialog(
            title: Row(
              children: [
                const Icon(
                  Icons.gavel_rounded,
                  color: Color(0xFF004CA3),
                  size: 22,
                ),
                const SizedBox(width: 10),
                const Text('Iniciar Sala de Disputa'),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF004CA3).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: const Color(0xFF004CA3).withValues(alpha: 0.35),
                    ),
                  ),
                  child: const Text(
                    'Sandbox',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF004CA3),
                    ),
                  ),
                ),
              ],
            ),
            contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            actionsPadding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
            content: SizedBox(
              width: 520,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.05)
                            : const Color(0xFF0F172A).withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${formatarModalidadeEdital(edital.titulo)} • ${formatarOrgaoPtBr(edital.orgao)} (${edital.uf})',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextoObjetoExpandivel(
                            texto: formatarObjetoPtBr(edital.objeto),
                            maxLinhasColapsado: 3,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.4,
                              color: isDark
                                  ? const Color(0xFF94A3B8)
                                  : const Color(0xFF475569),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        const Text(
                          'Cenário da disputa',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Tooltip(
                          message: 'Baseado na Lei 14.133/2021 e IN SEGES 73/2022',
                          child: Icon(
                            Icons.info_outline_rounded,
                            size: 16,
                            color: isDark
                                ? const Color(0xFF94A3B8)
                                : const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: List.generate(cenarios.length, (idx) {
                        final item = cenarios[idx];
                        final selecionado = idx == cenarioIdx;
                        const corAtiva = Color(0xFF2563EB);
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: idx < cenarios.length - 1 ? 8 : 0,
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () {
                                setModalState(() {
                                  cenarioIdx = idx;
                                  modoTempo = item.modoTempo;
                                  qtdBots = item.qtdBots;
                                });
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 140),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: selecionado
                                      ? corAtiva.withValues(
                                          alpha: isDark ? 0.18 : 0.08,
                                        )
                                      : (isDark
                                          ? const Color(0xFF1E293B)
                                              .withValues(alpha: 0.6)
                                          : const Color(0xFFF8FAFC)),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: selecionado
                                        ? corAtiva
                                        : (isDark
                                            ? const Color(0xFF334155)
                                            : const Color(0xFFE0E0E0)),
                                    width: selecionado ? 1.5 : 1,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.titulo,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: selecionado
                                            ? (isDark
                                                ? const Color(0xFF93C5FD)
                                                : const Color(0xFF1D4ED8))
                                            : null,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      item.subtitulo,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: isDark
                                            ? const Color(0xFF94A3B8)
                                            : const Color(0xFF64748B),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      cenarioAtual.descricao,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark
                            ? const Color(0xFFCBD5E1)
                            : const Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: cenarioAtual.robos.map((robo) {
                        return Tooltip(
                          message: robo.dica,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF1E293B)
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: isDark
                                    ? const Color(0xFF334155)
                                    : const Color(0xFFCBD5E1),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.smart_toy_outlined,
                                  size: 13,
                                  color: isDark
                                      ? const Color(0xFF93C5FD)
                                      : const Color(0xFF004CA3),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  robo.nome,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 20),
                    if (edital.valorEstimado <= 0) ...[
                      TextField(
                        controller: vlRefCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [MoedaPtBrInputFormatter()],
                        onChanged: (_) => setModalState(() {}),
                        decoration: const InputDecoration(
                          labelText:
                              'Orçamento sigiloso no PNCP — Valor base para simulação',
                          prefixText: 'R\$ ',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    TextField(
                      key: const Key('campo_proposta_inicial_sandbox'),
                      controller: propInicialCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [MoedaPtBrInputFormatter()],
                      onChanged: (_) => setModalState(() {}),
                      decoration: InputDecoration(
                        labelText: 'Sua proposta inicial',
                        prefixText: 'R\$ ',
                        helperText: 'Teto: ${formatarMoeda(tetoAtual)}',
                        errorText: acimaDoTeto ? feedbackTexto : null,
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    if (!acimaDoTeto) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            (propAtual - tetoAtual).abs() <= 0.005
                                ? Icons.info_outline_rounded
                                : Icons.trending_down_rounded,
                            size: 15,
                            color: feedbackCor,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            feedbackTexto,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: feedbackCor,
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0284C7).withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: const Color(0xFF0284C7).withValues(alpha: 0.5),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 1),
                            child: Icon(
                              Icons.info_outline_rounded,
                              size: 18,
                              color: Color(0xFF0284C7),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.4,
                                  color: isDark
                                      ? const Color(0xFFE2E8F0)
                                      : const Color(0xFF0F172A),
                                ),
                                children: const [
                                  TextSpan(
                                    text: 'Ao abrir a sala, este edital entra automaticamente em ',
                                  ),
                                  TextSpan(
                                    text: 'Proposta Enviada',
                                    style: TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                  TextSpan(
                                    text: ' no seu Funil e, ao encerrar, é atualizado automaticamente para ',
                                  ),
                                  TextSpan(
                                    text: 'Ganha',
                                    style: TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                  TextSpan(text: ' ou '),
                                  TextSpan(
                                    text: 'Perdida',
                                    style: TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                  TextSpan(text: '.'),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Divider(height: 1),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancelar'),
              ),
              ElevatedButton.icon(
                key: const Key('botao_confirmar_abertura_sandbox'),
                onPressed: acimaDoTeto ? null : () => Navigator.of(ctx).pop(true),
                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                label: const Text('Entrar na Sala ao Vivo'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF004CA3),
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          );
        },
      ),
    );

    final vlBase = parseValorPtBr(vlRefCtrl.text);
    final propInicial = parseValorPtBr(propInicialCtrl.text);
    vlRefCtrl.dispose();
    propInicialCtrl.dispose();

    if (confirmar != true || !mounted) return;

    final salaCriada = await DisputaSandboxServico.criarOuEntrarSala(
      edital: edital,
      modoTempo: modoTempo,
      valorReferenciaBase: vlBase,
      propostaInicialCliente: propInicial,
      quantidadeBotsMercado: qtdBots,
    );

    if (!mounted) return;
    setState(() => _salaAbertaNaTela = salaCriada);
  }

  @override
  Widget build(BuildContext context) {
    if (_salaAbertaNaTela != null) {
      return TelaSalaDisputa(
        estadoInicial: _salaAbertaNaTela!,
        onVoltarLobby: () {
          setState(() => _salaAbertaNaTela = null);
          _carregarTudo();
        },
        onIrParaFunil: widget.onIrParaFunil,
      );
    }

    final c = CoresPainel.of(context);
    final largura = MediaQuery.of(context).size.width;
    final termo = _buscaCtrl.text.trim().toLowerCase();

    final filtradas = _vigentesRanqueadas.where((item) {
      if (termo.isEmpty) return true;
      final e = item.edital;
      return '${e.titulo} ${e.orgao} ${e.objeto} ${e.uf} ${e.municipio}'
          .toLowerCase()
          .contains(termo);
    }).toList();

    return Padding(
      padding: EdgeInsets.all(largura < 720 ? 20 : 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Sala de Disputa (Sandbox)',
            subtitle:
                'Simule pregões eletrônicos em tempo real sobre licitações vigentes do PNCP, com atualização automática do seu Funil.',
            badge: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFF059669).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Text(
                'Lei 14.133/2021',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF059669),
                ),
              ),
            ),
            actions: [
              OutlinedButton.icon(
                onPressed: _carregando ? null : _carregarTudo,
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: const Text('Atualizar'),
              ),
              ElevatedButton.icon(
                onPressed: _sincronizandoPncp ? null : _sincronizarPncp,
                icon: const Icon(Icons.sync_rounded, size: 17),
                label: Text(
                  _sincronizandoPncp ? 'Sincronizando...' : 'Sincronizar PNCP',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF004CA3),
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _buscaCtrl,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search_rounded),
              hintText:
                  'Filtrar licitações vigentes por objeto, órgão comprador, município ou UF...',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: _carregando
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    children: [
                      if (_salas.isNotEmpty) ...[
                        Text(
                          'Salas de Disputa Ativas e Recentes',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: c.texto,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 14,
                          runSpacing: 14,
                          children: _salas
                              .map((s) => _buildCardSalaResumo(c, s))
                              .toList(),
                        ),
                        const SizedBox(height: 26),
                      ],
                      Text(
                        'Licitações Vigentes Disponíveis para Disputar (${filtradas.length})',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: c.texto,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ...filtradas.map((rec) => _buildCardEditalVigente(c, rec)),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardSalaResumo(CoresPainel c, SalaDisputaResumo s) {
    final corStatus = s.estaAtiva
        ? const Color(0xFF059669)
        : const Color(0xFF64748B);

    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 290, maxWidth: 380),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: c.superficie,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: s.estaAtiva
                ? const Color(0xFF059669).withValues(alpha: 0.45)
                : c.borda,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: corStatus.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    s.estaAtiva
                        ? 'AO VIVO • ${s.segundosRestantes}s'
                        : 'ENCERRADA',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: corStatus,
                    ),
                  ),
                ),
                Text(
                  s.uf,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: c.destaque,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              formatarOrgaoPtBr(s.orgao),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: c.texto,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              formatarObjetoPtBr(s.objeto),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: c.textoSecundario),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Menor: ${formatarMoeda(s.menorLanceAtual)}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF059669),
                  ),
                ),
                ElevatedButton(
                  onPressed: () => _entrarSalaExistente(s.idSala),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF004CA3),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                  ),
                  child: Text(s.estaAtiva ? 'Retomar Disputa' : 'Ver Ata'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCardEditalVigente(CoresPainel c, EditalRecomendado rec) {
    final e = rec.edital;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.superficie,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.borda),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 12,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: c.destaqueFundo,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${rec.score}% aderente ao perfil',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: c.destaque,
                        ),
                      ),
                    ),
                    Text(
                      '${formatarModalidadeEdital(e.titulo)} • ${formatarOrgaoPtBr(e.orgao)} (${e.uf})',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: c.texto,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TextoObjetoExpandivel(
                  texto: formatarObjetoPtBr(e.objeto),
                  maxLinhasColapsado: 3,
                  style: TextStyle(fontSize: 13, color: c.textoSecundario),
                ),
                const SizedBox(height: 8),
                Text(
                  'Estimado: ${e.valor} • Situação: ${e.situacao}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: c.sucesso,
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton.icon(
            key: Key('botao_simular_edital_${e.id}'),
            onPressed: () => _abrirModalConfigurarSala(e),
            icon: const Icon(Icons.gavel_rounded, size: 17),
            label: const Text('Disputar'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF004CA3),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
            ),
          ),
        ],
      ),
    );
  }
}
