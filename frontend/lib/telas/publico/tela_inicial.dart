import 'dart:convert';
import 'package:flutter/material.dart';
import '../../componentes/animacao_entrada_scroll.dart';
import '../../componentes/logo_licithub.dart';
import '../../configuracoes/tema_app.dart';
import '../../servicos/api_servico.dart';
import '../../servicos/arquivos_plataforma.dart';

typedef HomeScreen = TelaInicial;

/// Landing Page pública do LicitHub (rota '/').
class TelaInicial extends StatefulWidget {
  const TelaInicial({super.key});

  @override
  State<TelaInicial> createState() => _TelaInicialState();
}

class _TelaInicialState extends State<TelaInicial> {
  static const Color _corNavyProfundo = Color(0xFF061B49);
  static const Color _corTituloEscuro = Color(0xFF0B192C);
  static const Color _corRoyal = Color(0xFF0052CC);
  static const Color _corAzulHover = Color(0xFF2563EB);
  static const Color _corVerdeAtivo = Color(0xFF16A34A);
  static const Color _corBordaSuave = Color(0xFFE2E8F0);
  static const Color _corBordaMedia = Color(0xFFCBD5E1);
  static const Color _corTextoCorpo = Color(0xFF334155);
  static const Color _corGelo = Color(0xFFF8FAFC);

  static const double _alturaNavbar = 78;

  final ScrollController _scrollController = ScrollController();
  final GlobalKey _inicioKey = GlobalKey();
  final GlobalKey _funcionalidadesKey = GlobalKey();
  final GlobalKey _comoFuncionaKey = GlobalKey();
  final GlobalKey _planosKey = GlobalKey();
  final GlobalKey _sobreNosKey = GlobalKey();
  final GlobalKey _faqKey = GlobalKey();
  final GlobalKey _contatoKey = GlobalKey();

  final ValueNotifier<int> _gatilhoInicio = ValueNotifier<int>(0);
  final ValueNotifier<int> _gatilhoFuncionalidades = ValueNotifier<int>(0);
  final ValueNotifier<int> _gatilhoComoFunciona = ValueNotifier<int>(0);
  final ValueNotifier<int> _gatilhoPlanos = ValueNotifier<int>(0);
  final ValueNotifier<int> _gatilhoSobreNos = ValueNotifier<int>(0);
  final ValueNotifier<int> _gatilhoFaq = ValueNotifier<int>(0);
  final ValueNotifier<int> _gatilhoContato = ValueNotifier<int>(0);

  String _navAtiva = 'inicio';
  bool _navbarRolada = false;
  bool _mostrarVoltarTopo = false;
  int? _faqAbertoIndex = 0;

  final Set<String> _chipsPerfilSelecionados = <String>{
    'SP',
    'MG',
    'TI & Nuvem',
    'ME/EPP',
  };

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nomeController = TextEditingController();
  final TextEditingController _emailContatoController = TextEditingController();
  final TextEditingController _assuntoController = TextEditingController();
  final TextEditingController _mensagemController = TextEditingController();
  bool _validarContatoAoDigitar = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_atualizarBotaoTopo);
  }

  void _atualizarBotaoTopo() {
    if (!_scrollController.hasClients || !mounted) return;
    final double offset = _scrollController.offset;
    final bool deveMostrarTopo = offset > 380;
    final bool deveRolada = offset > 16;
    if (deveMostrarTopo != _mostrarVoltarTopo || deveRolada != _navbarRolada) {
      setState(() {
        _mostrarVoltarTopo = deveMostrarTopo;
        _navbarRolada = deveRolada;
      });
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_atualizarBotaoTopo);
    _scrollController.dispose();
    _gatilhoInicio.dispose();
    _gatilhoFuncionalidades.dispose();
    _gatilhoComoFunciona.dispose();
    _gatilhoPlanos.dispose();
    _gatilhoSobreNos.dispose();
    _gatilhoFaq.dispose();
    _gatilhoContato.dispose();
    _nomeController.dispose();
    _emailContatoController.dispose();
    _assuntoController.dispose();
    _mensagemController.dispose();
    super.dispose();
  }

  void _rolarParaSecao(GlobalKey key, {String? idNav}) {
    if (idNav != null && idNav != _navAtiva && mounted) {
      setState(() => _navAtiva = idNav);
    }

    if (key == _inicioKey && _scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeInOutCubic,
      );
    } else {
      final ctx = key.currentContext;
      if (ctx != null && _scrollController.hasClients) {
        final renderObject = ctx.findRenderObject();
        if (renderObject is RenderBox && renderObject.hasSize) {
          final double posicaoAtual = _scrollController.offset;
          final double topoNaTela = renderObject.localToGlobal(Offset.zero).dy;
          final double compensacaoNavbar =
              _alturaNavbar + 10 + MediaQuery.paddingOf(context).top;
          final double destinoBruto =
              posicaoAtual + topoNaTela - compensacaoNavbar;
          final double destino = destinoBruto.clamp(
            _scrollController.position.minScrollExtent,
            _scrollController.position.maxScrollExtent,
          );
          _scrollController.animateTo(
            destino,
            duration: const Duration(milliseconds: 520),
            curve: Curves.easeInOutCubic,
          );
        } else {
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 520),
            curve: Curves.easeInOutCubic,
          );
        }
      }
    }

    if (key == _inicioKey) {
      _gatilhoInicio.value++;
    } else if (key == _funcionalidadesKey) {
      _gatilhoFuncionalidades.value++;
    } else if (key == _comoFuncionaKey) {
      _gatilhoComoFunciona.value++;
    } else if (key == _planosKey) {
      _gatilhoPlanos.value++;
    } else if (key == _sobreNosKey) {
      _gatilhoSobreNos.value++;
    } else if (key == _faqKey) {
      _gatilhoFaq.value++;
    } else if (key == _contatoKey) {
      _gatilhoContato.value++;
    }
  }

  void _navegarParaLogin() {
    debugPrint('[TelaInicial] Navegando para a tela de login (/login)');
    Navigator.of(context).pushNamed('/login');
  }

  String _formatarValorReais(double valor) {
    final partes = valor.toStringAsFixed(2).split('.');
    return 'R\$ ${partes[0]},${partes[1]}';
  }

  Future<void> _iniciarAssinaturaPlano(_PlanoAssinatura plano) async {
    debugPrint(
      '[TelaInicial Planos] Plano selecionado: ${plano.id} (${plano.nome}) - '
      'Total: ${_formatarValorReais(plano.valorTotal)}',
    );

    if (!mounted) return;
    final emailPagadorController = TextEditingController(
      text: SessaoUsuario.emailUsuario.trim(),
    );
    bool carregandoCheckout = false;
    String? erroCheckout;

    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              Future<void> confirmarPagamento() async {
                if (carregandoCheckout) return;

                final emailInformado = emailPagadorController.text.trim();
                if (emailInformado.isNotEmpty &&
                    !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                        .hasMatch(emailInformado)) {
                  setDialogState(() {
                    erroCheckout = 'Informe um endereço de e-mail válido.';
                  });
                  return;
                }

                setDialogState(() {
                  carregandoCheckout = true;
                  erroCheckout = null;
                });

                try {
                  final resultado = await criarCheckoutMercadoPago(
                    planoId: plano.id,
                    titulo: 'Plano ${plano.nome} LicitHub',
                    valor: plano.valorTotal,
                    emailPagador:
                        emailInformado.isNotEmpty ? emailInformado : null,
                  );

                  final checkoutUrl =
                      resultado['checkoutUrl']?.toString().trim() ?? '';
                  final modoSimulado = resultado['modoSimulado'] == true;

                  if (!mounted) return;

                  if (checkoutUrl.isNotEmpty) {
                    if (dialogContext.mounted) {
                      Navigator.of(dialogContext).pop();
                    }
                    abrirUrlEmNovaAba(checkoutUrl);
                    ScaffoldMessenger.of(this.context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Checkout do Mercado Pago aberto em uma nova aba para o Plano ${plano.nome}.',
                        ),
                        backgroundColor: _corRoyal,
                        duration: const Duration(seconds: 4),
                      ),
                    );
                    return;
                  }

                  if (modoSimulado) {
                    if (dialogContext.mounted) {
                      Navigator.of(dialogContext).pop();
                    }
                    ScaffoldMessenger.of(this.context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Assinatura do Plano ${plano.nome} ativada em modo demonstração! Faça login para acessar o painel.',
                        ),
                        backgroundColor: _corVerdeAtivo,
                        duration: const Duration(seconds: 4),
                      ),
                    );
                    _navegarParaLogin();
                    return;
                  }

                  setDialogState(() {
                    carregandoCheckout = false;
                    erroCheckout =
                        'Não recebemos a URL de pagamento do Mercado Pago. Tente novamente.';
                  });
                } catch (e) {
                  if (!dialogContext.mounted) return;
                  final msg = e.toString().replaceFirst('Exception: ', '');
                  setDialogState(() {
                    carregandoCheckout = false;
                    erroCheckout = msg.isNotEmpty
                        ? msg
                        : 'Não foi possível conectar ao servidor de pagamentos.';
                  });
                }
              }

              return AlertDialog(
                backgroundColor: Colors.white,
                surfaceTintColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: _corBordaSuave, width: 1),
                ),
                titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
                contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                title: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.workspace_premium_outlined,
                        color: _corRoyal,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Plano ${plano.nome}',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: _corTituloEscuro,
                            ),
                          ),
                          Text(
                            'Periodicidade: ${plano.periodicidade}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: _corTextoCorpo,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                content: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: _corGelo,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: _corBordaSuave, width: 1),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Resumo da assinatura',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: _corRoyal,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Valor mensal equivalente',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      color: _corTextoCorpo,
                                    ),
                                  ),
                                  Text(
                                    '${_formatarValorReais(plano.valorMensal)}/mês',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: _corTituloEscuro,
                                    ),
                                  ),
                                ],
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 10),
                                child: Divider(
                                  height: 1,
                                  color: _corBordaSuave,
                                ),
                              ),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Valor total',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: _corTituloEscuro,
                                    ),
                                  ),
                                  Text(
                                    _formatarValorReais(plano.valorTotal),
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: _corNavyProfundo,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                plano.descricaoCobranca,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: _corTextoCorpo.withValues(alpha: 0.85),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'E-mail para o recibo (opcional)',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _corTituloEscuro,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: emailPagadorController,
                          enabled: !carregandoCheckout,
                          keyboardType: TextInputType.emailAddress,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: _corTituloEscuro,
                          ),
                          decoration: InputDecoration(
                            hintText: 'voce@empresa.com.br',
                            hintStyle: TextStyle(
                              fontSize: 13,
                              color: _corTextoCorpo.withValues(alpha: 0.55),
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                color: _corBordaSuave,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                color: _corAzulHover,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: const Color(0xFFDBEAFE),
                            ),
                          ),
                          child: const Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.verified_user_outlined,
                                size: 18,
                                color: _corRoyal,
                              ),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Pagamento seguro via Mercado Pago (Pix, Cartão de Crédito ou Boleto)',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: _corTituloEscuro,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (erroCheckout != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFFFECACA),
                              ),
                            ),
                            child: Text(
                              erroCheckout!,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFFB91C1C),
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: carregandoCheckout
                        ? null
                        : () => Navigator.of(dialogContext).pop(),
                    style: TextButton.styleFrom(
                      foregroundColor: _corTextoCorpo,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                    child: const Text(
                      'Fechar',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: carregandoCheckout ? null : confirmarPagamento,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _corRoyal,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: carregandoCheckout
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Confirmar e ir para pagamento',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      emailPagadorController.dispose();
    }
  }

  void _enviarMensagemContato() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      if (!_validarContatoAoDigitar) {
        setState(() => _validarContatoAoDigitar = true);
      }
      return;
    }

    final payloadSimulado = <String, dynamic>{
      'nomeCompleto': _nomeController.text.trim(),
      'email': _emailContatoController.text.trim(),
      'assunto': _assuntoController.text.trim(),
      'mensagem': _mensagemController.text.trim(),
      'enviadoEm': DateTime.now().toIso8601String(),
      'origem': 'LandingPage/Contato',
    };

    final jsonLog = const JsonEncoder.withIndent('  ').convert(payloadSimulado);
    debugPrint('[TelaInicial Contato] Formulário submetido (JSON):\n$jsonLog');

    _nomeController.clear();
    _emailContatoController.clear();
    _assuntoController.clear();
    _mensagemController.clear();
    _formKey.currentState?.reset();
    if (_validarContatoAoDigitar) {
      setState(() => _validarContatoAoDigitar = false);
    }
    FocusScope.of(context).unfocus();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Mensagem enviada com sucesso! Entraremos em contato em breve.',
        ),
        backgroundColor: _corRoyal,
        duration: Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      floatingActionButton: IgnorePointer(
        ignoring: !_mostrarVoltarTopo,
        child: AnimatedSlide(
          offset: _mostrarVoltarTopo ? Offset.zero : const Offset(0, 0.4),
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          child: AnimatedOpacity(
            opacity: _mostrarVoltarTopo ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 240),
            child: Tooltip(
              message: 'Voltar ao topo',
              child: FloatingActionButton.small(
                heroTag: 'btn_voltar_topo_home',
                onPressed: () => _rolarParaSecao(_inicioKey, idNav: 'inicio'),
                backgroundColor: _corNavyProfundo,
                foregroundColor: Colors.white,
                elevation: 4,
                shape: const CircleBorder(),
                child: const Icon(Icons.keyboard_arrow_up_rounded, size: 22),
              ),
            ),
          ),
        ),
      ),
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          // 1. Navbar superior fixa (transparente sobre o diagonal no topo, branca ao rolar)
          SliverPersistentHeader(
            pinned: true,
            delegate: _NavbarSliverDelegate(
              altura: _alturaNavbar,
              child: _buildNavbar(context),
            ),
          ),

          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 2. Fundo Diagonal Curvo + Hero 2 Colunas
                Container(
                  key: _inicioKey,
                  child: _buildHeroComNavbar(context),
                ),

                // 3. Seção "Tudo o que você precisa em um só lugar" (Funcionalidades)
                Container(
                  key: _funcionalidadesKey,
                  child: _buildFuncionalidadesSection(context),
                ),

                // 4. Faixa Banner de Métricas em Azul-Marinho
                _buildBannerMetricasSection(context),

                // 5. Seção "Como funciona?" (3 passos)
                Container(
                  key: _comoFuncionaKey,
                  child: _buildComoFuncionaSection(context),
                ),

                // 5.5. Seção "Planos e Preços" (Matriz Comparativa Escura)
                Container(
                  key: _planosKey,
                  child: _buildPlanosSection(context),
                ),

                // 6. Seção Institucional "Sobre nós"
                Container(
                  key: _sobreNosKey,
                  child: _buildSobreNosSection(context),
                ),

                // 7. Seção "Perguntas frequentes" (FAQ)
                Container(
                  key: _faqKey,
                  child: _buildFaqSection(context),
                ),

                // 8. Seção "Contato"
                Container(
                  key: _contatoKey,
                  child: _buildContatoSection(context),
                ),

                // 9. Rodapé Institucional (#061B49)
                _buildFooter(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // 1 & 2. FUNDO DIAGONAL + NAVBAR TRANSPARENTE + HERO 2 COLUNAS
  // ==========================================================================
  Widget _buildHeroComNavbar(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _FundoHeroDiagonalPainter(),
            ),
          ),
        ),
        _buildHeroConteudo(context),
      ],
    );
  }

  Widget _buildNavbar(BuildContext context) {
    return Stack(
      children: [
        if (!_navbarRolada)
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _FundoNavbarDiagonalPainter(),
              ),
            ),
          ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          height: _alturaNavbar,
          decoration: BoxDecoration(
            color: _navbarRolada
                ? Colors.white.withValues(alpha: 0.96)
                : Colors.transparent,
            border: Border(
              bottom: BorderSide(
                color: _navbarRolada ? _corBordaSuave : Colors.transparent,
                width: 1,
              ),
            ),
            boxShadow: _navbarRolada
                ? [
                    BoxShadow(
                      color: _corTituloEscuro.withValues(alpha: 0.05),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1280),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final bool isDesktop = constraints.maxWidth >= 1060;
                  final bool mostrarCtaCompacto = constraints.maxWidth >= 560;

                  if (isDesktop) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Row(
                        children: [
                          // Esquerda: Logo oficial
                          InkWell(
                            onTap: () =>
                                _rolarParaSecao(_inicioKey, idNav: 'inicio'),
                            borderRadius: BorderRadius.circular(8),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(vertical: 4),
                              child: LogoLicitHub(
                                primaryColor: TemaApp.azulMarinho,
                                subtitleColor: TemaApp.azulMarinho,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),

                          // Centro: Links em pílula (com scaleDown para evitar overflow em fontes largas)
                          Expanded(
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.88),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: _corBordaSuave,
                                      width: 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _NavPillLink(
                                        label: 'Início',
                                        ativo: _navAtiva == 'inicio',
                                        onTap: () => _rolarParaSecao(
                                          _inicioKey,
                                          idNav: 'inicio',
                                        ),
                                      ),
                                      _NavPillLink(
                                        label: 'Funcionalidades',
                                        ativo: _navAtiva == 'funcionalidades',
                                        onTap: () => _rolarParaSecao(
                                          _funcionalidadesKey,
                                          idNav: 'funcionalidades',
                                        ),
                                      ),
                                      _NavPillLink(
                                        label: 'Como funciona',
                                        ativo: _navAtiva == 'como_funciona',
                                        onTap: () => _rolarParaSecao(
                                          _comoFuncionaKey,
                                          idNav: 'como_funciona',
                                        ),
                                      ),
                                      _NavPillLink(
                                        label: 'Planos',
                                        ativo: _navAtiva == 'planos',
                                        onTap: () => _rolarParaSecao(
                                          _planosKey,
                                          idNav: 'planos',
                                        ),
                                      ),
                                      _NavPillLink(
                                        label: 'Sobre',
                                        ativo: _navAtiva == 'sobre',
                                        onTap: () => _rolarParaSecao(
                                          _sobreNosKey,
                                          idNav: 'sobre',
                                        ),
                                      ),
                                      _NavPillLink(
                                        label: 'Contato',
                                        ativo: _navAtiva == 'contato',
                                        onTap: () => _rolarParaSecao(
                                          _contatoKey,
                                          idNav: 'contato',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),

                          // Direita: Botão Entrar (pílula com borda + ícone usuário) + Começar agora ->
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              OutlinedButton(
                                onPressed: _navegarParaLogin,
                                style: OutlinedButton.styleFrom(
                                  backgroundColor:
                                      Colors.white.withValues(alpha: 0.96),
                                  foregroundColor: _corTituloEscuro,
                                  side: const BorderSide(
                                    color: _corBordaMedia,
                                    width: 1,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 13,
                                  ),
                                  shape: const StadiumBorder(),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.person_outline_rounded,
                                      size: 16,
                                      color: _corTituloEscuro,
                                    ),
                                    SizedBox(width: 6),
                                    Text(
                                      'Entrar',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: _corTituloEscuro,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              ElevatedButton(
                                onPressed: _navegarParaLogin,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _corRoyal,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 13,
                                  ),
                                  shape: StadiumBorder(
                                    side: BorderSide(
                                      color:
                                          Colors.white.withValues(alpha: 0.28),
                                      width: 1,
                                    ),
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Começar agora',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                      ),
                                    ),
                                    SizedBox(width: 6),
                                    Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 15,
                                      color: Colors.white,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }

                  // Layout responsivo Tablet / Mobile
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: InkWell(
                            onTap: () =>
                                _rolarParaSecao(_inicioKey, idNav: 'inicio'),
                            borderRadius: BorderRadius.circular(6),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(vertical: 4),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: LogoLicitHub(
                                  primaryColor: TemaApp.azulMarinho,
                                  subtitleColor: TemaApp.azulMarinho,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            OutlinedButton(
                              onPressed: _navegarParaLogin,
                              style: OutlinedButton.styleFrom(
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.96),
                                foregroundColor: _corTituloEscuro,
                                side: const BorderSide(
                                  color: _corBordaMedia,
                                  width: 1,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 13,
                                  vertical: 10,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: const StadiumBorder(),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.person_outline_rounded,
                                    size: 15,
                                    color: _corTituloEscuro,
                                  ),
                                  SizedBox(width: 5),
                                  Text(
                                    'Entrar',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: _corTituloEscuro,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (mostrarCtaCompacto) ...[
                              const SizedBox(width: 8),
                              ElevatedButton(
                                onPressed: _navegarParaLogin,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _corRoyal,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  shape: const StadiumBorder(),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Começar agora',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                      ),
                                    ),
                                    SizedBox(width: 5),
                                    Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 14,
                                      color: Colors.white,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(width: 4),
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.94),
                                shape: BoxShape.circle,
                                border: Border.all(color: _corBordaSuave),
                              ),
                              child: PopupMenuButton<String>(
                                color: Colors.white,
                                surfaceTintColor: Colors.transparent,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: const BorderSide(color: _corBordaSuave),
                                ),
                                icon: const Icon(
                                  Icons.menu_rounded,
                                  color: _corTituloEscuro,
                                  size: 20,
                                ),
                                onSelected: (value) {
                                  if (value == 'inicio') {
                                    _rolarParaSecao(_inicioKey, idNav: 'inicio');
                                  } else if (value == 'funcionalidades') {
                                    _rolarParaSecao(
                                      _funcionalidadesKey,
                                      idNav: 'funcionalidades',
                                    );
                                  } else if (value == 'como_funciona') {
                                    _rolarParaSecao(
                                      _comoFuncionaKey,
                                      idNav: 'como_funciona',
                                    );
                                  } else if (value == 'planos') {
                                    _rolarParaSecao(
                                      _planosKey,
                                      idNav: 'planos',
                                    );
                                  } else if (value == 'sobre') {
                                    _rolarParaSecao(
                                      _sobreNosKey,
                                      idNav: 'sobre',
                                    );
                                  } else if (value == 'contato') {
                                    _rolarParaSecao(
                                      _contatoKey,
                                      idNav: 'contato',
                                    );
                                  }
                                },
                                itemBuilder: (context) => const [
                                  PopupMenuItem(
                                    value: 'inicio',
                                    child: Text('Início'),
                                  ),
                                  PopupMenuItem(
                                    value: 'funcionalidades',
                                    child: Text('Funcionalidades'),
                                  ),
                                  PopupMenuItem(
                                    value: 'como_funciona',
                                    child: Text('Como funciona'),
                                  ),
                                  PopupMenuItem(
                                    value: 'planos',
                                    child: Text('Planos'),
                                  ),
                                  PopupMenuItem(
                                    value: 'sobre',
                                    child: Text('Sobre'),
                                  ),
                                  PopupMenuItem(
                                    value: 'contato',
                                    child: Text('Contato'),
                                  ),
                                ],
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
          ),
        ),
      ],
    );
  }

  Widget _buildHeroConteudo(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1240),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final bool isDesktop = constraints.maxWidth >= 960;
            final bool isCompact = constraints.maxWidth < 600;

            final Widget colunaEsquerda = AnimacaoEntradaScroll(
              scrollController: _scrollController,
              gatilhoReanimar: _gatilhoInicio,
              duracao: const Duration(milliseconds: 680),
              deslocamento: const Offset(0, 0.04),
              escalaInicial: 0.99,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Badge superior em pílula branca
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: _corBordaMedia, width: 1),
                      boxShadow: [
                        BoxShadow(
                          color: _corTituloEscuro.withValues(alpha: 0.05),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: _corVerdeAtivo,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 9),
                        const Flexible(
                          child: Text(
                            'Integração oficial com o PNCP',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: _corTituloEscuro,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 26),

                  // Título principal em 3 linhas com Libre Baskerville
                  Text.rich(
                    TextSpan(
                      style: TextStyle(
                        fontFamily: TemaApp.fonteSerifada,
                        fontFamilyFallback: TemaApp.fallbackSerifada,
                        fontSize: isDesktop ? 46 : (isCompact ? 31 : 38),
                        fontWeight: FontWeight.w700,
                        height: 1.18,
                        letterSpacing: -0.6,
                      ),
                      children: const [
                        TextSpan(
                          text: 'Encontre as\nlicitações certas.\n',
                          style: TextStyle(color: _corTituloEscuro),
                        ),
                        TextSpan(
                          text: 'Antes da concorrência.',
                          style: TextStyle(color: _corRoyal),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  // Subtítulo em IBM Plex Sans
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 510),
                    child: Text(
                      'Acompanhe editais, analise oportunidades e receba alertas personalizados com a plataforma mais completa de licitações do Brasil.',
                      style: TextStyle(
                        fontFamily: TemaApp.fonteSemSerifa,
                        fontSize: isCompact ? 15 : 16,
                        fontWeight: FontWeight.w400,
                        color: _corTextoCorpo,
                        height: 1.65,
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),

                  // Linha de botões em pílula
                  Wrap(
                    spacing: 14,
                    runSpacing: 12,
                    children: [
                      ElevatedButton(
                        onPressed: _navegarParaLogin,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _corRoyal,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 26,
                            vertical: 17,
                          ),
                          shape: const StadiumBorder(),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Começar agora',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(width: 8),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 17,
                              color: Colors.white,
                            ),
                          ],
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () => _rolarParaSecao(
                          _comoFuncionaKey,
                          idNav: 'como_funciona',
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: _corTituloEscuro,
                          side: const BorderSide(
                            color: _corBordaMedia,
                            width: 1,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 22,
                            vertical: 17,
                          ),
                          shape: const StadiumBorder(),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.play_circle_outline_rounded,
                              size: 18,
                              color: _corRoyal,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Ver demonstração',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: _corTituloEscuro,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 36),

                  // Barra inferior de confiança (3 itens horizontais com ícones azuis)
                  Wrap(
                    spacing: 22,
                    runSpacing: 12,
                    children: [
                      _buildHeroConfiancaItem(
                        Icons.verified_user_outlined,
                        'Dados oficiais e confiáveis',
                      ),
                      _buildHeroConfiancaItem(
                        Icons.bolt_rounded,
                        'Atualização em tempo real',
                      ),
                      _buildHeroConfiancaItem(
                        Icons.public_rounded,
                        'Cobertura nacional',
                      ),
                    ],
                  ),
                ],
              ),
            );

            final Widget colunaDireita = AnimacaoEntradaScroll(
              scrollController: _scrollController,
              gatilhoReanimar: _gatilhoInicio,
              atraso: const Duration(milliseconds: 110),
              duracao: const Duration(milliseconds: 720),
              deslocamento: isDesktop
                  ? const Offset(0.04, 0)
                  : const Offset(0, 0.05),
              escalaInicial: 0.97,
              child: _MockupPainelLicitHub(
                aoClicarEdital: _navegarParaLogin,
              ),
            );

            return Padding(
              padding: EdgeInsets.fromLTRB(
                isCompact ? 20 : 28,
                isDesktop ? 56 : 38,
                isCompact ? 20 : 28,
                isDesktop ? 84 : 60,
              ),
              child: isDesktop
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(flex: 10, child: colunaEsquerda),
                        const SizedBox(width: 48),
                        Expanded(flex: 12, child: colunaDireita),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        colunaEsquerda,
                        const SizedBox(height: 40),
                        colunaDireita,
                      ],
                    ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeroConfiancaItem(IconData icone, String texto) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icone, size: 17, color: _corRoyal),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            texto,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: _corTextoCorpo,
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================================================
  // 3. SEÇÃO "TUDO O QUE VOCÊ PRECISA EM UM SÓ LUGAR" (FUNCIONALIDADES)
  // ==========================================================================
  Widget _buildFuncionalidadesSection(BuildContext context) {
    const cards = [
      (
        icone: Icons.search_rounded,
        titulo: 'Busca Inteligente',
        descricao:
            'Encontre editais em todo o Brasil por palavra-chave, órgão, objeto ou código PNCP em segundos.',
      ),
      (
        icone: Icons.tune_rounded,
        titulo: 'Filtros Avançados',
        descricao:
            'Refine por UF, modalidade, faixa de valor estimado, porte ME/EPP e data de abertura.',
      ),
      (
        icone: Icons.analytics_outlined,
        titulo: 'Análise Completa',
        descricao:
            'Visualize resumos objetivos, itens licitados e prazos críticos sem perder horas no juridiquês.',
      ),
      (
        icone: Icons.notifications_none_rounded,
        titulo: 'Alertas Personalizados',
        descricao:
            'Receba avisos automáticos assim que novas oportunidades aderentes ao seu CNAE forem publicadas.',
      ),
    ];

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 84, horizontal: 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1240),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final bool isDesktop = constraints.maxWidth >= 1060;
              final bool isTablet = constraints.maxWidth >= 640 && !isDesktop;

              final Widget colIntro = AnimacaoEntradaScroll(
                scrollController: _scrollController,
                gatilhoReanimar: _gatilhoFuncionalidades,
                deslocamento: const Offset(0, 0.08),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildTracoAzul(),
                    const SizedBox(height: 16),
                    Text(
                      'Tudo o que você precisa em um só lugar',
                      style: TextStyle(
                        fontFamily: TemaApp.fonteSerifada,
                        fontFamilyFallback: TemaApp.fallbackSerifada,
                        fontSize: isDesktop ? 28 : 30,
                        fontWeight: FontWeight.w700,
                        color: _corTituloEscuro,
                        height: 1.24,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Centralize prospecção, inteligência de editais e acompanhamento de disputas em um fluxo pensado para empresas que vencem licitações.',
                      style: TextStyle(
                        fontSize: 14.5,
                        color: _corTextoCorpo,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              );

              Widget cardFuncionalidade(int i) {
                final item = cards[i];
                return AnimacaoEntradaScroll(
                  scrollController: _scrollController,
                  gatilhoReanimar: _gatilhoFuncionalidades,
                  atraso: Duration(milliseconds: 70 * (i + 1)),
                  deslocamento: const Offset(0, 0.08),
                  escalaInicial: 0.98,
                  child: _HoverSurfaceCard(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: const BoxDecoration(
                            color: Color(0xFFEFF6FF),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            item.icone,
                            color: _corRoyal,
                            size: 22,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          item.titulo,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: _corTituloEscuro,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          item.descricao,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: _corTextoCorpo,
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              if (isDesktop) {
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 13, child: colIntro),
                      const SizedBox(width: 24),
                      for (int i = 0; i < cards.length; i++) ...[
                        Expanded(flex: 10, child: cardFuncionalidade(i)),
                        if (i < cards.length - 1) const SizedBox(width: 16),
                      ],
                    ],
                  ),
                );
              }

              final double larguraCard = isTablet
                  ? (constraints.maxWidth - 18) / 2
                  : constraints.maxWidth;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: colIntro,
                  ),
                  const SizedBox(height: 34),
                  Wrap(
                    spacing: 18,
                    runSpacing: 18,
                    children: [
                      for (int i = 0; i < cards.length; i++)
                        SizedBox(
                          width: larguraCard,
                          child: cardFuncionalidade(i),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  // ==========================================================================
  // 4. FAIXA BANNER DE MÉTRICAS EM AZUL-MARINHO (borderRadius: 16)
  // ==========================================================================
  Widget _buildBannerMetricasSection(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1240),
          child: AnimacaoEntradaScroll(
            scrollController: _scrollController,
            deslocamento: const Offset(0, 0.06),
            escalaInicial: 0.99,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 34),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: const LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    _corNavyProfundo,
                    _corRoyal,
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: _corNavyProfundo.withValues(alpha: 0.22),
                    blurRadius: 32,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final bool isDesktop = constraints.maxWidth >= 900;

                  final bloco1 = Row(
                    mainAxisSize:
                        isDesktop ? MainAxisSize.max : MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 58,
                        height: 58,
                        child: CustomPaint(
                          painter: _MapaBrasilPontosPainter(),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              '+1.5M',
                              style: TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                height: 1.05,
                                letterSpacing: -0.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Licitações analisadas',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.white.withValues(alpha: 0.82),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );

                  final bloco2 = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        '27',
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          height: 1.05,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Unidades da Federação',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.white.withValues(alpha: 0.82),
                        ),
                      ),
                    ],
                  );

                  final bloco3 = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Atualização em',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.white.withValues(alpha: 0.80),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 9,
                            height: 9,
                            decoration: const BoxDecoration(
                              color: Color(0xFF22C55E),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Flexible(
                            child: Text(
                              'Tempo Real',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                height: 1.1,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  );

                  final bloco4 = Row(
                    mainAxisSize:
                        isDesktop ? MainAxisSize.max : MainAxisSize.min,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.verified_user_outlined,
                          color: Colors.white,
                          size: 23,
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Flexible(
                        child: Text(
                          'Plataforma segura e 100% oficial',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  );

                  Widget divisoriaVertical() {
                    return Container(
                      width: 1,
                      height: 52,
                      margin: const EdgeInsets.symmetric(horizontal: 24),
                      color: Colors.white.withValues(alpha: 0.18),
                    );
                  }

                  if (isDesktop) {
                    return Row(
                      children: [
                        Expanded(flex: 12, child: bloco1),
                        divisoriaVertical(),
                        Expanded(flex: 8, child: bloco2),
                        divisoriaVertical(),
                        Expanded(flex: 10, child: bloco3),
                        divisoriaVertical(),
                        Expanded(flex: 12, child: bloco4),
                      ],
                    );
                  }

                  final double larguraItem = constraints.maxWidth >= 560
                      ? (constraints.maxWidth - 28) / 2
                      : constraints.maxWidth;

                  return Wrap(
                    spacing: 28,
                    runSpacing: 26,
                    children: [
                      SizedBox(width: larguraItem, child: bloco1),
                      SizedBox(width: larguraItem, child: bloco2),
                      SizedBox(width: larguraItem, child: bloco3),
                      SizedBox(width: larguraItem, child: bloco4),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================================================
  // 5. SEÇÃO "COMO FUNCIONA?" (3 CARDS CONECTADOS + PRÉ-VISUALIZAÇÕES NATIVAS)
  // ==========================================================================
  Widget _buildComoFuncionaSection(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 88, horizontal: 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1240),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimacaoEntradaScroll(
                scrollController: _scrollController,
                gatilhoReanimar: _gatilhoComoFunciona,
                deslocamento: const Offset(0, 0.08),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildTracoAzul(),
                    const SizedBox(height: 16),
                    LayoutBuilder(
                      builder: (context, c) {
                        final isCompact = c.maxWidth < 600;
                        return Text(
                          'Como funciona?',
                          style: TextStyle(
                            fontFamily: TemaApp.fonteSerifada,
                            fontFamilyFallback: TemaApp.fallbackSerifada,
                            fontSize: isCompact ? 30 : 38,
                            fontWeight: FontWeight.w700,
                            color: _corTituloEscuro,
                            height: 1.18,
                            letterSpacing: -0.4,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Em apenas 3 passos, comece a encontrar as melhores oportunidades.',
                      style: TextStyle(
                        fontSize: 15.5,
                        color: _corTextoCorpo,
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 44),
              LayoutBuilder(
                builder: (context, constraints) {
                  final bool isDesktop = constraints.maxWidth >= 960;

                  final card01 = AnimacaoEntradaScroll(
                    scrollController: _scrollController,
                    gatilhoReanimar: _gatilhoComoFunciona,
                    atraso: Duration.zero,
                    deslocamento: const Offset(0, 0.08),
                    escalaInicial: 0.98,
                    child: _buildPassoCard(
                      numero: '01',
                      icone: Icons.tune_rounded,
                      titulo: 'Configure seu perfil',
                      descricao:
                          'Defina estados de atuação, modalidades, CNAEs e faixas de valor ideais para o perfil comercial da sua empresa.',
                      preview: _buildPreviewPasso01(),
                    ),
                  );

                  final card02 = AnimacaoEntradaScroll(
                    scrollController: _scrollController,
                    gatilhoReanimar: _gatilhoComoFunciona,
                    atraso: const Duration(milliseconds: 95),
                    deslocamento: const Offset(0, 0.08),
                    escalaInicial: 0.98,
                    child: _buildPassoCard(
                      numero: '02',
                      icone: Icons.cloud_sync_outlined,
                      titulo: 'Sincronize e filtre o PNCP',
                      descricao:
                          'Receba contratações públicas atualizadas direto da base oficial e filtre apenas os editais com alta aderência.',
                      preview: _buildPreviewPasso02(),
                    ),
                  );

                  final card03 = AnimacaoEntradaScroll(
                    scrollController: _scrollController,
                    gatilhoReanimar: _gatilhoComoFunciona,
                    atraso: const Duration(milliseconds: 190),
                    deslocamento: const Offset(0, 0.08),
                    escalaInicial: 0.98,
                    child: _buildPassoCard(
                      numero: '03',
                      icone: Icons.view_kanban_outlined,
                      titulo: 'Gerencie no Funil e Certidões',
                      descricao:
                          'Acompanhe cada disputa no Kanban, controle prazos críticos e mantenha suas certidões negativas sempre em dia.',
                      preview: _buildPreviewPasso03(
                        compacto: !isDesktop && constraints.maxWidth < 360,
                      ),
                    ),
                  );

                  if (isDesktop) {
                    return IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: card01),
                          const _ConectorPontilhadoHorizontal(),
                          Expanded(child: card02),
                          const _ConectorPontilhadoHorizontal(),
                          Expanded(child: card03),
                        ],
                      ),
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      card01,
                      const SizedBox(height: 18),
                      card02,
                      const SizedBox(height: 18),
                      card03,
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPassoCard({
    required String numero,
    required IconData icone,
    required String titulo,
    required String descricao,
    required Widget preview,
  }) {
    return _HoverSurfaceCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: _corRoyal,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      numero,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icone, color: _corRoyal, size: 19),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                titulo,
                style: const TextStyle(
                  fontSize: 17.5,
                  fontWeight: FontWeight.w700,
                  color: _corTituloEscuro,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                descricao,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: _corTextoCorpo,
                  height: 1.55,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          preview,
        ],
      ),
    );
  }

  Widget _buildPreviewPasso01() {
    const opcoes = ['SP', 'MG', 'TI & Nuvem', 'ME/EPP'];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: _corGelo,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _corBordaSuave, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final chip in opcoes)
                InkWell(
                  onTap: () {
                    setState(() {
                      if (_chipsPerfilSelecionados.contains(chip)) {
                        _chipsPerfilSelecionados.remove(chip);
                      } else {
                        _chipsPerfilSelecionados.add(chip);
                      }
                    });
                  },
                  borderRadius: BorderRadius.circular(7),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _chipsPerfilSelecionados.contains(chip)
                          ? const Color(0xFFEFF6FF)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(
                        color: _chipsPerfilSelecionados.contains(chip)
                            ? const Color(0xFF93C5FD)
                            : _corBordaSuave,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_chipsPerfilSelecionados.contains(chip)) ...[
                          const Icon(
                            Icons.check_rounded,
                            size: 12,
                            color: Color(0xFF1D4ED8),
                          ),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          chip,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _chipsPerfilSelecionados.contains(chip)
                                ? const Color(0xFF1D4ED8)
                                : _corTextoCorpo,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              InkWell(
                onTap: _navegarParaLogin,
                borderRadius: BorderRadius.circular(7),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(color: _corBordaMedia, width: 1),
                  ),
                  child: const Text(
                    '+ Adicionar',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _corTextoCorpo,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          const Divider(height: 1, color: _corBordaSuave),
          const SizedBox(height: 9),
          Text(
            'Segmento: Tecnologia da Informação • Filtro Ativo',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
              color: _corTextoCorpo.withValues(alpha: 0.78),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewPasso02() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: _corGelo,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _corBordaSuave, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, size: 6, color: _corVerdeAtivo),
                    SizedBox(width: 5),
                    Text(
                      'Sincronizado PNCP',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: _corVerdeAtivo,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'Atualizado agora',
                style: TextStyle(
                  fontSize: 10.5,
                  color: _corTextoCorpo.withValues(alpha: 0.72),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    height: 7,
                    color: const Color(0xFFE2E8F0),
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: 0.96,
                      child: Container(
                        decoration: BoxDecoration(
                          color: _corAzulHover,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                '96% aderência',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: _corTituloEscuro,
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          const Text(
            'PE 048/2026 — Prefeitura de Santos/SP • R\$ 890.000',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: _corTextoCorpo,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewPasso03({required bool compacto}) {
    Widget miniKanbanColuna(String titulo) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _corBordaSuave, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: _corTituloEscuro,
                ),
              ),
              const SizedBox(height: 7),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: _corGelo,
                  borderRadius: BorderRadius.circular(6),
                  border: const Border(
                    left: BorderSide(color: _corAzulHover, width: 2.5),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 4,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 4),
                    FractionallySizedBox(
                      widthFactor: 0.72,
                      child: Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE2E8F0),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final colunasKanban = Row(
      children: [
        miniKanbanColuna('Em Análise'),
        const SizedBox(width: 8),
        miniKanbanColuna('Proposta'),
      ],
    );

    final badgesStatus = Column(
      crossAxisAlignment:
          compacto ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0xFFDCFCE7),
            borderRadius: BorderRadius.circular(7),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.check_rounded,
                size: 12,
                color: _corVerdeAtivo,
              ),
              SizedBox(width: 4),
              Text(
                'CND Válida',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: _corVerdeAtivo,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 7),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: _corBordaSuave, width: 1),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.calendar_today_outlined,
                size: 11,
                color: _corTextoCorpo,
              ),
              SizedBox(width: 4),
              Text(
                'Sessão em 3 dias',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: _corTextoCorpo,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: _corGelo,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _corBordaSuave, width: 1),
      ),
      child: compacto
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                colunasKanban,
                const SizedBox(height: 10),
                badgesStatus,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: colunasKanban),
                const SizedBox(width: 10),
                badgesStatus,
              ],
            ),
    );
  }

  // ==========================================================================
  // 5.5. SEÇÃO "PLANOS E PREÇOS" (MATRIZ COMPARATIVA EM SEÇÃO ESCURA)
  // ==========================================================================
  static const List<_PlanoAssinatura> _planosDisponiveis = [
    _PlanoAssinatura(
      id: 'mensal',
      nome: 'Mensal',
      periodicidade: 'Mensal',
      valorMensal: 149.90,
      valorTotal: 149.90,
      descricaoCobranca: 'Cobrado mensalmente • Sem fidelidade',
      precoExibicao: 'R\$ 149,90',
      sufixoPreco: '/mês',
      badgeTexto: 'Plano flexível',
      badgeFundo: Color(0xFF0E295E),
      badgeBorda: Color(0xFF334155),
      badgeTextoCor: Color(0xFFCBD5E1),
    ),
    _PlanoAssinatura(
      id: 'trimestral',
      nome: 'Trimestral',
      periodicidade: 'Trimestral',
      valorMensal: 129.90,
      valorTotal: 389.70,
      descricaoCobranca: 'ou R\$ 389,70 no trimestre',
      precoExibicao: '3x R\$ 129,90',
      badgeTexto: 'ECONOMIZE 13%',
      badgeFundo: Color(0xFF16A34A),
      badgeBorda: Color(0xFF16A34A),
      badgeTextoCor: Colors.white,
    ),
    _PlanoAssinatura(
      id: 'semestral',
      nome: 'Semestral',
      periodicidade: 'Semestral',
      valorMensal: 109.90,
      valorTotal: 659.40,
      descricaoCobranca: 'ou R\$ 659,40 no semestre',
      precoExibicao: '6x R\$ 109,90',
      badgeTexto: 'MAIS VANTAJOSO • 27% OFF',
      badgeFundo: Color(0xFF1E3A8A),
      badgeBorda: Color(0xFF3B82F6),
      badgeTextoCor: Colors.white,
      destaque: true,
    ),
  ];

  static const List<String> _recursosPlanos = [
    'Robô de lances avançado e acompanhamento automático de disputas',
    'Busca em tempo real nas 27 UFs integrada ao PNCP',
    'Resumos objetivos de editais sem juridiquês',
    'Funil Kanban ilimitado para gestão de múltiplas licitações',
    'Cofre de certidões com alerta de validade e conformidade LGPD',
    'Filtros avançados por CNAE, porte ME/EPP e faixa de valor',
    'Alertas personalizados de novas oportunidades em tempo real',
    'Checklist inteligente de habilitação e suporte técnico dedicado',
  ];

  Widget _buildPlanosSection(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF061B49),
            Color(0xFF081736),
          ],
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: 92, horizontal: 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final bool isDesktop = constraints.maxWidth >= 960;

              if (isDesktop) {
                return AnimacaoEntradaScroll(
                  scrollController: _scrollController,
                  gatilhoReanimar: _gatilhoPlanos,
                  deslocamento: const Offset(0, 0.06),
                  escalaInicial: 0.99,
                  child: _buildMatrizPlanosDesktop(),
                );
              }

              return _buildPlanosMobile();
            },
          ),
        ),
      ),
    );
  }

  Widget _buildMatrizPlanosDesktop() {
    final planoMensal = _planosDisponiveis[0];
    final planoTrimestral = _planosDisponiveis[1];
    final planoSemestral = _planosDisponiveis[2];

    return Stack(
      children: [
        // Fundo elevado contínuo da 4ª coluna (Semestral) do topo até a última linha
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                const Spacer(flex: 8),
                Expanded(
                  flex: 2,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xFF0E295E),
                          Color(0xFF091C42),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF2563EB).withValues(alpha: 0.20),
                          blurRadius: 28,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Conteúdo principal: Cabeçalho alinhado (4:2:2:2) + 7 linhas de recursos
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Cabeçalho da matriz
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // Coluna 1 (flex: 4) — Título + subtítulo
                  Expanded(
                    flex: 4,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 24, bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Escolha o Plano\nque mais combina\ncom você:',
                            style: TextStyle(
                              fontFamily: TemaApp.fonteSerifada,
                              fontFamilyFallback: TemaApp.fallbackSerifada,
                              fontSize: 34,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              height: 1.2,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 14),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 360),
                            child: const Text(
                              'Comece hoje e conecte sua empresa às oportunidades do PNCP.',
                              style: TextStyle(
                                fontFamily: TemaApp.fonteSemSerifa,
                                fontSize: 14.5,
                                color: Color(0xFFCBD5E1),
                                height: 1.55,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Coluna 2 (flex: 2) — Plano Mensal
                  Expanded(
                    flex: 2,
                    child: _buildCabecalhoPlanoDesktop(planoMensal),
                  ),

                  // Coluna 3 (flex: 2) — Plano Trimestral
                  Expanded(
                    flex: 2,
                    child: _buildCabecalhoPlanoDesktop(planoTrimestral),
                  ),

                  // Coluna 4 (flex: 2) — Plano Semestral (destacado)
                  Expanded(
                    flex: 2,
                    child: _buildCabecalhoPlanoDesktop(planoSemestral),
                  ),
                ],
              ),
            ),

            // 8 Linhas horizontais de recursos (100% incluídos em todos os 3 planos)
            for (int i = 0; i < _recursosPlanos.length; i++) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF0B2149).withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 16),
                        child: Text(
                          _recursosPlanos[i],
                          style: const TextStyle(
                            fontFamily: TemaApp.fonteSemSerifa,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: Colors.white,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Center(child: _buildCheckRecursoIncluido()),
                    ),
                    Expanded(
                      flex: 2,
                      child: Center(child: _buildCheckRecursoIncluido()),
                    ),
                    Expanded(
                      flex: 2,
                      child: Center(child: _buildCheckRecursoIncluido()),
                    ),
                  ],
                ),
              ),
              if (i < _recursosPlanos.length - 1) const SizedBox(height: 8),
            ],
            const SizedBox(height: 18),
          ],
        ),

        // Borda contínua 1.5px #2563EB sobreposta na 4ª coluna (sem bloquear cliques)
        Positioned.fill(
          child: IgnorePointer(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  const Spacer(flex: 8),
                  Expanded(
                    flex: 2,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0xFF2563EB),
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBadgePlano(_PlanoAssinatura plano) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: plano.badgeFundo,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: plano.badgeBorda,
            width: 1,
          ),
        ),
        child: Text(
          plano.badgeTexto,
          style: TextStyle(
            fontFamily: TemaApp.fonteSemSerifa,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
            color: plano.badgeTextoCor,
          ),
        ),
      ),
    );
  }

  Widget _buildCabecalhoPlanoDesktop(_PlanoAssinatura plano) {
    final bool destaque = plano.destaque;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildBadgePlano(plano),
          const SizedBox(height: 12),
          Text(
            plano.nome,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: TemaApp.fonteSemSerifa,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  plano.precoExibicao,
                  style: const TextStyle(
                    fontFamily: TemaApp.fonteSemSerifa,
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: -0.4,
                  ),
                ),
                if (plano.sufixoPreco != null) ...[
                  const SizedBox(width: 2),
                  Text(
                    plano.sufixoPreco!,
                    style: const TextStyle(
                      fontFamily: TemaApp.fonteSemSerifa,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFFCBD5E1),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            plano.descricaoCobranca,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: TemaApp.fonteSemSerifa,
              fontSize: 12,
              color: Color(0xFF94A3B8),
              height: 1.35,
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: ElevatedButton(
              onPressed: () => _iniciarAssinaturaPlano(plano),
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    destaque ? const Color(0xFF2563EB) : const Color(0xFF0052CC),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Assinar agora',
                  style: TextStyle(
                    fontFamily: TemaApp.fonteSemSerifa,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCheckRecursoIncluido() {
    return Container(
      width: 24,
      height: 24,
      decoration: const BoxDecoration(
        color: Color(0xFF16A34A),
        shape: BoxShape.circle,
      ),
      child: const Icon(
        Icons.check,
        color: Colors.white,
        size: 15,
      ),
    );
  }

  Widget _buildPlanosMobile() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimacaoEntradaScroll(
          scrollController: _scrollController,
          gatilhoReanimar: _gatilhoPlanos,
          deslocamento: const Offset(0, 0.06),
          child: const Column(
            children: [
              Text(
                'Escolha o Plano\nque mais combina\ncom você:',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: TemaApp.fonteSerifada,
                  fontFamilyFallback: TemaApp.fallbackSerifada,
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  height: 1.2,
                  letterSpacing: -0.4,
                ),
              ),
              SizedBox(height: 12),
              Text(
                'Comece hoje e conecte sua empresa às oportunidades do PNCP.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: TemaApp.fonteSemSerifa,
                  fontSize: 14.5,
                  color: Color(0xFFCBD5E1),
                  height: 1.55,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 36),
        for (int p = 0; p < _planosDisponiveis.length; p++) ...[
          AnimacaoEntradaScroll(
            scrollController: _scrollController,
            gatilhoReanimar: _gatilhoPlanos,
            atraso: Duration(milliseconds: p * 85),
            deslocamento: const Offset(0, 0.06),
            escalaInicial: 0.99,
            child: _buildCardPlanoMobile(_planosDisponiveis[p]),
          ),
          if (p < _planosDisponiveis.length - 1) const SizedBox(height: 20),
        ],
      ],
    );
  }

  Widget _buildCardPlanoMobile(_PlanoAssinatura plano) {
    final bool destaque = plano.destaque;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: destaque ? null : const Color(0xFF0B2149),
        gradient: destaque
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF0E295E),
                  Color(0xFF091C42),
                ],
              )
            : null,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: destaque
              ? const Color(0xFF2563EB)
              : Colors.white.withValues(alpha: 0.10),
          width: destaque ? 1.5 : 1,
        ),
        boxShadow: destaque
            ? [
                BoxShadow(
                  color: const Color(0xFF2563EB).withValues(alpha: 0.18),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                plano.nome,
                style: const TextStyle(
                  fontFamily: TemaApp.fonteSemSerifa,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              _buildBadgePlano(plano),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                plano.precoExibicao,
                style: const TextStyle(
                  fontFamily: TemaApp.fonteSemSerifa,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  letterSpacing: -0.5,
                ),
              ),
              if (plano.sufixoPreco != null) ...[
                const SizedBox(width: 4),
                Text(
                  plano.sufixoPreco!,
                  style: const TextStyle(
                    fontFamily: TemaApp.fonteSemSerifa,
                    fontSize: 13.5,
                    color: Color(0xFFCBD5E1),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(
            plano.descricaoCobranca,
            style: const TextStyle(
              fontFamily: TemaApp.fonteSemSerifa,
              fontSize: 13,
              color: Color(0xFF94A3B8),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton(
              onPressed: () => _iniciarAssinaturaPlano(plano),
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    destaque ? const Color(0xFF2563EB) : const Color(0xFF0052CC),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text(
                'Assinar agora',
                style: TextStyle(
                  fontFamily: TemaApp.fonteSemSerifa,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Divider(
            height: 1,
            color: Colors.white.withValues(alpha: 0.12),
          ),
          const SizedBox(height: 18),
          for (int i = 0; i < _recursosPlanos.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildCheckRecursoIncluido(),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      _recursosPlanos[i],
                      style: const TextStyle(
                        fontFamily: TemaApp.fonteSemSerifa,
                        fontSize: 13.5,
                        color: Color(0xFFCBD5E1),
                        height: 1.4,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (i < _recursosPlanos.length - 1) const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }

  // ==========================================================================
  // 6. SEÇÃO "SOBRE O LICITHUB" (2 COLUNAS + CARD ESCURO ARQUITETURA GOVTECH)
  // ==========================================================================
  Widget _buildSobreNosSection(BuildContext context) {
    const destaques = [
      'Integração direta e oficial com o PNCP (Lei 14.133)',
      'Monitoramento em tempo real em todas as 27 UFs',
      'Centralização de documentos e controle automatizado de certidões',
    ];

    const arquiteturaItens = [
      (
        icone: Icons.storage_rounded,
        titulo: 'Monitoramento Nacional PNCP',
        descricao:
            'Captura e indexação em tempo real de editais em todas as 27 UFs diretamente da base oficial.',
        badge: 'Latência < 5 min • 100% Cobertura',
      ),
      (
        icone: Icons.auto_awesome_outlined,
        titulo: 'Análise Objetiva sem Juridiquês',
        descricao:
            'Extração inteligente de objetos, prazos, exigências e estimativas de valores em resumos práticos.',
        badge: 'NLP Avançado • Resumos em segundos',
      ),
      (
        icone: Icons.shield_outlined,
        titulo: 'Proteção LGPD Multi-tenant',
        descricao:
            'Segurança de nível empresarial, autenticação JWT, isolamento absoluto de dados e mascaramento de informações sensíveis.',
        badge: 'Criptografia AES-256 • LGPD Compliance',
      ),
    ];

    return Container(
      decoration: const BoxDecoration(
        color: _corGelo,
        border: Border(
          top: BorderSide(color: _corBordaSuave, width: 1),
          bottom: BorderSide(color: _corBordaSuave, width: 1),
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: 88, horizontal: 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1240),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final bool isDesktop = constraints.maxWidth >= 920;

              final Widget colunaEsquerda = AnimacaoEntradaScroll(
                scrollController: _scrollController,
                gatilhoReanimar: _gatilhoSobreNos,
                deslocamento: isDesktop
                    ? const Offset(-0.04, 0)
                    : const Offset(0, 0.06),
                escalaInicial: 0.99,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.workspace_premium_outlined,
                          size: 16,
                          color: _corRoyal,
                        ),
                        SizedBox(width: 7),
                        Text(
                          'SOBRE O LICITHUB',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                            color: _corRoyal,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Sobre o LicitHub',
                      style: TextStyle(
                        fontFamily: TemaApp.fonteSerifada,
                        fontFamilyFallback: TemaApp.fallbackSerifada,
                        fontSize: isDesktop ? 38 : 30,
                        fontWeight: FontWeight.w700,
                        color: _corTituloEscuro,
                        height: 1.18,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'A LicitHub é uma plataforma GovTech pioneira que transforma a participação em compras públicas no Brasil. Unimos inteligência de dados, monitoramento nacional e automação de certidões para que empresas de todos os portes disputem editais com máxima assertividade.',
                      style: TextStyle(
                        fontSize: 15,
                        color: _corTextoCorpo,
                        height: 1.68,
                      ),
                    ),
                    const SizedBox(height: 24),
                    for (int i = 0; i < destaques.length; i++) ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.check_circle_outline_rounded,
                              size: 18,
                              color: _corRoyal,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              destaques[i],
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w500,
                                color: _corTituloEscuro,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (i < destaques.length - 1) const SizedBox(height: 12),
                    ],
                    const SizedBox(height: 26),
                    InkWell(
                      onTap: () =>
                          _rolarParaSecao(_contatoKey, idNav: 'contato'),
                      borderRadius: BorderRadius.circular(8),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Conheça nossa trajetória',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: _corRoyal,
                              ),
                            ),
                            SizedBox(width: 6),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 17,
                              color: _corRoyal,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );

              final Widget colunaDireita = AnimacaoEntradaScroll(
                scrollController: _scrollController,
                gatilhoReanimar: _gatilhoSobreNos,
                atraso: const Duration(milliseconds: 110),
                deslocamento: isDesktop
                    ? const Offset(0.04, 0)
                    : const Offset(0, 0.06),
                escalaInicial: 0.98,
                child: Container(
                  padding: EdgeInsets.all(isDesktop ? 32 : 22),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF061B49),
                        Color(0xFF092154),
                        Color(0xFF041233),
                      ],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _corNavyProfundo.withValues(alpha: 0.24),
                        blurRadius: 34,
                        offset: const Offset(0, 14),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                        child: const Text(
                          'TECNOLOGIA & SEGURANÇA',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                            color: Color(0xFF93C5FD),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Arquitetura GovTech',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Infraestrutura robusta de ponta a ponta',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: Colors.white.withValues(alpha: 0.72),
                        ),
                      ),
                      const SizedBox(height: 24),
                      for (int i = 0; i < arquiteturaItens.length; i++) ...[
                        _buildLinhaArquiteturaGovTech(
                          icone: arquiteturaItens[i].icone,
                          titulo: arquiteturaItens[i].titulo,
                          descricao: arquiteturaItens[i].descricao,
                          badge: arquiteturaItens[i].badge,
                        ),
                        if (i < arquiteturaItens.length - 1)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: Divider(
                              height: 1,
                              color: Colors.white.withValues(alpha: 0.10),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              );

              if (isDesktop) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 10, child: colunaEsquerda),
                    const SizedBox(width: 52),
                    Expanded(flex: 12, child: colunaDireita),
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  colunaEsquerda,
                  const SizedBox(height: 36),
                  colunaDireita,
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildLinhaArquiteturaGovTech({
    required IconData icone,
    required String titulo,
    required String descricao,
    required String badge,
  }) {
    final Widget badgeWidget = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.12),
          width: 1,
        ),
      ),
      child: Text(
        badge,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: Colors.white.withValues(alpha: 0.85),
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, c) {
        final bool empilharBadge = c.maxWidth < 460;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: _corAzulHover.withValues(alpha: 0.22),
                shape: BoxShape.circle,
                border: Border.all(
                  color: const Color(0xFF60A5FA).withValues(alpha: 0.35),
                ),
              ),
              child: Icon(icone, size: 19, color: const Color(0xFF93C5FD)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (empilharBadge) ...[
                    Text(
                      titulo,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      descricao,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Colors.white.withValues(alpha: 0.72),
                        height: 1.48,
                      ),
                    ),
                    const SizedBox(height: 8),
                    badgeWidget,
                  ] else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                titulo,
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                descricao,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: Colors.white.withValues(alpha: 0.72),
                                  height: 1.48,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        badgeWidget,
                      ],
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  // ==========================================================================
  // 7. SEÇÃO "PERGUNTAS FREQUENTES" (2 COLUNAS ASSIMÉTRICAS + 4 ITENS FAQ)
  // ==========================================================================
  Widget _buildFaqSection(BuildContext context) {
    const perguntas = [
      (
        pergunta: 'Os editais vêm diretamente do PNCP?',
        resposta:
            'Sim. Nossa plataforma possui integração direta e automatizada com o Portal Nacional de Contratações Públicas (PNCP), garantindo que as licitações de todo o Brasil estejam disponíveis em tempo real na sua tela.',
      ),
      (
        pergunta:
            'A plataforma atende Microempresas (ME) e Empresas de Pequeno Porte (EPP)?',
        resposta:
            'Sim. O LicitHub foi desenvolvido pensando na rotina de pequenas e médias empresas, simplificando a análise de editais e permitindo filtrar oportunidades por estado, modalidade (Pregão, Dispensa, Concorrência) e faixa de valor.',
      ),
      (
        pergunta: 'Como funciona o controle de documentos e certidões?',
        resposta:
            'Na aba Documentos do painel, você armazena suas certidões (CNDs, contrato social e atestados) com data de validade. A plataforma destaca automaticamente quais estão válidas, vencendo em até 15 dias ou vencidas.',
      ),
      (
        pergunta: 'Os dados da minha empresa ficam protegidos (LGPD)?',
        resposta:
            'Sim. O acesso é protegido por autenticação JWT com isolamento de dados por empresa, além de recursos de privacidade para mascarar CNPJ e e-mail na interface quando necessário.',
      ),
    ];

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 88, horizontal: 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final bool isDesktop = constraints.maxWidth >= 900;

              final Widget colunaEsquerda = AnimacaoEntradaScroll(
                scrollController: _scrollController,
                gatilhoReanimar: _gatilhoFaq,
                deslocamento: const Offset(0, 0.08),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildTracoAzul(),
                    const SizedBox(height: 14),
                    const Text(
                      'DÚVIDAS FREQUENTES • FAQ',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: _corRoyal,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Perguntas frequentes',
                      style: TextStyle(
                        fontFamily: TemaApp.fonteSerifada,
                        fontFamilyFallback: TemaApp.fallbackSerifada,
                        fontSize: isDesktop ? 38 : 30,
                        fontWeight: FontWeight.w700,
                        color: _corTituloEscuro,
                        height: 1.16,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Tire suas principais dúvidas sobre como o LicitHub funciona na prática.',
                      style: TextStyle(
                        fontSize: 15,
                        color: _corTextoCorpo,
                        height: 1.58,
                      ),
                    ),
                    const SizedBox(height: 28),

                    // Card de suporte em azul claro
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFFDBEAFE),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFFDBEAFE),
                              ),
                            ),
                            child: const Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 18,
                              color: _corRoyal,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Ainda tem alguma dúvida?',
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: _corTituloEscuro,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                const Text(
                                  'Fale diretamente com um especialista e descubra como impulsionar o faturamento da sua empresa.',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: _corTextoCorpo,
                                    height: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                ElevatedButton(
                                  onPressed: () => _rolarParaSecao(
                                    _contatoKey,
                                    idNav: 'contato',
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _corRoyal,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 11,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'Falar com especialista',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                        ),
                                      ),
                                      SizedBox(width: 6),
                                      Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 15,
                                        color: Colors.white,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );

              final Widget colunaDireita = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (int i = 0; i < perguntas.length; i++) ...[
                    AnimacaoEntradaScroll(
                      scrollController: _scrollController,
                      gatilhoReanimar: _gatilhoFaq,
                      atraso: Duration(milliseconds: i * 65),
                      deslocamento: const Offset(0, 0.06),
                      escalaInicial: 0.99,
                      child: _buildFaqItem(
                        index: i,
                        pergunta: perguntas[i].pergunta,
                        resposta: perguntas[i].resposta,
                      ),
                    ),
                    if (i < perguntas.length - 1) const SizedBox(height: 12),
                  ],
                ],
              );

              if (isDesktop) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 9, child: colunaEsquerda),
                    const SizedBox(width: 56),
                    Expanded(flex: 12, child: colunaDireita),
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  colunaEsquerda,
                  const SizedBox(height: 36),
                  colunaDireita,
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildFaqItem({
    required int index,
    required String pergunta,
    required String resposta,
  }) {
    final bool aberto = _faqAbertoIndex == index;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: aberto
              ? _corAzulHover.withValues(alpha: 0.35)
              : _corBordaSuave,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: _corTituloEscuro.withValues(alpha: aberto ? 0.06 : 0.02),
            blurRadius: aberto ? 18 : 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: aberto ? _corAzulHover : Colors.transparent,
                width: 3.5,
              ),
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                setState(() {
                  _faqAbertoIndex = aberto ? null : index;
                });
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 20,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            pergunta,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: aberto
                                  ? _corTituloEscuro
                                  : const Color(0xFF1E293B),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        AnimatedRotation(
                          turns: aberto ? 0.5 : 0.0,
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          child: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: aberto ? _corAzulHover : _corTextoCorpo,
                            size: 22,
                          ),
                        ),
                      ],
                    ),
                    AnimatedCrossFade(
                      firstChild: const SizedBox.shrink(),
                      secondChild: Padding(
                        padding: const EdgeInsets.only(top: 12, right: 20),
                        child: Text(
                          resposta,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: _corTextoCorpo,
                            height: 1.62,
                          ),
                        ),
                      ),
                      crossFadeState: aberto
                          ? CrossFadeState.showSecond
                          : CrossFadeState.showFirst,
                      duration: const Duration(milliseconds: 220),
                      sizeCurve: Curves.easeOutCubic,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================================================
  // 8. SEÇÃO "CONTATO" (2 COLUNAS SOBRE #F8FAFC: GRADIENTE + CARD ELEVADO)
  // ==========================================================================
  Widget _buildContatoSection(BuildContext context) {
    Widget linhaInfoContato(IconData icone, String texto) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                icone,
                size: 17,
                color: const Color(0xFF93C5FD),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                texto,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withValues(alpha: 0.92),
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        color: _corGelo,
        border: Border(
          top: BorderSide(color: _corBordaSuave, width: 1),
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: 84, horizontal: 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final bool isDesktop = constraints.maxWidth >= 880;

              // Coluna Esquerda: Card em gradiente azul-marinho/royal
              final Widget colunaEsquerda = AnimacaoEntradaScroll(
                scrollController: _scrollController,
                gatilhoReanimar: _gatilhoContato,
                deslocamento: const Offset(0, 0.06),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          _corNavyProfundo,
                          Color(0xFF0A2A66),
                          _corRoyal,
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: _corNavyProfundo.withValues(alpha: 0.22),
                          blurRadius: 30,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: Stack(
                      children: [
                        const Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: _GradeCardContatoPainter(),
                            ),
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.all(isDesktop ? 36 : 26),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'ATENDIMENTO & PARCERIA',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.2,
                                      color: Color(0xFF93C5FD),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'Fale com nossa equipe',
                                    style: TextStyle(
                                      fontFamily: TemaApp.fonteSerifada,
                                      fontFamilyFallback:
                                          TemaApp.fallbackSerifada,
                                      fontSize: 28,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                      height: 1.2,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Estamos prontos para ajudar sua empresa a vencer mais licitações públicas com inteligência e tecnologia.',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color:
                                          Colors.white.withValues(alpha: 0.84),
                                      height: 1.58,
                                    ),
                                  ),
                                  const SizedBox(height: 28),
                                  linhaInfoContato(
                                    Icons.mail_outline_rounded,
                                    'contato@licithub.com.br',
                                  ),
                                  linhaInfoContato(
                                    Icons.location_on_outlined,
                                    'Santos - SP, Brasil',
                                  ),
                                  linhaInfoContato(
                                    Icons.verified_user_outlined,
                                    'Lei 14.133/2021 • Conformidade LGPD',
                                  ),
                                  linhaInfoContato(
                                    Icons.check_circle_outline_rounded,
                                    'Atendimento e suporte em todo o território nacional',
                                  ),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 16),
                                  Divider(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    height: 1,
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    'Segurança garantida por criptografia de ponta a ponta',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color:
                                          Colors.white.withValues(alpha: 0.68),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );

              // Coluna Direita: Card branco elevado "Envie uma mensagem"
              final Widget colunaDireita = AnimacaoEntradaScroll(
                scrollController: _scrollController,
                gatilhoReanimar: _gatilhoContato,
                atraso: const Duration(milliseconds: 110),
                deslocamento: const Offset(0, 0.05),
                escalaInicial: 0.99,
                child: Container(
                  padding: EdgeInsets.all(isDesktop ? 34 : 24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _corBordaSuave, width: 1),
                    boxShadow: [
                      BoxShadow(
                        color: _corTituloEscuro.withValues(alpha: 0.07),
                        blurRadius: 30,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Envie uma mensagem',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: _corTituloEscuro,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Builder(
                          builder: (context) {
                            final campoNome = _buildCampoContato(
                              label: 'Nome completo *',
                              hint: 'Seu nome completo',
                              controller: _nomeController,
                              validator: (valor) {
                                if (valor == null || valor.trim().isEmpty) {
                                  return 'Informe seu nome completo.';
                                }
                                return null;
                              },
                            );

                            final campoEmail = _buildCampoContato(
                              label: 'E-mail *',
                              hint: 'voce@empresa.com.br',
                              controller: _emailContatoController,
                              keyboardType: TextInputType.emailAddress,
                              validator: (valor) {
                                final texto = valor?.trim() ?? '';
                                if (texto.isEmpty) {
                                  return 'Informe seu e-mail.';
                                }
                                if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                    .hasMatch(texto)) {
                                  return 'Informe um endereço de e-mail válido.';
                                }
                                return null;
                              },
                            );

                            if (isDesktop || constraints.maxWidth >= 520) {
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: campoNome),
                                  const SizedBox(width: 14),
                                  Expanded(child: campoEmail),
                                ],
                              );
                            }

                            return Column(
                              children: [
                                campoNome,
                                const SizedBox(height: 16),
                                campoEmail,
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        _buildCampoContato(
                          label: 'Assunto *',
                          hint: 'Como podemos ajudar?',
                          controller: _assuntoController,
                          validator: (valor) {
                            if (valor == null || valor.trim().isEmpty) {
                              return 'Informe o assunto da mensagem.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        _buildCampoContato(
                          label: 'Mensagem *',
                          hint: 'Conte sobre sua empresa e necessidades...',
                          controller: _mensagemController,
                          maxLines: 4,
                          validator: (valor) {
                            if (valor == null || valor.trim().isEmpty) {
                              return 'Escreva sua mensagem.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 22),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: ElevatedButton(
                            onPressed: _enviarMensagemContato,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _corRoyal,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: Text(
                                    'Enviar mensagem',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                SizedBox(width: 8),
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 16,
                                  color: Colors.white,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );

              if (isDesktop) {
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 10, child: colunaEsquerda),
                      const SizedBox(width: 28),
                      Expanded(flex: 11, child: colunaDireita),
                    ],
                  ),
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  colunaEsquerda,
                  const SizedBox(height: 24),
                  colunaDireita,
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildCampoContato({
    required String label,
    required String hint,
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    FormFieldValidator<String>? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: _corTituloEscuro,
          ),
        ),
        const SizedBox(height: 7),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          validator: validator,
          autovalidateMode: _validarContatoAoDigitar
              ? AutovalidateMode.onUserInteraction
              : AutovalidateMode.disabled,
          style: const TextStyle(
            fontSize: 13.5,
            color: _corTituloEscuro,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
              fontSize: 13,
              color: _corTextoCorpo.withValues(alpha: 0.55),
            ),
            filled: true,
            fillColor: Colors.white,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 13,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: const BorderSide(color: _corBordaSuave, width: 1.0),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: const BorderSide(color: _corAzulHover, width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: const BorderSide(
                color: Color(0xFFDC2626),
                width: 1.1,
              ),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: const BorderSide(
                color: Color(0xFFDC2626),
                width: 1.5,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================================================
  // 9. RODAPÉ INSTITUCIONAL EM 4 COLUNAS (#061B49) + VOLTAR AO TOPO
  // ==========================================================================
  Widget _buildFooter() {
    Widget linkRodape(String texto, VoidCallback onTap) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(4),
          child: Text(
            texto,
            style: TextStyle(
              fontSize: 13,
              color: Colors.white.withValues(alpha: 0.76),
              height: 1.35,
            ),
          ),
        ),
      );
    }

    Widget socialIcon(IconData icone, VoidCallback onTap) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(
            icone,
            size: 15,
            color: Colors.white.withValues(alpha: 0.78),
          ),
        ),
      );
    }

    return AnimacaoEntradaScroll(
      scrollController: _scrollController,
      duracao: const Duration(milliseconds: 520),
      deslocamento: const Offset(0, 0.04),
      escalaInicial: 1.0,
      limiarVisibilidade: 0.98,
      child: Container(
        color: _corNavyProfundo,
        padding: const EdgeInsets.fromLTRB(28, 60, 28, 28),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final bool isDesktop = constraints.maxWidth >= 860;
                    final bool isTablet =
                        constraints.maxWidth >= 560 && !isDesktop;

                    final colMarca = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const LogoLicitHub(
                          primaryColor: Colors.white,
                          subtitleColor: Color(0xFFF1F5F9),
                        ),
                        const SizedBox(height: 16),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 270),
                          child: Text(
                            'Plataforma inteligente de recomendação e gestão de licitações públicas integrada ao PNCP.',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.white.withValues(alpha: 0.72),
                              height: 1.58,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            socialIcon(
                              Icons.public_rounded,
                              () => _rolarParaSecao(_inicioKey, idNav: 'inicio'),
                            ),
                            const SizedBox(width: 8),
                            socialIcon(
                              Icons.mail_outline_rounded,
                              () => _rolarParaSecao(
                                _contatoKey,
                                idNav: 'contato',
                              ),
                            ),
                            const SizedBox(width: 8),
                            socialIcon(
                              Icons.verified_user_outlined,
                              () => _rolarParaSecao(_sobreNosKey, idNav: 'sobre'),
                            ),
                          ],
                        ),
                      ],
                    );

                    final colNavegacao = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Navegação',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 14),
                        linkRodape(
                          'Início',
                          () => _rolarParaSecao(_inicioKey, idNav: 'inicio'),
                        ),
                        linkRodape(
                          'Funcionalidades',
                          () => _rolarParaSecao(
                            _funcionalidadesKey,
                            idNav: 'funcionalidades',
                          ),
                        ),
                        linkRodape(
                          'Como funciona',
                          () => _rolarParaSecao(
                            _comoFuncionaKey,
                            idNav: 'como_funciona',
                          ),
                        ),
                        linkRodape(
                          'Planos',
                          () => _rolarParaSecao(_planosKey, idNav: 'planos'),
                        ),
                        linkRodape(
                          'Sobre',
                          () => _rolarParaSecao(_sobreNosKey, idNav: 'sobre'),
                        ),
                        linkRodape(
                          'Contato',
                          () => _rolarParaSecao(_contatoKey, idNav: 'contato'),
                        ),
                      ],
                    );

                    final colSolucoes = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Soluções',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 14),
                        linkRodape('Busca de Editais', _navegarParaLogin),
                        linkRodape('Funil de Disputas', _navegarParaLogin),
                        linkRodape('Gestão de Documentos', _navegarParaLogin),
                        linkRodape('Alertas em Tempo Real', _navegarParaLogin),
                        linkRodape('API Integrada', _navegarParaLogin),
                      ],
                    );

                    final colAtendimento = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Atendimento',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 14),
                        linkRodape(
                          'contato@licithub.com.br',
                          () => _rolarParaSecao(_contatoKey, idNav: 'contato'),
                        ),
                        linkRodape(
                          'Santos - SP, Brasil',
                          () => _rolarParaSecao(_contatoKey, idNav: 'contato'),
                        ),
                        linkRodape(
                          'Central de Ajuda',
                          () => _rolarParaSecao(_faqKey),
                        ),
                        linkRodape(
                          'Suporte LGPD',
                          () => _rolarParaSecao(_contatoKey, idNav: 'contato'),
                        ),
                      ],
                    );

                    if (isDesktop) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 5, child: colMarca),
                          const SizedBox(width: 32),
                          Expanded(flex: 3, child: colNavegacao),
                          const SizedBox(width: 24),
                          Expanded(flex: 3, child: colSolucoes),
                          const SizedBox(width: 24),
                          Expanded(flex: 4, child: colAtendimento),
                        ],
                      );
                    }

                    if (isTablet) {
                      final double meiaLargura =
                          (constraints.maxWidth - 32) / 2;
                      return Wrap(
                        spacing: 32,
                        runSpacing: 32,
                        children: [
                          SizedBox(width: meiaLargura, child: colMarca),
                          SizedBox(width: meiaLargura, child: colNavegacao),
                          SizedBox(width: meiaLargura, child: colSolucoes),
                          SizedBox(width: meiaLargura, child: colAtendimento),
                        ],
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        colMarca,
                        const SizedBox(height: 28),
                        colNavegacao,
                        const SizedBox(height: 24),
                        colSolucoes,
                        const SizedBox(height: 24),
                        colAtendimento,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 40),
                Divider(
                  color: Colors.white.withValues(alpha: 0.14),
                  thickness: 1,
                  height: 1,
                ),
                const SizedBox(height: 20),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  runSpacing: 14,
                  children: [
                    Text(
                      '© 2026 LicitHub. Todos os direitos reservados.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Colors.white.withValues(alpha: 0.72),
                      ),
                    ),
                    Text(
                      'Lei 14.133/2021 • Portal Nacional de Contratações Públicas • Integrado ao PNCP',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.56),
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () =>
                          _rolarParaSecao(_inicioKey, idNav: 'inicio'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _corRoyal,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Voltar ao topo',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(width: 6),
                          Icon(
                            Icons.arrow_upward_rounded,
                            size: 14,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTracoAzul() {
    return Container(
      width: 32,
      height: 3,
      decoration: BoxDecoration(
        color: _corRoyal,
        borderRadius: BorderRadius.circular(999),
      ),
    );
  }
}

/// Modelo de plano de assinatura preparado para checkout via Mercado Pago.
class _PlanoAssinatura {
  final String id;
  final String nome;
  final String periodicidade;
  final double valorMensal;
  final double valorTotal;
  final String descricaoCobranca;
  final String precoExibicao;
  final String? sufixoPreco;
  final String badgeTexto;
  final Color badgeFundo;
  final Color badgeBorda;
  final Color badgeTextoCor;
  final bool destaque;

  const _PlanoAssinatura({
    required this.id,
    required this.nome,
    required this.periodicidade,
    required this.valorMensal,
    required this.valorTotal,
    required this.descricaoCobranca,
    required this.precoExibicao,
    this.sufixoPreco,
    required this.badgeTexto,
    required this.badgeFundo,
    required this.badgeBorda,
    required this.badgeTextoCor,
    this.destaque = false,
  });
}

/// Conector horizontal com linha pontilhada azul (#2563EB) e pontos nas extremidades.
class _ConectorPontilhadoHorizontal extends StatelessWidget {
  const _ConectorPontilhadoHorizontal();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 34,
      child: Center(
        child: SizedBox(
          width: 34,
          height: 24,
          child: CustomPaint(
            painter: _LinhaPontilhadaAzulPainter(),
          ),
        ),
      ),
    );
  }
}

class _LinhaPontilhadaAzulPainter extends CustomPainter {
  const _LinhaPontilhadaAzulPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double y = size.height / 2;

    final Paint dotPaint = Paint()
      ..color = const Color(0xFF2563EB).withValues(alpha: 0.45)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    const double passo = 6.0;
    for (double x = 5; x <= size.width - 5; x += passo) {
      canvas.drawCircle(Offset(x, y), 1.3, dotPaint);
    }

    // Ponto central/extremidade com halo suave em azul #2563EB
    final Paint halo = Paint()
      ..color = const Color(0xFF2563EB).withValues(alpha: 0.22);
    final Paint centro = Paint()..color = const Color(0xFF2563EB);
    canvas.drawCircle(Offset(size.width - 4, y), 6.5, halo);
    canvas.drawCircle(Offset(size.width - 4, y), 3.2, centro);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Grade geométrica sutil no canto superior direito do card de Contato em gradiente azul.
class _GradeCardContatoPainter extends CustomPainter {
  const _GradeCardContatoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1.0;

    const double passo = 34.0;
    for (double x = size.width * 0.48; x < size.width; x += passo) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
    }
    for (double y = 0; y < size.height * 0.72; y += passo) {
      canvas.drawLine(
        Offset(size.width * 0.48, y),
        Offset(size.width, y),
        linePaint,
      );
    }

    final Paint tilePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(size.width * 0.68, 28, passo, passo),
      tilePaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(size.width * 0.78, 96, passo, passo),
      tilePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ============================================================================
// CUSTOM PAINTERS & COMPONENTES INTERATIVOS DA LANDING PAGE
// ============================================================================

/// Delegate para manter a navbar fixa no topo durante toda a rolagem.
class _NavbarSliverDelegate extends SliverPersistentHeaderDelegate {
  final double altura;
  final Widget child;

  const _NavbarSliverDelegate({
    required this.altura,
    required this.child,
  });

  @override
  double get minExtent => altura;

  @override
  double get maxExtent => altura;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return SizedBox(height: altura, child: child);
  }

  @override
  bool shouldRebuild(covariant _NavbarSliverDelegate oldDelegate) {
    return oldDelegate.altura != altura || oldDelegate.child != child;
  }
}

/// Faixa superior contínua que conecta a navbar transparente ao fundo diagonal do Hero.
class _FundoNavbarDiagonalPainter extends CustomPainter {
  const _FundoNavbarDiagonalPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint fundoClaro = Paint()..color = const Color(0xFFF8FAFC);
    canvas.drawRect(Offset.zero & size, fundoClaro);

    final bool desktop = size.width >= 900;
    final Path diagonal = Path()
      ..moveTo(size.width * (desktop ? 0.63 : 0.50), 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width * (desktop ? 0.61 : 0.46), size.height)
      ..close();

    final Paint azulPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFF061B49),
          Color(0xFF0052CC),
        ],
      ).createShader(
        Rect.fromLTWH(size.width * 0.45, 0, size.width * 0.55, size.height * 6),
      );
    canvas.drawPath(diagonal, azulPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Fundo claro luminoso à esquerda com forma diagonal curva azul-marinho -> royal à direita.
class _FundoHeroDiagonalPainter extends CustomPainter {
  const _FundoHeroDiagonalPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Rect bounds = Offset.zero & size;

    // 1. Base luminosa #F8FAFC -> #FFFFFF
    final Paint fundoClaro = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFF8FAFC),
          Color(0xFFFFFFFF),
        ],
      ).createShader(bounds);
    canvas.drawRect(bounds, fundoClaro);

    // 2. Grade geométrica muito sutil na área clara
    final Paint gradePaint = Paint()
      ..color = const Color(0xFFE2E8F0).withValues(alpha: 0.35)
      ..strokeWidth = 0.8;
    const double passo = 56;
    for (double x = 0; x < size.width * 0.65; x += passo) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gradePaint);
    }
    for (double y = 0; y < size.height; y += passo) {
      canvas.drawLine(Offset(0, y), Offset(size.width * 0.65, y), gradePaint);
    }

    // 3. Forma diagonal curva azul-marinho (#061B49) -> azul royal (#0052CC) no canto superior direito
    final bool desktop = size.width >= 900;
    final Path diagonalPath = Path();

    if (desktop) {
      diagonalPath
        ..moveTo(size.width * 0.61, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, size.height * 0.90)
        ..quadraticBezierTo(
          size.width * 0.72,
          size.height * 0.95,
          size.width * 0.54,
          size.height * 0.64,
        )
        ..quadraticBezierTo(
          size.width * 0.44,
          size.height * 0.44,
          size.width * 0.61,
          0,
        )
        ..close();
    } else {
      diagonalPath
        ..moveTo(size.width * 0.46, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, size.height * 0.36)
        ..quadraticBezierTo(
          size.width * 0.74,
          size.height * 0.30,
          size.width * 0.46,
          0,
        )
        ..close();
    }

    final Paint diagonalPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFF061B49),
          Color(0xFF0052CC),
        ],
      ).createShader(
        Rect.fromLTWH(size.width * 0.45, 0, size.width * 0.55, size.height),
      );
    canvas.drawPath(diagonalPath, diagonalPaint);

    // 4. Halo sutil decorativo sobre o azul
    if (desktop) {
      final Paint brilhoArco = Paint()
        ..color = Colors.white.withValues(alpha: 0.06)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      canvas.drawCircle(
        Offset(size.width * 0.88, size.height * 0.22),
        size.width * 0.16,
        brilhoArco,
      );
      canvas.drawCircle(
        Offset(size.width * 0.88, size.height * 0.22),
        size.width * 0.24,
        brilhoArco,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Curva sparkline azul suave para o KPI "Volume no Funil".
class _SparklineAzulPainter extends CustomPainter {
  const _SparklineAzulPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final List<Offset> pontos = [
      Offset(0, size.height * 0.78),
      Offset(size.width * 0.18, size.height * 0.64),
      Offset(size.width * 0.36, size.height * 0.70),
      Offset(size.width * 0.56, size.height * 0.42),
      Offset(size.width * 0.76, size.height * 0.48),
      Offset(size.width, size.height * 0.14),
    ];

    final Path linha = Path()..moveTo(pontos.first.dx, pontos.first.dy);
    for (int i = 0; i < pontos.length - 1; i++) {
      final p0 = pontos[i];
      final p1 = pontos[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      linha.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    final Path area = Path.from(linha)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final Paint areaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFF60A5FA).withValues(alpha: 0.36),
          const Color(0xFF60A5FA).withValues(alpha: 0.0),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(area, areaPaint);

    final Paint strokePaint = Paint()
      ..color = const Color(0xFF60A5FA)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(linha, strokePaint);

    final Paint pontoFinal = Paint()..color = const Color(0xFF93C5FD);
    canvas.drawCircle(pontos.last, 3.0, pontoFinal);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Mapa estilizado do Brasil em pontos para o banner de métricas.
class _MapaBrasilPontosPainter extends CustomPainter {
  const _MapaBrasilPontosPainter();

  static const List<List<int>> _matriz = [
    [0, 0, 1, 1, 1, 0, 0, 0, 0],
    [0, 1, 1, 1, 1, 1, 1, 0, 0],
    [1, 1, 1, 1, 1, 1, 1, 1, 1],
    [1, 1, 1, 1, 1, 1, 1, 1, 1],
    [0, 1, 1, 1, 1, 1, 1, 1, 0],
    [0, 0, 1, 1, 1, 1, 1, 1, 0],
    [0, 0, 0, 1, 1, 1, 1, 0, 0],
    [0, 0, 0, 1, 1, 1, 0, 0, 0],
    [0, 0, 0, 0, 1, 0, 0, 0, 0],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final int linhas = _matriz.length;
    final int cols = _matriz.first.length;
    final double dx = size.width / (cols + 1);
    final double dy = size.height / (linhas + 1);

    final Paint dotBase = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..style = PaintingStyle.fill;
    final Paint dotDestaque = Paint()
      ..color = const Color(0xFF93C5FD)
      ..style = PaintingStyle.fill;

    for (int r = 0; r < linhas; r++) {
      for (int c = 0; c < cols; c++) {
        if (_matriz[r][c] == 1) {
          final bool destaque = (r == 5 && c == 6) || (r == 3 && c == 7);
          canvas.drawCircle(
            Offset((c + 1) * dx, (r + 1) * dy),
            destaque ? 2.5 : 1.9,
            destaque ? dotDestaque : dotBase,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Link em pílula na navbar com destaque ativo (#DBEAFE / #1D4ED8) e hover suave.
class _NavPillLink extends StatefulWidget {
  final String label;
  final bool ativo;
  final VoidCallback onTap;

  const _NavPillLink({
    required this.label,
    required this.ativo,
    required this.onTap,
  });

  @override
  State<_NavPillLink> createState() => _NavPillLinkState();
}

class _NavPillLinkState extends State<_NavPillLink> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final Color fundo = widget.ativo
        ? const Color(0xFFDBEAFE)
        : (_hovered ? const Color(0xFFF1F5F9) : Colors.transparent);
    final Color corTexto = widget.ativo
        ? const Color(0xFF1D4ED8)
        : (_hovered ? const Color(0xFF0052CC) : const Color(0xFF334155));

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 170),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: fundo,
          borderRadius: BorderRadius.circular(999),
        ),
        child: TextButton(
          onPressed: widget.onTap,
          style: TextButton.styleFrom(
            foregroundColor: corTexto,
            overlayColor: Colors.transparent,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: const StadiumBorder(),
          ),
          child: Text(
            widget.label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: widget.ativo ? FontWeight.w700 : FontWeight.w500,
              color: corTexto,
            ),
          ),
        ),
      ),
    );
  }
}

/// Card branco com borda 1px #E2E8F0 e micro-interação de destaque azul (#2563EB) no hover.
class _HoverSurfaceCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _HoverSurfaceCard({
    required this.child,
    this.padding = const EdgeInsets.all(24),
  });

  @override
  State<_HoverSurfaceCard> createState() => _HoverSurfaceCardState();
}

class _HoverSurfaceCardState extends State<_HoverSurfaceCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: widget.padding,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _hovered
                ? const Color(0xFF2563EB)
                : const Color(0xFFE2E8F0),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: _hovered
                  ? const Color(0xFF2563EB).withValues(alpha: 0.10)
                  : const Color(0xFF0B192C).withValues(alpha: 0.04),
              blurRadius: _hovered ? 24 : 12,
              offset: Offset(0, _hovered ? 8 : 4),
            ),
          ],
        ),
        child: widget.child,
      ),
    );
  }
}

/// Mockup interativo do Painel LicitHub em 100% widgets Flutter + CustomPainter.
class _MockupPainelLicitHub extends StatefulWidget {
  final VoidCallback aoClicarEdital;

  const _MockupPainelLicitHub({required this.aoClicarEdital});

  @override
  State<_MockupPainelLicitHub> createState() => _MockupPainelLicitHubState();
}

class _MockupPainelLicitHubState extends State<_MockupPainelLicitHub> {
  int _abaAtiva = 0;

  static const List<String> _abas = [
    'Painel',
    'Licitações',
    'Alertas',
    'Relatórios',
  ];

  static const _dadosUf = [
    (uf: 'SP', valor: 342, fracao: 1.0),
    (uf: 'MG', valor: 268, fracao: 0.78),
    (uf: 'RJ', valor: 214, fracao: 0.62),
    (uf: 'PR', valor: 189, fracao: 0.55),
    (uf: 'SC', valor: 156, fracao: 0.45),
    (uf: 'DF', valor: 132, fracao: 0.38),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF061B49).withValues(alpha: 0.18),
            blurRadius: 40,
            offset: const Offset(0, 18),
          ),
          BoxShadow(
            color: const Color(0xFF0B192C).withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Barra superior estilo janela de navegador
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: const BoxDecoration(
                color: Color(0xFFF8FAFC),
                border: Border(
                  bottom: BorderSide(color: Color(0xFFE2E8F0), width: 1),
                ),
              ),
              child: LayoutBuilder(
                builder: (context, c) {
                  final bool mostrarTodasAbas = c.maxWidth >= 420;
                  final int totalAbas = mostrarTodasAbas ? _abas.length : 2;

                  return Row(
                    children: [
                      _buildBolinhaJanela(const Color(0xFFEF4444)),
                      const SizedBox(width: 5),
                      _buildBolinhaJanela(const Color(0xFFF59E0B)),
                      const SizedBox(width: 5),
                      _buildBolinhaJanela(const Color(0xFF22C55E)),
                      const SizedBox(width: 12),
                      const Text(
                        'LicitHub',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF061B49),
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (int i = 0; i < totalAbas; i++) ...[
                                InkWell(
                                  onTap: () => setState(() => _abaAtiva = i),
                                  borderRadius: BorderRadius.circular(4),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 4,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          _abas[i],
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: _abaAtiva == i
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: _abaAtiva == i
                                                ? const Color(0xFF0052CC)
                                                : const Color(0xFF64748B),
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        AnimatedContainer(
                                          duration:
                                              const Duration(milliseconds: 180),
                                          height: 2,
                                          width: _abaAtiva == i ? 24 : 0,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF2563EB),
                                            borderRadius:
                                                BorderRadius.circular(2),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (i < totalAbas - 1) const SizedBox(width: 4),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 28,
                        height: 28,
                        decoration: const BoxDecoration(
                          color: Color(0xFFDBEAFE),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          'CE',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1D4ED8),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),

            // Corpo do Mockup
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Linha de 2 KPI cards em gradiente azul-marinho (#071938 -> #0D2B5E)
                  LayoutBuilder(
                    builder: (context, c) {
                      final bool empilhar = c.maxWidth < 360;
                      final kpi1 = _buildKpiLicitacoesAtivas();
                      final kpi2 = _buildKpiVolumeFunil();

                      if (empilhar) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            kpi1,
                            const SizedBox(height: 12),
                            kpi2,
                          ],
                        );
                      }

                      return IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: kpi1),
                            const SizedBox(width: 12),
                            Expanded(child: kpi2),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 14),

                  // Sub-card branco "Licitações por UF"
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFFE2E8F0),
                        width: 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Flexible(
                              child: Text(
                                'Licitações por UF',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0B192C),
                                ),
                              ),
                            ),
                            Text(
                              'Últimos 7 dias',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFF334155)
                                    .withValues(alpha: 0.78),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 108,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              for (int i = 0; i < _dadosUf.length; i++) ...[
                                Expanded(
                                  child: _buildBarraUf(
                                    uf: _dadosUf[i].uf,
                                    valor: _dadosUf[i].valor,
                                    fracao: _dadosUf[i].fracao,
                                  ),
                                ),
                                if (i < _dadosUf.length - 1)
                                  const SizedBox(width: 8),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Sub-card branco de edital ativo no Funil
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFFE2E8F0),
                        width: 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFDBEAFE),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                'FUNIL • EM ANÁLISE',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.4,
                                  color: Color(0xFF1D4ED8),
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFDCFCE7),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                '• Sessão em 3 dias',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF16A34A),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'PE Nº 048/2026 — Prefeitura de Santos/SP',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0B192C),
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Aquisição de infraestrutura de TI, nuvem e serviços técnicos gerenciados.',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF475569),
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Flexible(
                              child: Text(
                                'Valor estimado R\$ 890.000',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF061B49),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Material(
                              color: const Color(0xFF0052CC),
                              shape: const CircleBorder(),
                              child: InkWell(
                                onTap: widget.aoClicarEdital,
                                customBorder: const CircleBorder(),
                                child: const SizedBox(
                                  width: 30,
                                  height: 30,
                                  child: Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBolinhaJanela(Color cor) {
    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(
        color: cor,
        shape: BoxShape.circle,
      ),
    );
  }

  Widget _buildKpiLicitacoesAtivas() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF071938),
            Color(0xFF0D2B5E),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const Icon(
                Icons.gavel_rounded,
                size: 14,
                color: Color(0xFF93C5FD),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Licitações Ativas',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.84),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                '1.428',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  letterSpacing: -0.5,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF16A34A).withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  '↑ +18% hoje',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF86EFAC),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '27 UFs monitoradas',
            style: TextStyle(
              fontSize: 11,
              color: Colors.white.withValues(alpha: 0.72),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiVolumeFunil() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF071938),
            Color(0xFF0D2B5E),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const Icon(
                Icons.show_chart_rounded,
                size: 15,
                color: Color(0xFF93C5FD),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Volume no Funil',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.84),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'R\$ 42,8M',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Expanded(
                child: Text(
                  '↑ 14 editais salvos',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF86EFAC),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const SizedBox(
                width: 56,
                height: 24,
                child: CustomPaint(
                  painter: _SparklineAzulPainter(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBarraUf({
    required String uf,
    required int valor,
    required double fracao,
  }) {
    const double alturaMaxima = 64;
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(
          '$valor',
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: Color(0xFF334155),
          ),
        ),
        const SizedBox(height: 4),
        Container(
          height: alturaMaxima,
          width: double.infinity,
          alignment: Alignment.bottomCenter,
          decoration: BoxDecoration(
            color: const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Container(
            height: alturaMaxima * fracao,
            width: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFF2563EB),
              borderRadius: BorderRadius.circular(7),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          uf,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: Color(0xFF0B192C),
          ),
        ),
      ],
    );
  }
}
