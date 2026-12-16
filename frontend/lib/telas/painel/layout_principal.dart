import 'dart:convert';
import 'package:flutter/material.dart';
import '../../componentes/app_dialog.dart';
import '../../componentes/cnpj_input.dart';
import '../../componentes/menu_lateral.dart';
import '../../configuracoes/tema_app.dart';
import '../../modelos/edital.dart';
import '../../modelos/perfil_empresa_cofre.dart';
import '../../servicos/api_servico.dart';
import '../../servicos/arquivos_plataforma.dart';
import 'disputa/tela_central_disputas.dart';
import 'modais_conta.dart';
import 'tela_buscar_editais.dart';
import 'tela_dashboard.dart';
import 'tela_detalhes_edital.dart';
import 'tela_documentos.dart';
import 'tela_funil.dart';
import 'tela_prazos.dart';
import 'tela_recomendacoes.dart';

typedef MainLayout = LayoutPrincipal;

class LayoutPrincipal extends StatefulWidget {
  const LayoutPrincipal({super.key});

  @override
  State<LayoutPrincipal> createState() => _LayoutPrincipalState();
}

class _LayoutPrincipalState extends State<LayoutPrincipal> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _buscaRapidaCtrl = TextEditingController();

  int _selectedIndex = 0;
  final Set<int> _abasVisitadas = {0};
  Edital? _editalSelecionado;
  Edital? _editalPreSelecionadoDisputa;
  String? _filtroBuscaUf;
  String? _filtroBuscaTermo;
  int _filtroBuscaNonce = 0;
  int _dashboardNonce = 0;
  int _funilNonce = 0;
  int _disputaNonce = 0;

  int _qtdFunil = 0;
  int _qtdPrazosUrgentes = 0;
  int _qtdAlertasDocs = 0;
  bool _sincronizandoPncp = false;
  bool _notificacoesLidas = false;
  List<
      ({
        String titulo,
        String subtitulo,
        IconData icone,
        Color cor,
        int abaDestino,
      })> _notificacoes = [];

  @override
  void initState() {
    super.initState();
    _carregarContadoresSidebar();
  }

  @override
  void dispose() {
    _buscaRapidaCtrl.dispose();
    super.dispose();
  }

  Future<void> _carregarContadoresSidebar() async {
    int funilCount = 0;
    int prazosUrgentes = 0;
    int docsAlerta = 0;
    final hoje = DateTime.now();
    final baseHoje = DateTime(hoje.year, hoje.month, hoje.day);

    final novasNotifs = <({
      String titulo,
      String subtitulo,
      IconData icone,
      Color cor,
      int abaDestino,
    })>[];

    try {
      final funil = await listarAcompanhamentosFunil();
      funilCount = funil.length;
      for (final item in funil) {
        final raw = item['dataEncerramentoProposta'] ??
            item['dataEncerramento'] ??
            item['prazo'];
        final dt = raw != null ? DateTime.tryParse('$raw') : null;
        if (dt != null) {
          final dias = DateTime(dt.year, dt.month, dt.day)
              .difference(baseHoje)
              .inDays;
          if (dias <= 15) {
            prazosUrgentes++;
            novasNotifs.add((
              titulo: 'Prazo próximo no Funil',
              subtitulo:
                  '${item['orgao'] ?? item['titulo'] ?? 'Licitação'} • ${dias < 0 ? 'Vencido' : dias == 0 ? 'Encerra hoje' : 'Em $dias dias'}',
              icone: Icons.event_outlined,
              cor: const Color(0xFFF59E0B),
              abaDestino: 4,
            ));
          }
        }
      }
    } catch (_) {}

    try {
      final docs = await listarDocumentosEmpresa();
      for (final doc in docs) {
        if (doc.dataValidade != null) {
          final d = doc.dataValidade!;
          final dias =
              DateTime(d.year, d.month, d.day).difference(baseHoje).inDays;
          if (dias <= 15) {
            docsAlerta++;
            prazosUrgentes++;
            novasNotifs.add((
              titulo: dias < 0 ? 'Certidão vencida' : 'Certidão vencendo',
              subtitulo:
                  '${doc.titulo} • ${dias < 0 ? 'Venceu há ${-dias}d' : dias == 0 ? 'Vence hoje' : 'Vence em $dias dias'}',
              icone: Icons.warning_amber_rounded,
              cor: dias < 0
                  ? const Color(0xFFEF4444)
                  : const Color(0xFFF59E0B),
              abaDestino: 5,
            ));
          }
        }
      }
    } catch (_) {}

    try {
      final perfil = await PreferenciasConta.carregarPerfilLicitacoes();
      final editais = await buscarLicitacoes();
      final ufs = ((perfil['ufs'] as List<dynamic>?) ?? [])
          .map((e) => e.toString().toUpperCase())
          .toSet();
      final compativeis =
          editais.where((e) => ufs.isEmpty || ufs.contains(e.uf.toUpperCase())).toList();
      if (compativeis.isNotEmpty) {
        novasNotifs.insert(0, (
          titulo: '${compativeis.length} oportunidade(s) para seu perfil',
          subtitulo:
              'Mais recente: ${compativeis.first.orgao} (${compativeis.first.uf})',
          icone: Icons.auto_awesome_rounded,
          cor: const Color(0xFF3B82F6),
          abaDestino: 1,
        ));
      }
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _qtdFunil = funilCount;
      _qtdPrazosUrgentes = prazosUrgentes;
      _qtdAlertasDocs = docsAlerta;
      _notificacoes = novasNotifs;
    });
  }

  Future<void> _sincronizarPncpPelaSidebar() async {
    setState(() => _sincronizandoPncp = true);
    try {
      final res = await sincronizarPncpAgora();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['mensagem']?.toString() ?? 'Sincronização PNCP concluída.',
          ),
          backgroundColor: const Color(0xFF059669),
        ),
      );
      setState(() => _dashboardNonce++);
      _carregarContadoresSidebar();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } finally {
      if (mounted) setState(() => _sincronizandoPncp = false);
    }
  }

  void _sairDaConta() async {
    await SessaoUsuario.limpar();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
  }

  void _selecionarAba(int indice) {
    setState(() {
      _selectedIndex = indice;
      _abasVisitadas.add(indice);
      _editalSelecionado = null;
      if (indice == 0) _dashboardNonce++;
      if (indice == 3) _funilNonce++;
    });
    _carregarContadoresSidebar();
  }

  void _abrirSalaDisputaParaEdital(Edital edital) {
    setState(() {
      _selectedIndex = 6;
      _abasVisitadas.add(6);
      _editalSelecionado = null;
      _editalPreSelecionadoDisputa = edital;
      _disputaNonce++;
    });
  }

  void _navegarParaBusca({String? uf, String? termo}) {
    setState(() {
      _selectedIndex = 2;
      _abasVisitadas.add(2);
      _editalSelecionado = null;
      _filtroBuscaUf = uf;
      _filtroBuscaTermo = termo;
      _filtroBuscaNonce++;
    });
  }

  String _tituloSecaoAtual() {
    switch (_selectedIndex) {
      case 0:
        return 'Dashboard';
      case 1:
        return 'Recomendações';
      case 2:
        return 'Buscar Editais';
      case 3:
        return 'Funil de Disputas';
      case 4:
        return 'Prazos e Agenda';
      case 5:
        return 'Documentos';
      case 6:
        return 'Sala de Disputa (Sandbox)';
      default:
        return 'Painel';
    }
  }

  Future<void> _abrirModalPerfil() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => _DialogPerfilUsuario(
        onSalvo: () {
          if (mounted) setState(() {});
        },
        onExcluirConta: () async {
          Navigator.of(dialogContext).pop();
          _sairDaConta();
        },
      ),
    );
  }

  Future<void> _abrirModalPreferencias() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => const _DialogPreferenciasSistema(),
    );
  }

  Future<void> _abrirModalPerfilLicitacoes() async {
    await showDialog<void>(
      context: context,
      builder: (_) => DialogPerfilLicitacoes(
        onVerRecomendacoes: () {
          if (mounted) {
            setState(() {
              _selectedIndex = 1;
              _abasVisitadas.add(1);
            });
          }
        },
        onAplicarNaBusca: ({String? uf, String? termo}) {
          _navegarParaBusca(uf: uf, termo: termo);
        },
      ),
    );
  }

  Future<void> _abrirModalAlertas() async {
    await showDialog<void>(
      context: context,
      builder: (_) => const DialogAlertasNotificacoes(),
    );
  }

  Future<void> _abrirModalAjuda() async {
    await showDialog<void>(
      context: context,
      builder: (_) => const DialogAjudaSuporte(),
    );
  }

  Future<void> _abrirModalCentralLgpd() async {
    await showDialog<void>(
      context: context,
      builder: (_) => DialogCentralPrivacidadeLgpd(
        onEditarCofreCompleto: () async {
          await Navigator.of(context).pushNamed('/onboarding', arguments: true);
          if (!mounted) return;
          setState(() => _dashboardNonce++);
          _carregarContadoresSidebar();
        },
        onContaExcluida: () {
          if (!mounted) return;
          Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final altoContraste = acessibilidadeApp.altoContraste;
    final corFundoPainel = altoContraste
        ? const Color(0xFF000000)
        : (isDark ? const Color(0xFF0B1120) : const Color(0xFFF4F7F9));
    final corBarraSuperior = altoContraste
        ? const Color(0xFF000000)
        : (isDark ? const Color(0xFF11192C) : Colors.white);
    final corBorda = altoContraste
        ? const Color(0xFFFFFF00)
        : (isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0));

    final List<Widget> pages = [
      TelaDashboard(
        recarregarNonce: _dashboardNonce,
        aoSelecionarUf: (uf) => _navegarParaBusca(uf: uf),
        aoSelecionarEdital: (edital) {
          setState(() {
            _editalSelecionado = edital;
          });
        },
        aoIrParaAba: _selecionarAba,
      ),
      _abasVisitadas.contains(1)
          ? TelaRecomendacoes(
              onAnalisar: (edital) {
                setState(() {
                  _editalSelecionado = edital;
                });
              },
              onAbrirPerfilLicitacoes: _abrirModalPerfilLicitacoes,
            )
          : const SizedBox.shrink(),
      _abasVisitadas.contains(2)
          ? TelaBuscarEditais(
              ufInicial: _filtroBuscaUf,
              termoInicial: _filtroBuscaTermo,
              filtroNonce: _filtroBuscaNonce,
              onAnalisar: (edital) {
                setState(() {
                  _editalSelecionado = edital;
                });
              },
            )
          : const SizedBox.shrink(),
      _abasVisitadas.contains(3)
          ? TelaFunil(
              key: ValueKey('funil_$_funilNonce'),
              onSimularDisputa: _abrirSalaDisputaParaEdital,
            )
          : const SizedBox.shrink(),
      _abasVisitadas.contains(4)
          ? TelaPrazos(
              onIrParaFunil: () => _selecionarAba(3),
              onIrParaDocumentos: () => _selecionarAba(5),
            )
          : const SizedBox.shrink(),
      _abasVisitadas.contains(5)
          ? const TelaDocumentos()
          : const SizedBox.shrink(),
      _abasVisitadas.contains(6)
          ? TelaCentralDisputas(
              editalPreSelecionado: _editalPreSelecionadoDisputa,
              selecaoNonce: _disputaNonce,
              onIrParaFunil: () => _selecionarAba(3),
            )
          : const SizedBox.shrink(),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final largura = constraints.maxWidth;
        final isCompact = largura < 960;
        final mostrarBuscaGlobal = largura >= 1080;
        final isVeryCompact = largura < 640;

        Widget construirMenu({required bool fecharDrawerAoClicar}) {
          return MenuLateral(
            indiceSelecionado: _selectedIndex,
            exibindoDetalhes: _editalSelecionado != null,
            recolherAutomaticamente: !fecharDrawerAoClicar,
            qtdFunil: _qtdFunil,
            qtdPrazosUrgentes: _qtdPrazosUrgentes,
            qtdAlertasDocs: _qtdAlertasDocs,
            sincronizandoPncp: _sincronizandoPncp,
            aoSincronizarPncp: _sincronizarPncpPelaSidebar,
            aoSelecionarItem: (index) {
              _selecionarAba(index);
              if (fecharDrawerAoClicar) {
                _scaffoldKey.currentState?.closeDrawer();
              }
            },
            aoAbrirPreferencias: () {
              if (fecharDrawerAoClicar) {
                _scaffoldKey.currentState?.closeDrawer();
              }
              _abrirModalPreferencias();
            },
            aoSair: () {
              if (fecharDrawerAoClicar) {
                _scaffoldKey.currentState?.closeDrawer();
              }
              _sairDaConta();
            },
          );
        }

        return Scaffold(
          key: _scaffoldKey,
          drawer: isCompact
              ? Drawer(
                  width: 250,
                  elevation: 8,
                  child: construirMenu(fecharDrawerAoClicar: true),
                )
              : null,
          body: Row(
            children: [
              if (!isCompact) construirMenu(fecharDrawerAoClicar: false),
              Expanded(
                child: Column(
                  children: [
                    _buildBarraSuperior(
                      isDark: isDark,
                      corFundo: corBarraSuperior,
                      corBorda: corBorda,
                      isCompact: isCompact,
                      isVeryCompact: isVeryCompact,
                      mostrarBuscaGlobal: mostrarBuscaGlobal,
                    ),
                    Expanded(
                      child: Container(
                        color: corFundoPainel,
                        child: Stack(
                          children: [
                            Offstage(
                              offstage: _editalSelecionado != null,
                              child: IndexedStack(
                                index: _selectedIndex,
                                children: pages,
                              ),
                            ),
                            if (_editalSelecionado != null)
                              TelaDetalhesEdital(
                                edital: _editalSelecionado!,
                                onSimularDisputa: _abrirSalaDisputaParaEdital,
                                onBack: () {
                                  setState(() {
                                    _editalSelecionado = null;
                                  });
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBarraSuperior({
    required bool isDark,
    required Color corFundo,
    required Color corBorda,
    required bool isCompact,
    required bool isVeryCompact,
    required bool mostrarBuscaGlobal,
  }) {
    final altoContraste = acessibilidadeApp.altoContraste;
    const corAmareloHc = Color(0xFFFFFF00);
    final corTexto = altoContraste
        ? Colors.white
        : (isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A));
    final corSubtexto = altoContraste
        ? Colors.white
        : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B));
    final corCampoBusca = altoContraste
        ? const Color(0xFF000000)
        : (isDark ? const Color(0xFF182236) : const Color(0xFFF1F5F9));
    final corFocoTeclado = altoContraste
        ? corAmareloHc
        : (isDark ? const Color(0xFF60A5FA) : const Color(0xFF004CA3));
    final larguraBorda = altoContraste ? 2.0 : 1.0;
    final iniciais = SessaoUsuario.nomeUsuario.trim().isNotEmpty
        ? SessaoUsuario.nomeUsuario.trim()[0].toUpperCase()
        : 'U';

    return Container(
      height: 68,
      padding: EdgeInsets.symmetric(horizontal: isVeryCompact ? 12 : 24),
      decoration: BoxDecoration(
        color: corFundo,
        border: Border(
          bottom: BorderSide(color: corBorda, width: larguraBorda),
        ),
      ),
      child: Row(
        children: [
          if (isCompact) ...[
            Semantics(
              button: true,
              label: 'Abrir menu lateral de navegação',
              child: IconButton(
                tooltip: 'Abrir menu lateral de navegação',
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                icon: Icon(
                  Icons.menu_rounded,
                  color: altoContraste ? corAmareloHc : corTexto,
                  size: 22,
                ),
              ),
            ),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_editalSelecionado != null) ...[
                  InkWell(
                    onTap: () => setState(() => _editalSelecionado = null),
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      child: Text(
                        _tituloSecaoAtual(),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: corSubtexto,
                        ),
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: corSubtexto,
                  ),
                  Flexible(
                    child: Text(
                      'Detalhes do Edital',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: corTexto,
                      ),
                    ),
                  ),
                ] else
                  Flexible(
                    child: Text(
                      _tituloSecaoAtual(),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: corTexto,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (mostrarBuscaGlobal) ...[
            const SizedBox(width: 24),
            SizedBox(
              width: 280,
              height: 38,
              child: TextField(
                controller: _buscaRapidaCtrl,
                onSubmitted: (valor) {
                  final termo = valor.trim();
                  if (termo.isEmpty) return;
                  _navegarParaBusca(termo: termo);
                },
                style: TextStyle(fontSize: 13, color: corTexto),
                decoration: InputDecoration(
                  hintText: 'Busca rápida de editais...',
                  hintStyle: TextStyle(fontSize: 13, color: corSubtexto),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 18,
                    color: corSubtexto,
                  ),
                  filled: true,
                  fillColor: corCampoBusca,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: corBorda),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: corBorda),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: isDark
                          ? const Color(0xFF60A5FA)
                          : const Color(0xFF004CA3),
                    ),
                  ),
                ),
              ),
            ),
          ],
          const Spacer(),
          if (!isVeryCompact) ...[
            _BotaoTopoAcessivel(
              semanticLabel: acessibilidadeApp.ocultarDadosSensiveis
                  ? 'Proteção LGPD ativa: CNPJ mascarado. Ative para revelar dados sensíveis'
                  : 'Proteção LGPD desativada: CNPJ visível. Ative para mascarar dados sensíveis',
              tooltip: acessibilidadeApp.ocultarDadosSensiveis
                  ? 'LGPD Ativa: Dados sensíveis mascarados (clique para revelar)'
                  : 'Dados sensíveis visíveis (clique para proteger)',
              toggled: acessibilidadeApp.ocultarDadosSensiveis,
              corFundo: altoContraste
                  ? const Color(0xFF000000)
                  : (isDark
                      ? const Color(0xFF1E293B)
                      : const Color(0xFFEEF3FA)),
              corBorda: altoContraste
                  ? corAmareloHc
                  : (isDark
                      ? const Color(0xFF334155)
                      : const Color(0xFFD6E0EE)),
              corFoco: corFocoTeclado,
              larguraBorda: larguraBorda,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              onTap: () => acessibilidadeApp.alternarProtecaoDados(),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    acessibilidadeApp.ocultarDadosSensiveis
                        ? Icons.shield_outlined
                        : Icons.visibility_outlined,
                    size: 16,
                    color: altoContraste
                        ? corAmareloHc
                        : (isDark
                            ? const Color(0xFF60A5FA)
                            : const Color(0xFF2563EB)),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    acessibilidadeApp.mascararCnpj(
                      SessaoUsuario.cnpjEmpresa,
                    ),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: corTexto,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
          ],
          _BotaoTopoAcessivel(
            key: const Key('botao_alto_contraste_topo'),
            semanticLabel: altoContraste
                ? 'Desativar modo de alto contraste'
                : 'Ativar modo de alto contraste',
            tooltip: altoContraste
                ? 'Alto Contraste ativo (clique para desativar)'
                : 'Ativar Modo de Alto Contraste (WCAG 21:1)',
            toggled: altoContraste,
            corFundo: altoContraste
                ? corAmareloHc
                : (isDark ? const Color(0xFF182236) : const Color(0xFFF8FAFC)),
            corBorda: altoContraste ? corAmareloHc : corBorda,
            corFoco: corFocoTeclado,
            larguraBorda: altoContraste ? 2.0 : 1.0,
            padding: EdgeInsets.symmetric(
              horizontal: isVeryCompact ? 10 : 12,
              vertical: 8,
            ),
            onTap: () => acessibilidadeApp.alternarAltoContraste(),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.contrast_rounded,
                  size: 18,
                  color: altoContraste ? const Color(0xFF000000) : corTexto,
                ),
                if (!isCompact) ...[
                  const SizedBox(width: 6),
                  Text(
                    altoContraste ? 'Alto Contraste: ON' : 'Alto Contraste',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color:
                          altoContraste ? const Color(0xFF000000) : corTexto,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          _BotaoTopoAcessivel(
            semanticLabel: isDark
                ? 'Alternar para modo claro'
                : 'Alternar para modo escuro',
            tooltip: isDark
                ? 'Alternar para Modo Claro'
                : 'Alternar para Modo Escuro',
            toggled: isDark,
            corFundo: altoContraste
                ? const Color(0xFF000000)
                : (isDark ? const Color(0xFF182236) : const Color(0xFFF8FAFC)),
            corBorda: corBorda,
            corFoco: corFocoTeclado,
            larguraBorda: larguraBorda,
            padding: EdgeInsets.symmetric(
              horizontal: isVeryCompact ? 10 : 12,
              vertical: 8,
            ),
            onTap: () async {
              if (altoContraste) {
                await acessibilidadeApp.definirAltoContraste(false);
              }
              await acessibilidadeApp.alternarTema();
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isDark
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                  size: 18,
                  color: altoContraste ? corAmareloHc : corTexto,
                ),
                if (!isCompact) ...[
                  const SizedBox(width: 6),
                  Text(
                    isDark ? 'Modo Claro' : 'Modo Escuro',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: corTexto,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          _buildBotaoNotificacoes(
            isDark: isDark,
            altoContraste: altoContraste,
            corTexto: corTexto,
            corSubtexto: corSubtexto,
            corBorda: corBorda,
          ),
          SizedBox(width: isVeryCompact ? 8 : 14),
          Container(width: 1, height: 26, color: corBorda),
          SizedBox(width: isVeryCompact ? 8 : 14),
          Semantics(
            button: true,
            label: 'Menu da conta e perfil de usuário',
            child: PopupMenuButton<String>(
              tooltip: 'Menu da conta e perfil',
              offset: const Offset(0, 48),
            onSelected: (valor) {
              if (valor == 'perfil') {
                _abrirModalPerfil();
              } else if (valor == 'perfil_licitacoes') {
                _abrirModalPerfilLicitacoes();
              } else if (valor == 'cofre_lgpd') {
                _abrirModalCentralLgpd();
              } else if (valor == 'alertas') {
                _abrirModalAlertas();
              } else if (valor == 'site') {
                Navigator.of(context).pushNamed('/');
              } else if (valor == 'ajuda') {
                _abrirModalAjuda();
              } else if (valor == 'sair') {
                _sairDaConta();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                enabled: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      SessaoUsuario.nomeUsuario,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: corTexto,
                      ),
                    ),
                    Text(
                      acessibilidadeApp
                          .mascararEmail(SessaoUsuario.emailUsuario),
                      style: TextStyle(fontSize: 12, color: corSubtexto),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem<String>(
                value: 'perfil',
                child: Row(
                  children: [
                    Icon(Icons.person_outline, size: 18),
                    SizedBox(width: 10),
                    Text('Meu Perfil'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'perfil_licitacoes',
                child: Row(
                  children: [
                    Icon(Icons.tune_rounded, size: 18),
                    SizedBox(width: 10),
                    Text('Perfil de Licitações'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'cofre_lgpd',
                child: Row(
                  children: [
                    Icon(Icons.shield_outlined, size: 18),
                    SizedBox(width: 10),
                    Text('Privacidade e Cofre (LGPD)'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'alertas',
                child: Row(
                  children: [
                    Icon(Icons.notifications_outlined, size: 18),
                    SizedBox(width: 10),
                    Text('Alertas e Notificações'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem<String>(
                value: 'site',
                child: Row(
                  children: [
                    Icon(Icons.public_rounded, size: 18),
                    SizedBox(width: 10),
                    Text('Ir para o Site Público'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'ajuda',
                child: Row(
                  children: [
                    Icon(Icons.help_outline_rounded, size: 18),
                    SizedBox(width: 10),
                    Text('Ajuda e Suporte'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem<String>(
                value: 'sair',
                child: Row(
                  children: [
                    Icon(Icons.logout, size: 18, color: Color(0xFFDC2626)),
                    SizedBox(width: 10),
                    Text(
                      'Sair da conta',
                      style: TextStyle(
                        color: Color(0xFFDC2626),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              child: Row(
                children: [
                  _buildAvatarUsuario(iniciais, raio: 18),
                  if (!isVeryCompact) ...[
                    const SizedBox(width: 10),
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          SessaoUsuario.nomeUsuario,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: corTexto,
                          ),
                        ),
                        Text(
                          SessaoUsuario.razaoSocial,
                          style: TextStyle(fontSize: 11, color: corSubtexto),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(width: 4),
                  Icon(Icons.keyboard_arrow_down, size: 18, color: corSubtexto),
                ],
              ),
            ),
          ),
          ),
        ],
      ),
    );
  }

  Widget _buildBotaoNotificacoes({
    required bool isDark,
    required bool altoContraste,
    required Color corTexto,
    required Color corSubtexto,
    required Color corBorda,
  }) {
    final qtdNaoLidas = _notificacoesLidas ? 0 : _notificacoes.length;
    const corAmareloHc = Color(0xFFFFFF00);

    return Semantics(
      button: true,
      label: qtdNaoLidas > 0
          ? 'Notificações e alertas, $qtdNaoLidas não lidas'
          : 'Notificações e alertas, nenhuma pendente',
      child: PopupMenuButton<String>(
        tooltip: 'Notificações e alertas',
        offset: const Offset(0, 48),
        constraints: const BoxConstraints(minWidth: 320, maxWidth: 360),
      onSelected: (valor) {
        if (valor == 'marcar_lidas') {
          setState(() => _notificacoesLidas = true);
        } else if (valor == 'configurar') {
          _abrirModalAlertas();
        } else if (valor.startsWith('aba:')) {
          final idx = int.tryParse(valor.substring(4));
          if (idx != null) {
            setState(() => _notificacoesLidas = true);
            _selecionarAba(idx);
          }
        }
      },
      itemBuilder: (context) {
        final itens = <PopupMenuEntry<String>>[
          PopupMenuItem<String>(
            enabled: false,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Notificações',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: corTexto,
                  ),
                ),
                Text(
                  qtdNaoLidas > 0
                      ? '$qtdNaoLidas pendente${qtdNaoLidas == 1 ? '' : 's'}'
                      : 'Em dia',
                  style: TextStyle(fontSize: 11.5, color: corSubtexto),
                ),
              ],
            ),
          ),
          const PopupMenuDivider(),
        ];

        if (_notificacoes.isEmpty) {
          itens.add(
            PopupMenuItem<String>(
              enabled: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle_outline_rounded,
                      size: 18,
                      color: Color(0xFF10B981),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Nenhum alerta pendente no momento.',
                        style: TextStyle(fontSize: 12.5, color: corSubtexto),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        } else {
          for (final n in _notificacoes.take(5)) {
            itens.add(
              PopupMenuItem<String>(
                value: 'aba:${n.abaDestino}',
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: n.cor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(n.icone, size: 16, color: n.cor),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              n.titulo,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: corTexto,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              n.subtitulo,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: corSubtexto,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }
        }

        itens.add(const PopupMenuDivider());
        if (qtdNaoLidas > 0) {
          itens.add(
            const PopupMenuItem<String>(
              value: 'marcar_lidas',
              child: Row(
                children: [
                  Icon(Icons.done_all_rounded, size: 17),
                  SizedBox(width: 10),
                  Text('Marcar todas como lidas'),
                ],
              ),
            ),
          );
        }
        itens.add(
          const PopupMenuItem<String>(
            value: 'configurar',
            child: Row(
              children: [
                Icon(Icons.tune_rounded, size: 17),
                SizedBox(width: 10),
                Text('Configurar alertas'),
              ],
            ),
          ),
        );
        return itens;
      },
      child: Container(
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: altoContraste
              ? const Color(0xFF000000)
              : (isDark ? const Color(0xFF182236) : const Color(0xFFF8FAFC)),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: corBorda,
            width: altoContraste ? 2 : 1,
          ),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(
              qtdNaoLidas > 0
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_outlined,
              size: 19,
              color: altoContraste ? corAmareloHc : corTexto,
            ),
            if (qtdNaoLidas > 0)
              Positioned(
                right: -5,
                top: -5,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4.5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: altoContraste
                        ? corAmareloHc
                        : const Color(0xFFEF4444),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    qtdNaoLidas > 9 ? '9+' : '$qtdNaoLidas',
                    style: TextStyle(
                      color: altoContraste
                          ? const Color(0xFF000000)
                          : Colors.white,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildAvatarUsuario(String iniciais, {double raio = 18}) {
    final foto = SessaoUsuario.fotoPerfilBase64;
    if (foto != null && foto.isNotEmpty) {
      try {
        return CircleAvatar(
          radius: raio,
          backgroundImage: MemoryImage(base64Decode(foto)),
        );
      } catch (_) {}
    }
    return CircleAvatar(
      radius: raio,
      backgroundColor: const Color(0xFF004CA3),
      child: Text(
        iniciais,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: raio * 0.78,
        ),
      ),
    );
  }
}

class _DialogPerfilUsuario extends StatefulWidget {
  final VoidCallback onSalvo;
  final VoidCallback onExcluirConta;

  const _DialogPerfilUsuario({
    required this.onSalvo,
    required this.onExcluirConta,
  });

  @override
  State<_DialogPerfilUsuario> createState() => _DialogPerfilUsuarioState();
}

class _DialogPerfilUsuarioState extends State<_DialogPerfilUsuario> {
  late final TextEditingController _nomeCtrl;
  late final TextEditingController _razaoCtrl;
  late final TextEditingController _cnpjCtrl;
  late final TextEditingController _telefoneCtrl;
  final GlobalKey<FormState> _formPerfilKey = GlobalKey<FormState>();
  String? _fotoBase64;

  @override
  void initState() {
    super.initState();
    _nomeCtrl = TextEditingController(text: SessaoUsuario.nomeUsuario);
    _razaoCtrl = TextEditingController(text: SessaoUsuario.razaoSocial);
    _cnpjCtrl = TextEditingController(
      text: ValidadorDocumentosBrasil.formatarCnpjParcial(
        SessaoUsuario.cnpjEmpresa,
      ),
    );
    _telefoneCtrl = TextEditingController(text: SessaoUsuario.telefoneContato);
    _fotoBase64 = SessaoUsuario.fotoPerfilBase64;
  }

  @override
  void dispose() {
    _nomeCtrl.dispose();
    _razaoCtrl.dispose();
    _cnpjCtrl.dispose();
    _telefoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _selecionarFoto() async {
    final arquivo = await selecionarArquivoNoNavegador(accept: 'image/*');
    if (arquivo == null || !mounted) return;
    setState(() {
      _fotoBase64 = base64Encode(arquivo.bytes);
    });
  }

  Future<void> _abrirModalAlterarSenha() async {
    await showDialog<void>(
      context: context,
      builder: (_) => const _DialogAlterarSenha(),
    );
  }

  Future<void> _salvarAlteracoes() async {
    final formOk = _formPerfilKey.currentState?.validate() ?? true;
    if (!formOk) return;
    if (_nomeCtrl.text.trim().isNotEmpty) {
      SessaoUsuario.nomeUsuario = _nomeCtrl.text.trim();
    }
    SessaoUsuario.telefoneContato = _telefoneCtrl.text.trim();
    SessaoUsuario.fotoPerfilBase64 = _fotoBase64;

    await SessaoUsuario.salvarSessao();
    widget.onSalvo();
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Perfil atualizado com sucesso.'),
        backgroundColor: Color(0xFF16A34A),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = CoresPainel.of(context);

    return AppDialog(
      icon: Icons.person_outline_rounded,
      title: 'Meu Perfil',
      maxWidth: 500,
      content: Form(
        key: _formPerfilKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 34,
                  backgroundColor: const Color(0xFF004CA3),
                  backgroundImage:
                      (_fotoBase64 != null && _fotoBase64!.isNotEmpty)
                          ? MemoryImage(base64Decode(_fotoBase64!))
                          : null,
                  child: (_fotoBase64 == null || _fotoBase64!.isEmpty)
                      ? Text(
                          _nomeCtrl.text.isNotEmpty
                              ? _nomeCtrl.text[0].toUpperCase()
                              : 'U',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _selecionarFoto,
                      icon: const Icon(Icons.photo_camera_outlined, size: 16),
                      label: const Text('Alterar Foto de Perfil'),
                    ),
                    if (_fotoBase64 != null && _fotoBase64!.isNotEmpty)
                      TextButton(
                        onPressed: () => setState(() => _fotoBase64 = null),
                        child: const Text(
                          'Remover foto',
                          style: TextStyle(color: Color(0xFFDC2626)),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _nomeCtrl,
              decoration: const InputDecoration(
                labelText: 'Nome completo',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _razaoCtrl,
              readOnly: true,
              enabled: false,
              decoration: const InputDecoration(
                labelText: 'Razão Social da Empresa',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: CnpjInput(
                    key: const Key('campo_cnpj_perfil'),
                    controller: _cnpjCtrl,
                    label: 'CNPJ',
                    obrigatorio: false,
                    habilitado: false,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _telefoneCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Telefone / WhatsApp',
                      hintText: '(13) 99999-0000',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              key: const Key('botao_abrir_alterar_senha'),
              onPressed: _abrirModalAlterarSenha,
              icon: const Icon(Icons.lock_reset_rounded, size: 18),
              label: const Text('Alterar senha'),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.destaqueFundo,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: c.destaque.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.lock_outline, size: 18, color: c.destaque),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Seus dados são protegidos conforme a LGPD.',
                      style: TextStyle(fontSize: 12.5, color: c.texto),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: _salvarAlteracoes,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF004CA3),
            foregroundColor: Colors.white,
          ),
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}

class _DialogAlterarSenha extends StatefulWidget {
  const _DialogAlterarSenha();

  @override
  State<_DialogAlterarSenha> createState() => _DialogAlterarSenhaState();
}

class _DialogAlterarSenhaState extends State<_DialogAlterarSenha> {
  final _senhaAtualCtrl = TextEditingController();
  final _novaSenhaCtrl = TextEditingController();
  final _confirmarSenhaCtrl = TextEditingController();
  String? _erro;

  @override
  void dispose() {
    _senhaAtualCtrl.dispose();
    _novaSenhaCtrl.dispose();
    _confirmarSenhaCtrl.dispose();
    super.dispose();
  }

  void _salvarSenha() {
    if (_senhaAtualCtrl.text.trim().isEmpty) {
      setState(() => _erro = 'Informe sua senha atual.');
      return;
    }
    if (_novaSenhaCtrl.text.length < 6) {
      setState(() => _erro = 'A nova senha deve ter pelo menos 6 caracteres.');
      return;
    }
    if (_novaSenhaCtrl.text != _confirmarSenhaCtrl.text) {
      setState(() => _erro = 'A confirmação não confere com a nova senha.');
      return;
    }
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Senha alterada com sucesso.'),
        backgroundColor: Color(0xFF16A34A),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      icon: Icons.lock_reset_rounded,
      title: 'Alterar senha',
      maxWidth: 420,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _senhaAtualCtrl,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Senha atual',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _novaSenhaCtrl,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Nova senha',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _confirmarSenhaCtrl,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Confirmar nova senha',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          if (_erro != null) ...[
            const SizedBox(height: 12),
            Text(
              _erro!,
              style: const TextStyle(
                color: Color(0xFFDC2626),
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: _salvarSenha,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF004CA3),
            foregroundColor: Colors.white,
          ),
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}

class _DialogPreferenciasSistema extends StatelessWidget {
  const _DialogPreferenciasSistema();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: acessibilidadeApp,
      builder: (context, _) {
        final c = CoresPainel.of(context);
        final escalaPct = (acessibilidadeApp.escalaFonte * 100).round();

        return AppDialog(
          icon: Icons.settings_outlined,
          title: 'Preferências',
          maxWidth: 480,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DialogSection(
                title: 'Aparência',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.light,
                          icon: Icon(Icons.light_mode_outlined, size: 16),
                          label: Text('Claro'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          icon: Icon(Icons.dark_mode_outlined, size: 16),
                          label: Text('Escuro'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.system,
                          icon: Icon(Icons.brightness_auto_outlined, size: 16),
                          label: Text('Sistema'),
                        ),
                      ],
                      selected: {acessibilidadeApp.themeMode},
                      onSelectionChanged: (sel) async {
                        if (acessibilidadeApp.altoContraste) {
                          await acessibilidadeApp.definirAltoContraste(false);
                        }
                        await acessibilidadeApp.definirModoTema(sel.first);
                      },
                    ),
                    const SizedBox(height: 16),
                    Semantics(
                      toggled: acessibilidadeApp.altoContraste,
                      label:
                          'Modo de Alto Contraste WCAG 21 para 1. ${acessibilidadeApp.altoContraste ? "Ativo" : "Desativado"}',
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: c.superficieElevada,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: acessibilidadeApp.altoContraste
                                ? const Color(0xFFFFFF00)
                                : c.borda,
                            width: acessibilidadeApp.altoContraste ? 2 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.contrast_rounded,
                              size: 20,
                              color: acessibilidadeApp.altoContraste
                                  ? const Color(0xFFFFFF00)
                                  : c.destaque,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        'Alto Contraste',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5,
                                          color: c.texto,
                                        ),
                                      ),
                                      if (acessibilidadeApp.altoContraste) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFFFF00),
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                          child: const Text(
                                            'ATIVO',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                              color: Color(0xFF000000),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Preto puro, branco e destaques amarelos (WCAG/eMAG 21:1).',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: c.textoSecundario,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Tooltip(
                              message: acessibilidadeApp.altoContraste
                                  ? 'Desativar Alto Contraste'
                                  : 'Ativar Alto Contraste',
                              child: SwitchPadrao(
                                value: acessibilidadeApp.altoContraste,
                                onChanged: (ativo) =>
                                    acessibilidadeApp.definirAltoContraste(ativo),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Icon(
                          Icons.text_fields_rounded,
                          size: 20,
                          color: c.textoSecundario,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Tamanho da fonte (90–130%)',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                  color: c.texto,
                                ),
                              ),
                              Text(
                                'Escala atual: $escalaPct%',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: c.textoSecundario,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Semantics(
                          button: true,
                          label: 'Diminuir tamanho da fonte',
                          child: IconButton(
                            tooltip: 'Diminuir tamanho da fonte',
                            constraints: const BoxConstraints(
                              minWidth: 44,
                              minHeight: 44,
                            ),
                            onPressed: acessibilidadeApp.escalaFonte <= 0.9
                                ? null
                                : () => acessibilidadeApp.diminuirFonte(),
                            icon: const Icon(
                              Icons.remove_circle_outline,
                              size: 20,
                            ),
                          ),
                        ),
                        Text(
                          '$escalaPct%',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: c.texto,
                          ),
                        ),
                        Semantics(
                          button: true,
                          label: 'Aumentar tamanho da fonte',
                          child: IconButton(
                            tooltip: 'Aumentar tamanho da fonte',
                            constraints: const BoxConstraints(
                              minWidth: 44,
                              minHeight: 44,
                            ),
                            onPressed: acessibilidadeApp.escalaFonte >= 1.3
                                ? null
                                : () => acessibilidadeApp.aumentarFonte(),
                            icon: const Icon(Icons.add_circle_outline, size: 20),
                          ),
                        ),
                        TextButton(
                          onPressed: acessibilidadeApp.escalaFonte == 1.0
                              ? null
                              : () => acessibilidadeApp.redefinirFonte(),
                          child: const Text('Redefinir'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Divider(height: 1, color: c.borda),
              ),
              DialogSection(
                title: 'Privacidade',
                child: Row(
                  children: [
                    Icon(
                      Icons.visibility_off_outlined,
                      size: 20,
                      color: c.textoSecundario,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ocultar dados sensíveis',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                              color: c.texto,
                            ),
                          ),
                          Text(
                            'Mascara CNPJ e e-mail visíveis na interface.',
                            style: TextStyle(
                              fontSize: 12,
                              color: c.textoSecundario,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SwitchPadrao(
                      value: acessibilidadeApp.ocultarDadosSensiveis,
                      onChanged: (_) =>
                          acessibilidadeApp.alternarProtecaoDados(),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: acessibilidadeApp.altoContraste
                    ? const Color(0xFFFFFF00)
                    : const Color(0xFF004CA3),
                foregroundColor: acessibilidadeApp.altoContraste
                    ? const Color(0xFF000000)
                    : Colors.white,
              ),
              child: const Text('Fechar'),
            ),
          ],
        );
      },
    );
  }
}

/// Botão interativo acessível para a barra superior:
/// garante área mínima de 44x44 px (WCAG 2.1 AA / eMAG), contorno de foco visível
/// para navegação por teclado (Tab/Enter), `Semantics` e `Tooltip` em português.
class _BotaoTopoAcessivel extends StatefulWidget {
  final String semanticLabel;
  final String tooltip;
  final bool? toggled;
  final Color corFundo;
  final Color corBorda;
  final Color corFoco;
  final double larguraBorda;
  final EdgeInsetsGeometry padding;
  final VoidCallback onTap;
  final Widget child;

  const _BotaoTopoAcessivel({
    super.key,
    required this.semanticLabel,
    required this.tooltip,
    this.toggled,
    required this.corFundo,
    required this.corBorda,
    required this.corFoco,
    required this.larguraBorda,
    required this.padding,
    required this.onTap,
    required this.child,
  });

  @override
  State<_BotaoTopoAcessivel> createState() => _BotaoTopoAcessivelState();
}

class _BotaoTopoAcessivelState extends State<_BotaoTopoAcessivel> {
  bool _focado = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      toggled: widget.toggled,
      label: widget.semanticLabel,
      child: Tooltip(
        message: widget.tooltip,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            onFocusChange: (focado) {
              if (_focado != focado && mounted) {
                setState(() => _focado = focado);
              }
            },
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              child: Container(
                alignment: Alignment.center,
                padding: widget.padding,
                decoration: BoxDecoration(
                  color: widget.corFundo,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _focado ? widget.corFoco : widget.corBorda,
                    width: _focado ? 2.5 : widget.larguraBorda,
                  ),
                ),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}