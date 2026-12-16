import 'package:flutter/material.dart';
import 'configuracoes/carregador_fontes.dart';
import 'configuracoes/tema_app.dart';
import 'servicos/api_servico.dart';
import 'telas/onboarding/tela_onboarding_empresa.dart';
import 'telas/painel/layout_principal.dart';
import 'telas/publico/tela_inicial.dart';
import 'telas/publico/tela_login.dart';

export 'configuracoes/tema_app.dart';
export 'modelos/disputa_modelos.dart';
export 'modelos/edital.dart';
export 'modelos/perfil_empresa_cofre.dart';
export 'modelos/robo_lances_modelos.dart';
export 'servicos/api_servico.dart';
export 'servicos/cofre_servico.dart';
export 'servicos/disputa_sandbox_servico.dart';
export 'servicos/formatadores.dart';
export 'servicos/robo_lances_servico.dart';
export 'telas/onboarding/tela_onboarding_empresa.dart';
export 'telas/painel/disputa/painel_robo_disputa.dart';
export 'telas/painel/disputa/tela_central_disputas.dart';
export 'telas/painel/disputa/tela_sala_disputa.dart';
export 'telas/painel/layout_principal.dart';
export 'telas/painel/tela_buscar_editais.dart';
export 'telas/painel/tela_dashboard.dart';
export 'telas/painel/tela_detalhes_edital.dart';
export 'telas/painel/tela_documentos.dart';
export 'telas/painel/tela_funil.dart';
export 'telas/publico/tela_inicial.dart';
export 'telas/publico/tela_login.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SessaoUsuario.carregarSessao();
  await acessibilidadeApp.carregarPreferencias();
  runApp(const LicitHubApp());
}

class LicitHubApp extends StatefulWidget {
  const LicitHubApp({super.key});

  @override
  State<LicitHubApp> createState() => _LicitHubAppState();
}

class _LicitHubAppState extends State<LicitHubApp> {
  @override
  void initState() {
    super.initState();
    _inicializarFontes();
  }

  Future<void> _inicializarFontes() async {
    await CarregadorFontes.carregarFontesTipografia();
    if (mounted) {
      setState(() {});
    }
  }

  String _rotaDestinoPosLogin() =>
      SessaoUsuario.precisaOnboarding ? '/onboarding' : '/painel';

  Widget _construirRotaProtegida(BuildContext routeContext) {
    if (!SessaoUsuario.estaAutenticado) {
      return TelaLogin(
        onLoginSuccess: (_) {
          Navigator.of(routeContext)
              .pushReplacementNamed(_rotaDestinoPosLogin());
        },
      );
    }
    if (SessaoUsuario.precisaOnboarding) {
      return const TelaOnboardingEmpresa();
    }
    return const LayoutPrincipal();
  }

  Widget _construirRotaOnboarding(BuildContext routeContext, {bool edicao = false}) {
    if (!SessaoUsuario.estaAutenticado) {
      return TelaLogin(
        onLoginSuccess: (_) {
          Navigator.of(routeContext)
              .pushReplacementNamed(_rotaDestinoPosLogin());
        },
      );
    }
    return TelaOnboardingEmpresa(modoEdicaoPainel: edicao);
  }

  PageRoute<T> _criarRotaAnimada<T>({
    required RouteSettings settings,
    required WidgetBuilder builder,
    Offset deslocamento = const Offset(0.035, 0),
  }) {
    return PageRouteBuilder<T>(
      settings: settings,
      transitionDuration: const Duration(milliseconds: 420),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (context, animation, secondaryAnimation) => builder(context),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curva = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curva,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: deslocamento,
              end: Offset.zero,
            ).animate(curva),
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: acessibilidadeApp,
      builder: (context, _) {
        final altoContraste = acessibilidadeApp.altoContraste;
        return MaterialApp(
          title: 'LicitHub MVP',
          debugShowCheckedModeBanner: false,
          theme: altoContraste
              ? TemaApp.obterTemaAltoContraste()
              : TemaApp.obterTemaClaro(),
          darkTheme: altoContraste
              ? TemaApp.obterTemaAltoContraste()
              : TemaApp.obterTemaEscuro(),
          themeMode:
              altoContraste ? ThemeMode.dark : acessibilidadeApp.themeMode,
          builder: (context, child) {
            final media = MediaQuery.of(context);
            return MediaQuery(
              data: media.copyWith(
                textScaler: TextScaler.linear(acessibilidadeApp.escalaFonte),
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          initialRoute: '/',
          onGenerateRoute: (settings) {
            switch (settings.name) {
              case '/':
                return _criarRotaAnimada(
                  settings: settings,
                  deslocamento: const Offset(-0.025, 0),
                  builder: (_) => const TelaInicial(),
                );
              case '/login':
                return _criarRotaAnimada(
                  settings: settings,
                  builder: (routeContext) => TelaLogin(
                    onLoginSuccess: (_) {
                      Navigator.of(routeContext)
                          .pushReplacementNamed(_rotaDestinoPosLogin());
                    },
                  ),
                );
              case '/cadastro':
                final args = settings.arguments is Map<String, dynamic>
                    ? settings.arguments as Map<String, dynamic>
                    : null;
                return _criarRotaAnimada(
                  settings: settings,
                  builder: (routeContext) => TelaLogin(
                    modoInicialCadastro: true,
                    emailInicial: args?['email']?.toString(),
                    nomeInicial: args?['nome']?.toString(),
                    avisoInicial: args?['aviso']?.toString(),
                    onLoginSuccess: (_) {
                      Navigator.of(routeContext)
                          .pushReplacementNamed(_rotaDestinoPosLogin());
                    },
                  ),
                );
              case '/onboarding':
                final edicao = settings.arguments == true;
                return _criarRotaAnimada(
                  settings: settings,
                  builder: (routeContext) =>
                      _construirRotaOnboarding(routeContext, edicao: edicao),
                );
              case '/painel':
              case '/dashboard':
                return _criarRotaAnimada(
                  settings: settings,
                  builder: _construirRotaProtegida,
                );
              default:
                return _criarRotaAnimada(
                  settings: settings,
                  builder: (_) => const TelaInicial(),
                );
            }
          },
        );
      },
    );
  }
}