import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../configuracoes/tema_app.dart';
import 'logo_licithub.dart';

/// Barra lateral (Sidebar) executiva minimalista do painel interno do LicitHub,
/// com expansão/recolhimento fluido no hover (ícones ancorados sem saltos de layout),
/// rótulos de seção, badges discretos e card de status da integração PNCP.
class MenuLateral extends StatefulWidget {
  final int indiceSelecionado;
  final bool exibindoDetalhes;
  final ValueChanged<int> aoSelecionarItem;
  final VoidCallback? aoAbrirPreferencias;
  final VoidCallback? aoSair;
  final VoidCallback? aoSincronizarPncp;
  final bool recolherAutomaticamente;
  final int qtdFunil;
  final int qtdPrazosUrgentes;
  final int qtdAlertasDocs;
  final bool sincronizandoPncp;

  const MenuLateral({
    super.key,
    required this.indiceSelecionado,
    required this.exibindoDetalhes,
    required this.aoSelecionarItem,
    this.aoAbrirPreferencias,
    this.aoSair,
    this.aoSincronizarPncp,
    this.recolherAutomaticamente = true,
    this.qtdFunil = 0,
    this.qtdPrazosUrgentes = 0,
    this.qtdAlertasDocs = 0,
    this.sincronizandoPncp = false,
  });

  @override
  State<MenuLateral> createState() => _MenuLateralState();
}

class _MenuLateralState extends State<MenuLateral>
    with SingleTickerProviderStateMixin {
  static const double _larguraRecolhida = 76.0;
  static const double _larguraExpandida = 250.0;

  late final AnimationController _animCtrl;
  late final Animation<double> _progresso;
  late final Animation<double> _opacidadeTexto;

  Timer? _timerHover;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 200),
      value: 1.0,
    );
    _progresso = CurvedAnimation(
      parent: _animCtrl,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInOutCubic,
    );
    _opacidadeTexto = CurvedAnimation(
      parent: _animCtrl,
      curve: const Interval(0.25, 1.0, curve: Curves.easeOut),
      reverseCurve: const Interval(0.0, 0.65, curve: Curves.easeIn),
    );
  }

  @override
  void didUpdateWidget(covariant MenuLateral oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.recolherAutomaticamente && _animCtrl.value < 1.0) {
      _timerHover?.cancel();
      _animCtrl.forward();
    }
  }

  @override
  void dispose() {
    _timerHover?.cancel();
    _animCtrl.dispose();
    super.dispose();
  }

  void _aoEntrarMouse() {
    if (!widget.recolherAutomaticamente) return;
    _timerHover?.cancel();
    _timerHover = Timer(const Duration(milliseconds: 80), () {
      if (mounted) _animCtrl.forward();
    });
  }

  void _aoSairMouse() {
    if (!widget.recolherAutomaticamente) return;
    _timerHover?.cancel();
    _timerHover = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _animCtrl.reverse();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final altoContraste = acessibilidadeApp.altoContraste;
    const corAmareloHc = Color(0xFFFFFF00);

    return MouseRegion(
      onEnter: (_) => _aoEntrarMouse(),
      onExit: (_) => _aoSairMouse(),
      child: AnimatedBuilder(
        animation: _progresso,
        builder: (context, _) {
          final t = widget.recolherAutomaticamente ? _progresso.value : 1.0;
          final alphaTexto =
              widget.recolherAutomaticamente ? _opacidadeTexto.value : 1.0;
          final larguraAtual =
              lerpDouble(_larguraRecolhida, _larguraExpandida, t)!;
          final estaCompacta = t < 0.35;

          return Container(
            width: larguraAtual,
            decoration: BoxDecoration(
              color: altoContraste ? const Color(0xFF000000) : null,
              gradient: altoContraste
                  ? null
                  : LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.0, 0.55, 1.0],
                      colors: isDark
                          ? const [
                              Color(0xFF08142C),
                              Color(0xFF0B2554),
                              Color(0xFF0E3270),
                            ]
                          : const [
                              Color(0xFF061E4E),
                              Color(0xFF0048A5),
                              Color(0xFF005EC4),
                            ],
                    ),
              border: altoContraste
                  ? const Border(
                      right: BorderSide(color: corAmareloHc, width: 2),
                    )
                  : (isDark
                      ? const Border(
                          right: BorderSide(color: Color(0xFF1E293B), width: 1),
                        )
                      : null),
            ),
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.topLeft,
                minWidth: _larguraExpandida,
                maxWidth: _larguraExpandida,
                child: SizedBox(
                  width: _larguraExpandida,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Cabeçalho: transição suave entre monograma LH e LogoLicitHub oficial
                      SizedBox(
                        height: 92,
                        child: Stack(
                          alignment: Alignment.centerLeft,
                          children: [
                            Positioned(
                              left: 17,
                              child: IgnorePointer(
                                child: Opacity(
                                  opacity: (1.0 - alphaTexto * 1.4)
                                      .clamp(0.0, 1.0),
                                  child: Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(11),
                                      border: Border.all(
                                        color: Colors.white
                                            .withValues(alpha: 0.22),
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: const Text(
                                      'LH',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              left: 20,
                              child: IgnorePointer(
                                ignoring: alphaTexto < 0.5,
                                child: Opacity(
                                  opacity: alphaTexto,
                                  child: const LogoLicitHub(
                                    primaryColor: Colors.white,
                                    subtitleColor: Color(0xFFD6E6FF),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),

                      // Itens de navegação com ícones ancorados no mesmo eixo X
                      Expanded(
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _construirRotuloSecao('PRINCIPAL', alphaTexto),
                              _construirItemMenu(
                                index: 0,
                                icon: Icons.home_outlined,
                                activeIcon: Icons.home_rounded,
                                title: 'Dashboard',
                                larguraAtual: larguraAtual,
                                alphaTexto: alphaTexto,
                                estaCompacta: estaCompacta,
                              ),
                              _construirItemMenu(
                                index: 1,
                                icon: Icons.auto_awesome_outlined,
                                activeIcon: Icons.auto_awesome_rounded,
                                title: 'Recomendações',
                                larguraAtual: larguraAtual,
                                alphaTexto: alphaTexto,
                                estaCompacta: estaCompacta,
                              ),
                              _construirItemMenu(
                                index: 2,
                                icon: Icons.search_rounded,
                                activeIcon: Icons.search_rounded,
                                title: 'Buscar Editais',
                                larguraAtual: larguraAtual,
                                alphaTexto: alphaTexto,
                                estaCompacta: estaCompacta,
                              ),
                              const SizedBox(height: 14),
                              _construirRotuloSecao('GESTÃO', alphaTexto),
                              _construirItemMenu(
                                index: 3,
                                icon: Icons.filter_alt_outlined,
                                activeIcon: Icons.filter_alt_rounded,
                                title: 'Funil',
                                larguraAtual: larguraAtual,
                                alphaTexto: alphaTexto,
                                estaCompacta: estaCompacta,
                                badgeCount: widget.qtdFunil,
                              ),
                              _construirItemMenu(
                                index: 6,
                                icon: Icons.gavel_outlined,
                                activeIcon: Icons.gavel_rounded,
                                title: 'Sala de Disputa',
                                larguraAtual: larguraAtual,
                                alphaTexto: alphaTexto,
                                estaCompacta: estaCompacta,
                              ),
                              _construirItemMenu(
                                index: 4,
                                icon: Icons.calendar_month_outlined,
                                activeIcon: Icons.calendar_month_rounded,
                                title: 'Prazos',
                                larguraAtual: larguraAtual,
                                alphaTexto: alphaTexto,
                                estaCompacta: estaCompacta,
                                badgeCount: widget.qtdPrazosUrgentes,
                                badgeAlerta: widget.qtdPrazosUrgentes > 0,
                              ),
                              _construirItemMenu(
                                index: 5,
                                icon: Icons.description_outlined,
                                activeIcon: Icons.description_rounded,
                                title: 'Documentos',
                                larguraAtual: larguraAtual,
                                alphaTexto: alphaTexto,
                                estaCompacta: estaCompacta,
                                badgeCount: widget.qtdAlertasDocs,
                                badgeAlerta: widget.qtdAlertasDocs > 0,
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Card de status PNCP
                      _construirCardStatusPncp(
                        larguraAtual: larguraAtual,
                        alphaTexto: alphaTexto,
                        estaCompacta: estaCompacta,
                      ),
                      const SizedBox(height: 12),

                      SizedBox(
                        width: larguraAtual,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Divider(
                            color: Colors.white.withValues(alpha: 0.16),
                            thickness: 1,
                            height: 1,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _construirAcaoRodape(
                        key: const Key('sidebar_preferencias'),
                        icon: Icons.settings_outlined,
                        title: 'Preferências',
                        larguraAtual: larguraAtual,
                        alphaTexto: alphaTexto,
                        estaCompacta: estaCompacta,
                        onTap: widget.aoAbrirPreferencias,
                      ),
                      _construirAcaoRodape(
                        key: const Key('sidebar_sair'),
                        icon: Icons.logout_rounded,
                        title: 'Sair',
                        larguraAtual: larguraAtual,
                        alphaTexto: alphaTexto,
                        estaCompacta: estaCompacta,
                        onTap: widget.aoSair,
                      ),
                      const SizedBox(height: 18),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _construirRotuloSecao(String titulo, double alphaTexto) {
    return SizedBox(
      height: 24,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          Positioned(
            left: 22,
            width: 32,
            child: Opacity(
              opacity: (1.0 - alphaTexto * 1.4).clamp(0.0, 1.0),
              child: Divider(
                color: Colors.white.withValues(alpha: 0.18),
                height: 1,
                thickness: 1,
              ),
            ),
          ),
          Positioned(
            left: 26,
            child: Opacity(
              opacity: alphaTexto,
              child: Text(
                titulo,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.25,
                  color: Colors.white.withValues(alpha: 0.48),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirCardStatusPncp({
    required double larguraAtual,
    required double alphaTexto,
    required bool estaCompacta,
  }) {
    final altoContraste = acessibilidadeApp.altoContraste;
    const corAmareloHc = Color(0xFFFFFF00);
    final corStatus = altoContraste
        ? corAmareloHc
        : (widget.sincronizandoPncp
            ? const Color(0xFFFBBF24)
            : const Color(0xFF34D399));

    final labelPncp = widget.sincronizandoPncp
        ? 'Sincronizando licitações do PNCP'
        : 'Sincronizar licitações do PNCP agora';

    final card = Semantics(
      button: true,
      enabled: !widget.sincronizandoPncp,
      label: labelPncp,
      child: Tooltip(
        message: labelPncp,
        child: SizedBox(
          width: larguraAtual,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: widget.sincronizandoPncp ? null : widget.aoSincronizarPncp,
                borderRadius: BorderRadius.circular(10),
                hoverColor: altoContraste
                    ? const Color(0xFF000000)
                    : Colors.white.withValues(alpha: 0.10),
                focusColor: altoContraste
                    ? corAmareloHc.withValues(alpha: 0.20)
                    : Colors.white.withValues(alpha: 0.18),
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: altoContraste
                        ? const Color(0xFF000000)
                        : Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: altoContraste
                          ? corAmareloHc
                          : Colors.white.withValues(alpha: 0.14),
                      width: altoContraste ? 2 : 1,
                    ),
                  ),
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.centerLeft,
                  minWidth: _larguraExpandida - 24,
                  maxWidth: _larguraExpandida - 24,
                  child: Row(
                    children: [
                      SizedBox(
                        width: _larguraRecolhida - 24,
                        child: Center(
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              widget.sincronizandoPncp
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Icon(
                                      Icons.cloud_done_outlined,
                                      size: 20,
                                      color:
                                          Colors.white.withValues(alpha: 0.9),
                                    ),
                              Positioned(
                                right: -2,
                                top: -2,
                                child: Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: corStatus,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color:
                                            corStatus.withValues(alpha: 0.65),
                                        blurRadius: 5,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        child: Opacity(
                          opacity: alphaTexto,
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.sincronizandoPncp
                                          ? 'Sincronizando...'
                                          : 'Sincronizar PNCP',
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                      ),
                                    ),
                                    Text(
                                      'PNCP Online',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.white
                                            .withValues(alpha: 0.68),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: Icon(
                                  Icons.sync_rounded,
                                  size: 16,
                                  color: Colors.white.withValues(alpha: 0.8),
                                ),
                              ),
                            ],
                          ),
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
    ),
    ),
    );

    return card;
  }

  Widget _construirItemMenu({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String title,
    required double larguraAtual,
    required double alphaTexto,
    required bool estaCompacta,
    int badgeCount = 0,
    bool badgeAlerta = false,
  }) {
    final isSelected =
        widget.indiceSelecionado == index && !widget.exibindoDetalhes;
    final altoContraste = acessibilidadeApp.altoContraste;
    const corAmareloHc = Color(0xFFFFFF00);
    final labelItem = badgeCount > 0 ? '$title ($badgeCount)' : title;

    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Ir para $labelItem',
      child: Tooltip(
        message: estaCompacta ? labelItem : 'Abrir seção $title',
        child: SizedBox(
          width: larguraAtual,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2.5),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => widget.aoSelecionarItem(index),
                borderRadius: BorderRadius.circular(9),
                hoverColor: altoContraste
                    ? const Color(0xFF000000)
                    : Colors.white.withValues(alpha: 0.09),
                focusColor: altoContraste
                    ? corAmareloHc.withValues(alpha: 0.22)
                    : Colors.white.withValues(alpha: 0.18),
                splashColor: Colors.white.withValues(alpha: 0.14),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOut,
                  height: 44,
                  decoration: BoxDecoration(
                    color: altoContraste
                        ? const Color(0xFF000000)
                        : (isSelected
                            ? Colors.white.withValues(alpha: 0.15)
                            : Colors.transparent),
                    borderRadius: BorderRadius.circular(9),
                    border: altoContraste && isSelected
                        ? Border.all(color: corAmareloHc, width: 2)
                        : null,
                  ),
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.centerLeft,
                  minWidth: _larguraExpandida - 24,
                  maxWidth: _larguraExpandida - 24,
                  child: Row(
                    children: [
                      // Faixa fixa de 52px (= 76 - 24): ícone sempre ancorado sem mexer!
                      SizedBox(
                        width: _larguraRecolhida - 24,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Positioned(
                              left: 5,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                width: 3,
                                height: isSelected ? 18 : 0,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Icon(
                                  isSelected ? activeIcon : icon,
                                  color: isSelected
                                      ? Colors.white
                                      : const Color(0xFFD6E6FF),
                                  size: 20,
                                ),
                                if (badgeCount > 0 && estaCompacta)
                                  Positioned(
                                    right: -4,
                                    top: -3,
                                    child: Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: badgeAlerta
                                            ? const Color(0xFFFBBF24)
                                            : const Color(0xFF60A5FA),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Opacity(
                          opacity: alphaTexto,
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  title,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: isSelected
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: isSelected
                                        ? Colors.white
                                        : const Color(0xFFD6E6FF),
                                    letterSpacing: 0.1,
                                  ),
                                ),
                              ),
                              if (badgeCount > 0)
                                Padding(
                                  padding: const EdgeInsets.only(right: 12),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: badgeAlerta
                                          ? const Color(0xFFF59E0B)
                                              .withValues(alpha: 0.25)
                                          : Colors.white
                                              .withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(999),
                                      border: badgeAlerta
                                          ? Border.all(
                                              color: const Color(0xFFFBBF24)
                                                  .withValues(alpha: 0.55),
                                            )
                                          : null,
                                    ),
                                    child: Text(
                                      '$badgeCount',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: badgeAlerta
                                            ? const Color(0xFFFDE68A)
                                            : Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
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
    ),
    ),
    );
  }

  Widget _construirAcaoRodape({
    Key? key,
    required IconData icon,
    required String title,
    required double larguraAtual,
    required double alphaTexto,
    required bool estaCompacta,
    required VoidCallback? onTap,
  }) {
    final altoContraste = acessibilidadeApp.altoContraste;
    const corAmareloHc = Color(0xFFFFFF00);

    return Semantics(
      button: true,
      label: title,
      child: Tooltip(
        message: title,
        child: SizedBox(
          width: larguraAtual,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: key,
                onTap: onTap,
                borderRadius: BorderRadius.circular(9),
                hoverColor: altoContraste
                    ? const Color(0xFF000000)
                    : Colors.white.withValues(alpha: 0.09),
                focusColor: altoContraste
                    ? corAmareloHc.withValues(alpha: 0.22)
                    : Colors.white.withValues(alpha: 0.18),
                splashColor: Colors.white.withValues(alpha: 0.14),
                child: SizedBox(
                  height: 44,
                  child: ClipRect(
                    child: OverflowBox(
                      alignment: Alignment.centerLeft,
                      minWidth: _larguraExpandida - 24,
                      maxWidth: _larguraExpandida - 24,
                      child: Row(
                        children: [
                          SizedBox(
                            width: _larguraRecolhida - 24,
                            child: Center(
                              child: Icon(
                                icon,
                                color: altoContraste
                                    ? corAmareloHc
                                    : const Color(0xFFD6E6FF),
                                size: 19,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Opacity(
                              opacity: alphaTexto,
                              child: Text(
                                title,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: altoContraste
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                  color: altoContraste
                                      ? Colors.white
                                      : const Color(0xFFD6E6FF),
                                ),
                              ),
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
        ),
      ),
    );
  }
}
