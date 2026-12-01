import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../../componentes/animacao_entrada_scroll.dart';
import '../../componentes/ilustracoes/equipe_negocios_painter.dart';
import '../../componentes/ilustracoes/predio_governo_painter.dart';
import '../../componentes/logo_licithub.dart';
import '../../configuracoes/tema_app.dart';
import '../../modelos/dados_landing.dart';

typedef HomeScreen = TelaInicial;

/// Landing Page pública do LicitHub (rota '/').
class TelaInicial extends StatefulWidget {
  const TelaInicial({super.key});

  @override
  State<TelaInicial> createState() => _TelaInicialState();
}

class _TelaInicialState extends State<TelaInicial> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _inicioKey = GlobalKey();
  final GlobalKey _sobreNosKey = GlobalKey();
  final GlobalKey _servicosKey = GlobalKey();
  final GlobalKey _comoFuncionaKey = GlobalKey();
  final GlobalKey _faqKey = GlobalKey();
  final GlobalKey _contatoKey = GlobalKey();

  final ValueNotifier<int> _gatilhoInicio = ValueNotifier<int>(0);
  final ValueNotifier<int> _gatilhoSobreNos = ValueNotifier<int>(0);
  final ValueNotifier<int> _gatilhoServicos = ValueNotifier<int>(0);
  final ValueNotifier<int> _gatilhoComoFunciona = ValueNotifier<int>(0);
  final ValueNotifier<int> _gatilhoFaq = ValueNotifier<int>(0);
  final ValueNotifier<int> _gatilhoContato = ValueNotifier<int>(0);

  bool _mostrarVoltarTopo = false;
  int? _faqAbertoIndex = 0;

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nomeController = TextEditingController();
  final TextEditingController _emailContatoController = TextEditingController();
  final TextEditingController _assuntoController = TextEditingController();
  final TextEditingController _mensagemController = TextEditingController();
  bool _validarContatoAoDigitar = false;

  late final Map<String, dynamic> _dadosLanding;

  @override
  void initState() {
    super.initState();
    _dadosLanding = obterDadosLanding();
    _scrollController.addListener(_atualizarBotaoTopo);
  }

  void _atualizarBotaoTopo() {
    final deveMostrar =
        _scrollController.hasClients && _scrollController.offset > 380;
    if (deveMostrar != _mostrarVoltarTopo && mounted) {
      setState(() => _mostrarVoltarTopo = deveMostrar);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_atualizarBotaoTopo);
    _scrollController.dispose();
    _gatilhoInicio.dispose();
    _gatilhoSobreNos.dispose();
    _gatilhoServicos.dispose();
    _gatilhoComoFunciona.dispose();
    _gatilhoFaq.dispose();
    _gatilhoContato.dispose();
    _nomeController.dispose();
    _emailContatoController.dispose();
    _assuntoController.dispose();
    _mensagemController.dispose();
    super.dispose();
  }

  void _rolarParaSecao(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeInOutCubic,
      );
    }

    if (key == _inicioKey) {
      _gatilhoInicio.value++;
    } else if (key == _sobreNosKey) {
      _gatilhoSobreNos.value++;
    } else if (key == _servicosKey) {
      _gatilhoServicos.value++;
    } else if (key == _comoFuncionaKey) {
      _gatilhoComoFunciona.value++;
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
        backgroundColor: Color(0xFF004CA3),
        duration: Duration(seconds: 3),
      ),
    );
  }

  IconData _mapearIcone(String codigo) {
    switch (codigo) {
      case 'search':
        return Icons.search_rounded;
      case 'document':
        return Icons.description_outlined;
      case 'bell':
        return Icons.notifications_none_rounded;
      case 'shield':
        return Icons.verified_user_outlined;
      case 'users':
        return Icons.people_outline_rounded;
      case 'phone':
        return Icons.phone_outlined;
      case 'mail':
        return Icons.mail_outline_rounded;
      case 'location':
        return Icons.location_on_outlined;
      case 'clock':
        return Icons.access_time_rounded;
      default:
        return Icons.check_circle_outline;
    }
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
                onPressed: () => _rolarParaSecao(_inicioKey),
                backgroundColor: const Color(0xFF004CA3),
                foregroundColor: Colors.white,
                elevation: 4,
                shape: const CircleBorder(),
                child: const Icon(Icons.keyboard_arrow_up_rounded, size: 22),
              ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          // A. Cabeçalho (AppBar Fixo no Topo)
          _buildHeader(context),

          // Corpo rolável com todas as seções da Landing Page
          Expanded(
            child: CustomScrollView(
              controller: _scrollController,
              slivers: [
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // B. Seção Hero (Banner Principal)
                      Container(
                        key: _inicioKey,
                        child: _buildHeroSection(context),
                      ),

                      // B2. Faixa de Números e Confiança
                      _buildFaixaConfiancaSection(context),

                      // C. Seção "Sobre nós"
                      Container(
                        key: _sobreNosKey,
                        child: _buildSobreNosSection(context),
                      ),

                      // D. Seção "Serviços"
                      Container(
                        key: _servicosKey,
                        child: _buildVisaoValoresSection(context),
                      ),

                      // D2. Seção "Como funciona" (Passo a Passo)
                      Container(
                        key: _comoFuncionaKey,
                        child: _buildComoFuncionaSection(context),
                      ),

                      // D3. Seção "Perguntas frequentes" (FAQ)
                      Container(
                        key: _faqKey,
                        child: _buildFaqSection(context),
                      ),

                      // E. Seção "Contato"
                      Container(
                        key: _contatoKey,
                        child: _buildContatoSection(context),
                      ),

                      // F. Rodapé Institucional (Footer)
                      _buildFooter(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // A. CABEÇALHO (APPBAR)
  // ==========================================================================
  Widget _buildHeader(BuildContext context) {
    return Container(
      height: 72,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Color(0xFFE8EEF5), width: 1),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final bool isCompact = constraints.maxWidth < 760;
              final bool mostrarEntrarInline = constraints.maxWidth >= 520;

              return Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isCompact ? 16.0 : 28.0,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Esquerda: Logo oficial "LicitHub" com subtítulo "LICITAÇÕES"
                    Flexible(
                      child: InkWell(
                        onTap: () => _rolarParaSecao(_inicioKey),
                        borderRadius: BorderRadius.circular(6),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(vertical: 4.0),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: LogoLicitHub(
                              primaryColor: Color(0xFF0A2547),
                              subtitleColor: Color(0xFF0A2547),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Direita: Links de navegação e botão "Contato"
                    if (!isCompact)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildHeaderNavLink(
                            'Início',
                            () => _rolarParaSecao(_inicioKey),
                          ),
                          const SizedBox(width: 24),
                          _buildHeaderNavLink(
                            'Sobre nós',
                            () => _rolarParaSecao(_sobreNosKey),
                          ),
                          const SizedBox(width: 24),
                          _buildHeaderNavLink(
                            'Serviços',
                            () => _rolarParaSecao(_servicosKey),
                          ),
                          const SizedBox(width: 24),
                          _buildHeaderNavLink(
                            'Contato',
                            () => _rolarParaSecao(_contatoKey),
                          ),
                          const SizedBox(width: 24),
                          ElevatedButton(
                            onPressed: _navegarParaLogin,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF004CA3),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 14,
                              ),
                              shape: const StadiumBorder(),
                            ),
                            child: const Text(
                              'Entrar',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (mostrarEntrarInline) ...[
                            _buildHeaderNavLink(
                              'Contato',
                              () => _rolarParaSecao(_contatoKey),
                            ),
                            const SizedBox(width: 12),
                          ],
                          ElevatedButton(
                            onPressed: _navegarParaLogin,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF004CA3),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              shape: const StadiumBorder(),
                            ),
                            child: const Text(
                              'Entrar',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          PopupMenuButton<String>(
                            icon: const Icon(
                              Icons.menu_rounded,
                              color: Color(0xFF0A2547),
                            ),
                            onSelected: (value) {
                              if (value == 'inicio') {
                                _rolarParaSecao(_inicioKey);
                              }
                              if (value == 'sobre') {
                                _rolarParaSecao(_sobreNosKey);
                              }
                              if (value == 'servicos') {
                                _rolarParaSecao(_servicosKey);
                              }
                              if (value == 'contato') {
                                _rolarParaSecao(_contatoKey);
                              }
                            },
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: 'inicio',
                                child: Text('Início'),
                              ),
                              PopupMenuItem(
                                value: 'sobre',
                                child: Text('Sobre nós'),
                              ),
                              PopupMenuItem(
                                value: 'servicos',
                                child: Text('Serviços'),
                              ),
                              PopupMenuItem(
                                value: 'contato',
                                child: Text('Contato'),
                              ),
                            ],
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
    );
  }

  Widget _buildHeaderNavLink(String label, VoidCallback onTap) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: const Color(0xFF1E293B),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: Color(0xFF1E293B),
        ),
      ),
    );
  }

  // ==========================================================================
  // B. SEÇÃO HERO (BANNER PRINCIPAL COM GLASSMORPHISM)
  // ==========================================================================
  Widget _buildHeroSection(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isDesktop = constraints.maxWidth >= 800;

        return ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: isDesktop ? 485 : 440,
            minWidth: double.infinity,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Ilustração arquitetônica de fundo (prédio governamental com colunas)
              const Positioned.fill(
                child: CustomPaint(
                  painter: PredioGovernoPainter(),
                ),
              ),

              // Imagem fotográfica de documentos/processos licitatórios (com fallback para a pintura abaixo)
              Positioned.fill(
                child: Image.asset(
                  'assets/imagens/hero_documentos.jpg',
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox.expand(),
                ),
              ),

              // Overlay azul escuro/vibrante por cima da imagem
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      stops: const [0.0, 0.55, 1.0],
                      colors: [
                        const Color(0xFF061E4E).withValues(alpha: 0.84),
                        const Color(0xFF0048A5).withValues(alpha: 0.80),
                        const Color(0xFF0072E5).withValues(alpha: 0.78),
                      ],
                    ),
                  ),
                ),
              ),

              // Card central com efeito Glassmorphism (BackdropFilter)
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isDesktop ? 32.0 : 20.0,
                  vertical: 36.0,
                ),
                child: AnimacaoEntradaScroll(
                  scrollController: _scrollController,
                  gatilhoReanimar: _gatilhoInicio,
                  duracao: const Duration(milliseconds: 720),
                  deslocamento: const Offset(0, 0.05),
                  escalaInicial: 0.97,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 660),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: isDesktop ? 56.0 : 28.0,
                            vertical: isDesktop ? 48.0 : 34.0,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.28),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF031536).withValues(alpha: 0.22),
                                blurRadius: 32,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Logo "LicitHub" branca
                              Text(
                                'LicitHub',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: TemaApp.fonteSerifada,
                                  fontFamilyFallback: TemaApp.fallbackSerifada,
                                  fontSize: isDesktop ? 50 : 38,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  height: 1.1,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              const SizedBox(height: 12),

                              // Título "Sua empresa, as licitações certas"
                              Text(
                                'Sua empresa, as licitações certas',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: TemaApp.fonteSerifada,
                                  fontFamilyFallback: TemaApp.fallbackSerifada,
                                  fontSize: isDesktop ? 24 : 19,
                                  fontWeight: FontWeight.w400,
                                  color: Colors.white,
                                  height: 1.25,
                                ),
                              ),
                              const SizedBox(height: 20),

                              // Texto descritivo
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 500),
                                child: const Text(
                                  'Ligamos sua empresa às licitações do governo e entregamos as informações mastigadas: editais resumidos, prazos organizados e oportunidades filtradas para o seu negócio.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w400,
                                    color: Color(0xFFDCEBFF),
                                    height: 1.55,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 30),

                              // Botão branco "Comece agora ->"
                              ElevatedButton(
                                onPressed: _navegarParaLogin,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: const Color(0xFF0F294A),
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 26,
                                    vertical: 16,
                                  ),
                                  shape: const StadiumBorder(),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Comece agora',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF0F294A),
                                      ),
                                    ),
                                    SizedBox(width: 8),
                                    Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 16,
                                      color: Color(0xFF0F294A),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ==========================================================================
  // B2. FAIXA DE NÚMEROS E CONFIANÇA (TRUST BAR)
  // ==========================================================================
  Widget _buildFaixaConfiancaSection(BuildContext context) {
    const itens = [
      (
        icone: Icons.public_rounded,
        valor: '27 UFs',
        legenda: 'Cobertura nacional integrada ao PNCP',
      ),
      (
        icone: Icons.gavel_rounded,
        valor: 'Lei 14.133',
        legenda: 'Alinhado à Nova Lei de Licitações',
      ),
      (
        icone: Icons.sync_rounded,
        valor: 'Tempo Real',
        legenda: 'Atualização direta de editais públicos',
      ),
      (
        icone: Icons.verified_user_outlined,
        valor: '100% Seguro',
        legenda: 'Isolamento empresarial e LGPD',
      ),
    ];

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFF6F9FE),
        border: Border(
          bottom: BorderSide(color: Color(0xFFE5EDF7), width: 1),
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isDesktop = constraints.maxWidth >= 860;
              final larguraItem = constraints.maxWidth >= 560
                  ? (constraints.maxWidth - 20) / 2
                  : constraints.maxWidth;

              Widget cardMetrica(int i) {
                final item = itens[i];
                return AnimacaoEntradaScroll(
                  scrollController: _scrollController,
                  atraso: Duration(milliseconds: i * 80),
                  deslocamento: const Offset(0, 0.10),
                  escalaInicial: 0.98,
                  child: Row(
                    mainAxisSize:
                        isDesktop ? MainAxisSize.max : MainAxisSize.min,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: const Color(0xFF004CA3).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          item.icone,
                          color: const Color(0xFF004CA3),
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              item.valor,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0A2547),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.legenda,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF64748B),
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }

              if (isDesktop) {
                return Row(
                  children: [
                    for (int i = 0; i < itens.length; i++) ...[
                      Expanded(child: cardMetrica(i)),
                      if (i < itens.length - 1)
                        Container(
                          width: 1,
                          height: 40,
                          margin: const EdgeInsets.symmetric(horizontal: 18),
                          color: const Color(0xFFDCE6F4),
                        ),
                    ],
                  ],
                );
              }

              return Wrap(
                spacing: 20,
                runSpacing: 20,
                children: [
                  for (int i = 0; i < itens.length; i++)
                    SizedBox(width: larguraItem, child: cardMetrica(i)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  // ==========================================================================
  // C. SEÇÃO "SOBRE NÓS" (50/50 DESKTOP, EMPILHADO MOBILE)
  // ==========================================================================
  Widget _buildSobreNosSection(BuildContext context) {
    final List<dynamic> paragrafos =
        (_dadosLanding['sobreNos'] as List<dynamic>?) ?? const [];

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(28, 56, 28, 84),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final bool isDesktop = constraints.maxWidth >= 860;

              final Widget textoColuna = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Sobre nós',
                    style: TextStyle(
                      fontFamily: TemaApp.fonteSerifada,
                      fontFamilyFallback: TemaApp.fallbackSerifada,
                      fontSize: 38,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF0A4386),
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 24),
                  for (int i = 0; i < paragrafos.length; i++) ...[
                    Text(
                      paragrafos[i].toString(),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w400,
                        color: Color(0xFF475569),
                        height: 1.62,
                      ),
                    ),
                    if (i < paragrafos.length - 1) const SizedBox(height: 18),
                  ],
                ],
              );

              final Widget imagemColuna = Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 500),
                  child: AspectRatio(
                    aspectRatio: 1.18,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Fundo orgânico azul-claro suavemente inclinado
                        Transform.rotate(
                          angle: -0.055,
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFDCEBFA),
                              borderRadius: BorderRadius.circular(36),
                            ),
                          ),
                        ),
                        // Container principal com bordas suavemente arredondadas
                        Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(28),
                            boxShadow: [
                              BoxShadow(
                                color:
                                    const Color(0xFF0F172A).withValues(alpha: 0.10),
                                blurRadius: 24,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(28),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                const CustomPaint(
                                  painter: EquipeNegociosPainter(),
                                ),
                                Image.network(
                                  'https://images.unsplash.com/photo-1522071820081-009f0129c71c?auto=format&fit=crop&w=1000&q=80',
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) =>
                                      const SizedBox.expand(),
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

              final Widget textoAnimado = AnimacaoEntradaScroll(
                scrollController: _scrollController,
                gatilhoReanimar: _gatilhoSobreNos,
                deslocamento: isDesktop
                    ? const Offset(-0.05, 0)
                    : const Offset(0, 0.08),
                escalaInicial: 0.99,
                child: textoColuna,
              );

              final Widget imagemAnimada = AnimacaoEntradaScroll(
                scrollController: _scrollController,
                gatilhoReanimar: _gatilhoSobreNos,
                atraso: const Duration(milliseconds: 120),
                deslocamento: isDesktop
                    ? const Offset(0.05, 0)
                    : const Offset(0, 0.08),
                escalaInicial: 0.96,
                child: imagemColuna,
              );

              if (isDesktop) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 1, child: textoAnimado),
                    const SizedBox(width: 56),
                    Expanded(flex: 1, child: imagemAnimada),
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  textoAnimado,
                  const SizedBox(height: 40),
                  imagemAnimada,
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  // ==========================================================================
  // D. SEÇÃO "SERVIÇOS" (5 CARDS BRANCOS)
  // ==========================================================================
  Widget _buildVisaoValoresSection(BuildContext context) {
    final List<dynamic> valores =
        (_dadosLanding['visaoValores'] as List<dynamic>?) ?? const [];

    return Container(
      color: const Color(0xFFEEF4FB),
      padding: const EdgeInsets.symmetric(vertical: 84, horizontal: 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1160),
          child: Column(
            children: [
              AnimacaoEntradaScroll(
                scrollController: _scrollController,
                gatilhoReanimar: _gatilhoServicos,
                deslocamento: const Offset(0, 0.14),
                child: const Text(
                  'Serviços',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: TemaApp.fonteSerifada,
                    fontFamilyFallback: TemaApp.fallbackSerifada,
                    fontSize: 38,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF004CA3),
                  ),
                ),
              ),
              const SizedBox(height: 48),
              LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth >= 1020) {
                    return IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (int i = 0; i < valores.length; i++) ...[
                            Expanded(
                              child: AnimacaoEntradaScroll(
                                scrollController: _scrollController,
                                gatilhoReanimar: _gatilhoServicos,
                                atraso: Duration(milliseconds: i * 90),
                                deslocamento: const Offset(0, 0.12),
                                escalaInicial: 0.96,
                                child: _buildValorCard(
                                  valores[i] as Map<String, dynamic>,
                                ),
                              ),
                            ),
                            if (i < valores.length - 1)
                              const SizedBox(width: 20),
                          ],
                        ],
                      ),
                    );
                  }

                  final double cardWidth = constraints.maxWidth >= 640
                      ? (constraints.maxWidth - 20) / 2
                      : constraints.maxWidth;

                  return Wrap(
                    spacing: 20,
                    runSpacing: 20,
                    alignment: WrapAlignment.center,
                    children: [
                      for (int i = 0; i < valores.length; i++)
                        SizedBox(
                          width: cardWidth,
                          child: AnimacaoEntradaScroll(
                            scrollController: _scrollController,
                            gatilhoReanimar: _gatilhoServicos,
                            atraso: Duration(milliseconds: i * 90),
                            deslocamento: const Offset(0, 0.12),
                            escalaInicial: 0.96,
                            child: _buildValorCard(
                              valores[i] as Map<String, dynamic>,
                            ),
                          ),
                        ),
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

  Widget _buildValorCard(Map<String, dynamic> item) {
    final String iconeKey = item['icone']?.toString() ?? 'search';
    final String titulo = item['titulo']?.toString() ?? '';
    final String descricao = item['descricao']?.toString() ?? '';

    return Container(
      constraints: const BoxConstraints(minHeight: 215),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5EDF7), width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF052357),
                  Color(0xFF0066CC),
                ],
              ),
            ),
            child: Icon(
              _mapearIcone(iconeKey),
              color: Colors.white,
              size: 25,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            titulo,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            descricao,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: Color(0xFF64748B),
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // D2. SEÇÃO "COMO FUNCIONA" (PASSO A PASSO EM 4 ETAPAS)
  // ==========================================================================
  Widget _buildComoFuncionaSection(BuildContext context) {
    const etapas = [
      (
        numero: '01',
        icone: Icons.tune_rounded,
        titulo: 'Configure seu perfil',
        descricao:
            'Defina estados de atuação, modalidades e segmentos de interesse da sua empresa.',
      ),
      (
        numero: '02',
        icone: Icons.cloud_sync_outlined,
        titulo: 'Sincronize o PNCP',
        descricao:
            'Capturamos contratações públicas atualizadas diretamente da base oficial.',
      ),
      (
        numero: '03',
        icone: Icons.manage_search_rounded,
        titulo: 'Filtre e analise',
        descricao:
            'Visualize objetos, valores estimados, itens licitados e prazos de forma objetiva.',
      ),
      (
        numero: '04',
        icone: Icons.view_kanban_outlined,
        titulo: 'Gerencie no Funil',
        descricao:
            'Acompanhe cada disputa no Kanban e mantenha suas certidões sempre em dia.',
      ),
    ];

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(28, 56, 28, 84),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1140),
          child: Column(
            children: [
              AnimacaoEntradaScroll(
                scrollController: _scrollController,
                gatilhoReanimar: _gatilhoComoFunciona,
                deslocamento: const Offset(0, 0.14),
                child: const Column(
                  children: [
                    Text(
                      'Como funciona',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: TemaApp.fonteSerifada,
                        fontFamilyFallback: TemaApp.fallbackSerifada,
                        fontSize: 38,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF0A4386),
                      ),
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Do cadastro da sua empresa até a gestão das disputas em quatro passos simples.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 52),
              LayoutBuilder(
                builder: (context, constraints) {
                  Widget cardEtapa(int i) {
                    final etapa = etapas[i];
                    return AnimacaoEntradaScroll(
                      scrollController: _scrollController,
                      gatilhoReanimar: _gatilhoComoFunciona,
                      atraso: Duration(milliseconds: i * 95),
                      deslocamento: const Offset(0, 0.12),
                      escalaInicial: 0.96,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 215),
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFE),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: const Color(0xFFE2ECF8),
                            width: 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF004CA3),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    etapa.numero,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ),
                                Icon(
                                  etapa.icone,
                                  color: const Color(0xFF004CA3),
                                  size: 24,
                                ),
                              ],
                            ),
                            const SizedBox(height: 22),
                            Text(
                              etapa.titulo,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              etapa.descricao,
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: Color(0xFF64748B),
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  if (constraints.maxWidth >= 960) {
                    return IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (int i = 0; i < etapas.length; i++) ...[
                            Expanded(child: cardEtapa(i)),
                            if (i < etapas.length - 1)
                              const SizedBox(width: 20),
                          ],
                        ],
                      ),
                    );
                  }

                  final larguraCard = constraints.maxWidth >= 600
                      ? (constraints.maxWidth - 20) / 2
                      : constraints.maxWidth;

                  return Wrap(
                    spacing: 20,
                    runSpacing: 20,
                    children: [
                      for (int i = 0; i < etapas.length; i++)
                        SizedBox(width: larguraCard, child: cardEtapa(i)),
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

  // ==========================================================================
  // D3. SEÇÃO "PERGUNTAS FREQUENTES" (FAQ COM ACCORDION)
  // ==========================================================================
  Widget _buildFaqSection(BuildContext context) {
    const perguntas = [
      (
        pergunta: 'Os editais vêm diretamente do PNCP?',
        resposta:
            'Sim. O LicitHub é integrado diretamente à API oficial do Portal Nacional de Contratações Públicas (PNCP), sincronizando contratações, modalidades, órgãos públicos, itens licitados e valores estimados.',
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
        pergunta: 'Posso acompanhar várias licitações ao mesmo tempo?',
        resposta:
            'Sim. No Funil de Disputas em formato Kanban, você acompanha todas as suas oportunidades em etapas — de Interesse e Em Análise até Proposta Enviada e Ganha — apenas arrastando os cartões.',
      ),
      (
        pergunta: 'Os dados da minha empresa ficam protegidos (LGPD)?',
        resposta:
            'Sim. O acesso é protegido por autenticação JWT com isolamento de dados por empresa, além de recursos de privacidade para mascarar CNPJ e e-mail na interface quando necessário.',
      ),
    ];

    return Container(
      color: const Color(0xFFEEF4FB),
      padding: const EdgeInsets.symmetric(vertical: 84, horizontal: 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: Column(
            children: [
              AnimacaoEntradaScroll(
                scrollController: _scrollController,
                gatilhoReanimar: _gatilhoFaq,
                deslocamento: const Offset(0, 0.14),
                child: const Column(
                  children: [
                    Text(
                      'Perguntas frequentes',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: TemaApp.fonteSerifada,
                        fontFamilyFallback: TemaApp.fallbackSerifada,
                        fontSize: 38,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF004CA3),
                      ),
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Tire suas principais dúvidas sobre como o LicitHub funciona na prática.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 44),
              for (int i = 0; i < perguntas.length; i++) ...[
                AnimacaoEntradaScroll(
                  scrollController: _scrollController,
                  gatilhoReanimar: _gatilhoFaq,
                  atraso: Duration(milliseconds: i * 75),
                  deslocamento: const Offset(0, 0.08),
                  escalaInicial: 0.98,
                  child: _buildFaqItem(
                    index: i,
                    pergunta: perguntas[i].pergunta,
                    resposta: perguntas[i].resposta,
                  ),
                ),
                if (i < perguntas.length - 1) const SizedBox(height: 14),
              ],
            ],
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
    final aberto = _faqAbertoIndex == index;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: aberto
              ? const Color(0xFF004CA3).withValues(alpha: 0.35)
              : const Color(0xFFE2ECF8),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A)
                .withValues(alpha: aberto ? 0.06 : 0.03),
            blurRadius: aberto ? 18 : 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            setState(() {
              _faqAbertoIndex = aberto ? null : index;
            });
          },
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        pergunta,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          color: aberto
                              ? const Color(0xFF004CA3)
                              : const Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    AnimatedRotation(
                      turns: aberto ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: aberto
                            ? const Color(0xFF004CA3)
                            : const Color(0xFF64748B),
                        size: 22,
                      ),
                    ),
                  ],
                ),
                AnimatedCrossFade(
                  firstChild: const SizedBox.shrink(),
                  secondChild: Padding(
                    padding: const EdgeInsets.only(top: 12, right: 24),
                    child: Text(
                      resposta,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF475569),
                        height: 1.6,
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
    );
  }

  // ==========================================================================
  // E. SEÇÃO "CONTATO" (2 COLUNAS DESKTOP, EMPILHADO MOBILE)
  // ==========================================================================
  Widget _buildContatoSection(BuildContext context) {
    final List<dynamic> contatos =
        (_dadosLanding['contatos'] as List<dynamic>?) ?? const [];

    return Container(
      color: const Color(0xFFF8FAFE),
      padding: const EdgeInsets.symmetric(vertical: 84, horizontal: 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: Column(
            children: [
              AnimacaoEntradaScroll(
                scrollController: _scrollController,
                gatilhoReanimar: _gatilhoContato,
                deslocamento: const Offset(0, 0.12),
                child: const Column(
                  children: [
                    Text(
                      'Contato',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: TemaApp.fonteSerifada,
                        fontFamilyFallback: TemaApp.fallbackSerifada,
                        fontSize: 38,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF004CA3),
                      ),
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Quer encontrar as licitações certas para sua empresa? Fale com a gente.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w400,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 48),

              LayoutBuilder(
                builder: (context, constraints) {
                  final bool isDesktop = constraints.maxWidth >= 860;

                  // Coluna Esquerda (Info: cards horizontais + banner azul escuro)
                  final Widget colunaEsquerda = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (int i = 0; i < contatos.length; i++) ...[
                        AnimacaoEntradaScroll(
                          scrollController: _scrollController,
                          gatilhoReanimar: _gatilhoContato,
                          atraso: Duration(milliseconds: i * 90),
                          deslocamento: const Offset(0, 0.1),
                          child: _buildContatoInfoCard(
                            contatos[i] as Map<String, dynamic>,
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      const SizedBox(height: 4),
                      AnimacaoEntradaScroll(
                        scrollController: _scrollController,
                        gatilhoReanimar: _gatilhoContato,
                        atraso: Duration(milliseconds: contatos.length * 90),
                        deslocamento: const Offset(0, 0.1),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 26,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            gradient: const LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: [
                                Color(0xFF051C48),
                                Color(0xFF004BA0),
                                Color(0xFF0077E6),
                              ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF004BA0)
                                    .withValues(alpha: 0.18),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: const Row(
                            children: [
                              Icon(
                                Icons.trending_up_rounded,
                                color: Colors.white,
                                size: 26,
                              ),
                              SizedBox(width: 16),
                              Expanded(
                                child: Text(
                                  'Mais oportunidades, menos papelada. Deixe a parte difícil com a LicitHub.',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );

                  // Coluna Direita (Formulário em card branco)
                  final Widget colunaDireita = Container(
                    padding: EdgeInsets.all(isDesktop ? 34 : 22),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: const Color(0xFFE5EDF7),
                        width: 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0F172A).withValues(alpha: 0.06),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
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
                              fontFamily: TemaApp.fonteSerifada,
                              fontFamilyFallback: TemaApp.fallbackSerifada,
                              fontSize: 22,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF0B1F3A),
                            ),
                          ),
                          const SizedBox(height: 24),
                          _buildCampoContato(
                            label: 'Nome completo *',
                            hint: 'Seu nome',
                            controller: _nomeController,
                            validator: (valor) {
                              if (valor == null || valor.trim().isEmpty) {
                                return 'Informe seu nome completo.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 18),
                          _buildCampoContato(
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
                          ),
                          const SizedBox(height: 18),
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
                          const SizedBox(height: 18),
                          _buildCampoContato(
                            label: 'Mensagem *',
                            hint: 'Conte sobre sua empresa...',
                            controller: _mensagemController,
                            maxLines: 4,
                            validator: (valor) {
                              if (valor == null || valor.trim().isEmpty) {
                                return 'Escreva sua mensagem.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 24),
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                gradient: const LinearGradient(
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                  colors: [
                                    Color(0xFF051C48),
                                    Color(0xFF004BA0),
                                    Color(0xFF0077E6),
                                  ],
                                ),
                              ),
                              child: ElevatedButton(
                                onPressed: _enviarMensagemContato,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  shadowColor: Colors.transparent,
                                  foregroundColor: Colors.white,
                                  shape: const StadiumBorder(),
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
                                      Icons.send_rounded,
                                      size: 16,
                                      color: Colors.white,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );

                  final Widget colunaDireitaAnimada = AnimacaoEntradaScroll(
                    scrollController: _scrollController,
                    gatilhoReanimar: _gatilhoContato,
                    atraso: const Duration(milliseconds: 120),
                    deslocamento: const Offset(0, 0.06),
                    escalaInicial: 0.98,
                    child: colunaDireita,
                  );

                  if (isDesktop) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 10, child: colunaEsquerda),
                        const SizedBox(width: 32),
                        Expanded(flex: 11, child: colunaDireitaAnimada),
                      ],
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      colunaEsquerda,
                      const SizedBox(height: 32),
                      colunaDireitaAnimada,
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

  Widget _buildContatoInfoCard(Map<String, dynamic> item) {
    final String iconeKey = item['icone']?.toString() ?? 'phone';
    final String titulo = item['titulo']?.toString() ?? '';
    final String valor = item['valor']?.toString() ?? '';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5EDF7), width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: Color(0xFF004CA3),
              shape: BoxShape.circle,
            ),
            child: Icon(
              _mapearIcone(iconeKey),
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  valor,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
        ],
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
            color: Color(0xFF0F172A),
          ),
        ),
        const SizedBox(height: 8),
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
            color: Color(0xFF0F172A),
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
              fontSize: 13.5,
              color: Color(0xFF94A3B8),
            ),
            filled: true,
            fillColor: Colors.white,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 13,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(
                color: Color(0xFFDBE3F0),
                width: 1.0,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(
                color: Color(0xFF004CA3),
                width: 1.4,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(
                color: Color(0xFFDC2626),
                width: 1.1,
              ),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(
                color: Color(0xFFDC2626),
                width: 1.4,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================================================
  // F. RODAPÉ INSTITUCIONAL (FOOTER)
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
            style: const TextStyle(
              fontSize: 13.5,
              color: Color(0xFFC8DCFA),
              height: 1.3,
            ),
          ),
        ),
      );
    }

    Widget infoRodape(IconData icone, String texto) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 11),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icone, size: 16, color: const Color(0xFF93C5FD)),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                texto,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: Color(0xFFC8DCFA),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return AnimacaoEntradaScroll(
      scrollController: _scrollController,
      duracao: const Duration(milliseconds: 520),
      deslocamento: const Offset(0, 0.06),
      escalaInicial: 1.0,
      limiarVisibilidade: 0.98,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF061E4E),
              Color(0xFF0A2A66),
            ],
          ),
        ),
        padding: const EdgeInsets.fromLTRB(28, 56, 28, 28),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isDesktop = constraints.maxWidth >= 780;

                    final colMarca = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const LogoLicitHub(
                          primaryColor: Colors.white,
                          subtitleColor: Color(0xFFD6E6FF),
                        ),
                        const SizedBox(height: 16),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 320),
                          child: const Text(
                            'Plataforma inteligente de recomendação e gestão de licitações públicas integrada ao PNCP.',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: Color(0xFFBBD3F8),
                              height: 1.55,
                            ),
                          ),
                        ),
                      ],
                    );

                    final colNavegacao = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Navegação',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 14),
                        linkRodape('Início', () => _rolarParaSecao(_inicioKey)),
                        linkRodape(
                          'Sobre nós',
                          () => _rolarParaSecao(_sobreNosKey),
                        ),
                        linkRodape(
                          'Serviços',
                          () => _rolarParaSecao(_servicosKey),
                        ),
                        linkRodape(
                          'Como funciona',
                          () => _rolarParaSecao(_comoFuncionaKey),
                        ),
                        linkRodape(
                          'Perguntas frequentes',
                          () => _rolarParaSecao(_faqKey),
                        ),
                        linkRodape(
                          'Contato',
                          () => _rolarParaSecao(_contatoKey),
                        ),
                        linkRodape('Entrar no painel', _navegarParaLogin),
                      ],
                    );

                    final colAtendimento = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Atendimento',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 14),
                        infoRodape(
                          Icons.mail_outline_rounded,
                          'contato@licithub.com.br',
                        ),
                        infoRodape(
                          Icons.location_on_outlined,
                          'Santos - SP, Brasil',
                        ),
                        infoRodape(
                          Icons.verified_user_outlined,
                          'Integração oficial PNCP • LGPD',
                        ),
                      ],
                    );

                    if (isDesktop) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 5, child: colMarca),
                          const SizedBox(width: 40),
                          Expanded(flex: 3, child: colNavegacao),
                          const SizedBox(width: 40),
                          Expanded(flex: 4, child: colAtendimento),
                        ],
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        colMarca,
                        const SizedBox(height: 32),
                        colNavegacao,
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
                  runSpacing: 8,
                  children: [
                    const Text(
                      '© 2026 LicitHub. Todos os direitos reservados.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF9FBCEB),
                      ),
                    ),
                    Text(
                      'Lei 14.133/2021 • Portal Nacional de Contratações Públicas',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Colors.white.withValues(alpha: 0.65),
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
}
