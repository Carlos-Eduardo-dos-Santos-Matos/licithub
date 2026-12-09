import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/componentes/logo_licithub.dart';
import 'package:frontend/componentes/menu_lateral.dart';
import 'package:frontend/configuracoes/tema_app.dart';
import 'package:frontend/telas/publico/tela_inicial.dart';
import 'package:frontend/telas/publico/tela_login.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'Homepage exibe LogoLicitHub com LICITAÇÕES, Hero SaaS nativo sem foto de papéis, endereço Santos - SP e sem Telefone/Atendimento',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: TemaApp.obterTemaClaro(),
          initialRoute: '/',
          routes: {
            '/': (context) => const TelaInicial(),
            '/login': (context) => const Scaffold(body: Text('Tela Login')),
          },
        ),
      );
      await tester.pumpAndSettle();

      // 1. Logo correto com subtítulo LICITAÇÕES no cabeçalho e no rodapé
      final logoFinder = find.byType(LogoLicitHub);
      expect(logoFinder, findsNWidgets(2));
      expect(find.text('LICITAÇÕES'), findsNWidgets(2));

      final logoWidget = tester.widget<LogoLicitHub>(logoFinder.first);
      expect(logoWidget.primaryColor, const Color(0xFF0A2547));
      expect(logoWidget.subtitleColor, const Color(0xFF0A2547));

      // 2. Hero SaaS moderno: sem foto antiga de documentos, com badge PNCP e mockup nativo
      final heroAssetFinder = find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName ==
                'assets/imagens/hero_documentos.jpg',
      );
      expect(heroAssetFinder, findsNothing);
      expect(find.text('Integração oficial com o PNCP'), findsOneWidget);
      expect(find.text('Começar agora'), findsNWidgets(2));
      expect(find.text('Ver demonstração'), findsOneWidget);
      expect(find.text('Licitações Ativas'), findsOneWidget);
      expect(find.text('Volume no Funil'), findsOneWidget);
      expect(find.text('Licitações por UF'), findsOneWidget);
      expect(
        find.text('Tudo o que você precisa em um só lugar'),
        findsOneWidget,
      );
      expect(find.text('Busca Inteligente'), findsOneWidget);
      expect(find.text('Filtros Avançados'), findsOneWidget);
      expect(find.text('Análise Completa'), findsOneWidget);
      expect(find.text('Alertas Personalizados'), findsOneWidget);
      expect(find.text('+1.5M'), findsOneWidget);
      expect(find.text('Como funciona?'), findsOneWidget);
      expect(find.text('Sincronizado PNCP'), findsOneWidget);
      expect(find.text('96% aderência'), findsOneWidget);
      expect(find.text('CND Válida'), findsOneWidget);
      expect(find.text('Sobre o LicitHub'), findsOneWidget);
      expect(find.text('Arquitetura GovTech'), findsOneWidget);
      expect(find.text('Monitoramento Nacional PNCP'), findsOneWidget);
      expect(find.text('Ainda tem alguma dúvida?'), findsOneWidget);
      expect(find.text('Falar com especialista'), findsOneWidget);
      expect(find.text('Fale com nossa equipe'), findsOneWidget);
      expect(find.text('Voltar ao topo'), findsOneWidget);

      // 2.5. Verifica navegação por âncoras na navbar e seção Planos e Preços
      expect(find.text('Visão e valores'), findsNothing);
      expect(find.text('Funcionalidades'), findsNWidgets(2));
      expect(find.text('Como funciona'), findsNWidgets(2));
      expect(find.text('Planos'), findsNWidgets(2));
      expect(find.text('Perguntas frequentes'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Funcionalidades'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(TextButton, 'Planos'));
      await tester.pumpAndSettle();
      expect(find.text('Mensal'), findsOneWidget);
      expect(find.text('Trimestral'), findsOneWidget);
      expect(find.text('Semestral'), findsOneWidget);
      expect(find.text('Plano flexível'), findsOneWidget);
      expect(find.text('ECONOMIZE 13%'), findsOneWidget);
      expect(find.text('MAIS VANTAJOSO • 27% OFF'), findsOneWidget);
      expect(find.text('Cobrado mensalmente • Sem fidelidade'), findsOneWidget);
      expect(find.text('R\$ 149,90'), findsOneWidget);
      expect(find.text('3x R\$ 129,90'), findsOneWidget);
      expect(find.text('6x R\$ 109,90'), findsOneWidget);
      expect(
        find.text(
          'Robô de lances avançado e acompanhamento automático de disputas',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'Checklist inteligente de habilitação e suporte técnico dedicado',
        ),
        findsOneWidget,
      );
      expect(find.text('—'), findsNothing);
      expect(find.text('Assinar agora'), findsNWidgets(3));

      // Garante que título e badge da seção Planos ficam abaixo da navbar fixa (78px)
      expect(
        tester.getTopLeft(find.text('MAIS VANTAJOSO • 27% OFF')).dy,
        greaterThanOrEqualTo(78.0),
      );
      expect(
        tester
            .getTopLeft(find.text('Escolha o Plano\nque mais combina\ncom você:'))
            .dy,
        greaterThanOrEqualTo(78.0),
      );

      // Testa abertura do diálogo de assinatura preparado para Mercado Pago
      await tester.tap(find.text('Assinar agora').last);
      await tester.pumpAndSettle();
      expect(find.text('Plano Semestral'), findsOneWidget);
      expect(find.text('R\$ 659,40'), findsOneWidget);
      expect(
        find.text(
          'Pagamento seguro via Mercado Pago (Pix, Cartão de Crédito ou Boleto)',
        ),
        findsOneWidget,
      );
      expect(find.text('Continuar para Cadastro / Login'), findsOneWidget);
      await tester.tap(find.text('Fechar'));
      await tester.pumpAndSettle();

      // 3. Rola até a seção Contato para inspecionar card gradiente e formulário
      await tester.tap(find.widgetWithText(TextButton, 'Contato'));
      await tester.pumpAndSettle();

      // Telefone e horário de atendimento removidos
      expect(find.text('Telefone'), findsNothing);
      expect(find.text('(11) 0000-0000'), findsNothing);
      expect(find.text('Segunda a sexta: 9h às 18h'), findsNothing);
      expect(find.text('São Paulo — SP, Brasil'), findsNothing);

      // E-mail e novo endereço em Santos presentes (seção Contato + Rodapé)
      expect(find.text('contato@licithub.com.br'), findsNWidgets(2));
      expect(find.text('Santos - SP, Brasil'), findsNWidgets(2));
      expect(find.text('Lei 14.133/2021 • Conformidade LGPD'), findsOneWidget);

      // 4. Validação do formulário de contato (bloqueia envio vazio e aceita preenchido)
      final botaoEnviar = find.text('Enviar mensagem');
      await tester.ensureVisible(botaoEnviar);
      await tester.pumpAndSettle();

      await tester.tap(botaoEnviar);
      await tester.pumpAndSettle();
      expect(find.text('Informe seu nome completo.'), findsOneWidget);
      expect(find.text('Informe seu e-mail.'), findsOneWidget);
      expect(find.text('Informe o assunto da mensagem.'), findsOneWidget);
      expect(find.text('Escreva sua mensagem.'), findsOneWidget);

      final campos = find.byType(TextFormField);
      expect(campos, findsNWidgets(4));
      await tester.enterText(campos.at(0), 'Maria Oliveira');
      await tester.enterText(campos.at(1), 'maria@empresa.com.br');
      await tester.enterText(campos.at(2), 'Dúvida sobre planos');
      await tester.enterText(campos.at(3), 'Gostaria de conhecer a plataforma.');

      await tester.tap(botaoEnviar);
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Mensagem enviada com sucesso! Entraremos em contato em breve.',
        ),
        findsOneWidget,
      );
      expect(find.text('Informe seu nome completo.'), findsNothing);
      expect(find.text('Informe seu e-mail.'), findsNothing);
      expect(find.text('Informe o assunto da mensagem.'), findsNothing);
      expect(find.text('Escreva sua mensagem.'), findsNothing);

      // 5. Navegação para Login funcionando
      await tester.tap(find.text('Entrar'));
      await tester.pumpAndSettle();
      expect(find.text('Tela Login'), findsOneWidget);
    },
  );

  testWidgets(
    'Homepage também renderiza sem overflow em viewport mobile compacto',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: TemaApp.obterTemaClaro(),
          home: const TelaInicial(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LogoLicitHub), findsNWidgets(2));
      expect(find.text('LICITAÇÕES'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'TelaLogin exibe apenas logo esquerdo, seta voltar para homepage e fluxo Gmail (redireciona para /cadastro se sem conta e loga se cadastrada)',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: TemaApp.obterTemaClaro(),
          initialRoute: '/login',
          routes: {
            '/': (context) => const Scaffold(body: Text('Homepage Destino')),
            '/login': (routeContext) => TelaLogin(
                  onLoginSuccess: (_) {
                    Navigator.of(routeContext).pushReplacementNamed('/painel');
                  },
                ),
            '/painel': (context) =>
                const Scaffold(body: Text('Painel Autenticado')),
          },
          onGenerateRoute: (settings) {
            if (settings.name == '/cadastro') {
              final args = settings.arguments is Map<String, dynamic>
                  ? settings.arguments as Map<String, dynamic>
                  : null;
              return MaterialPageRoute(
                settings: settings,
                builder: (routeContext) => TelaLogin(
                  modoInicialCadastro: true,
                  emailInicial: args?['email']?.toString(),
                  nomeInicial: args?['nome']?.toString(),
                  avisoInicial: args?['aviso']?.toString(),
                  onLoginSuccess: (_) {
                    Navigator.of(routeContext).pushReplacementNamed('/painel');
                  },
                ),
              );
            }
            return null;
          },
        ),
      );
      await tester.pumpAndSettle();

      // 1. Apenas 1 logo (canto superior esquerdo em branco; logo direito removido)
      final logos = find.byType(LogoLicitHub);
      expect(logos, findsOneWidget);
      expect(tester.widget<LogoLicitHub>(logos).primaryColor, Colors.white);

      // 2. Gmail sem conta -> vai para página de criar login (/cadastro) preenchida
      await tester.tap(find.byKey(const Key('botao_login_google')));
      await tester.pumpAndSettle();

      expect(find.text('Entrar com o Google'), findsOneWidget);
      final campoDialog = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(campoDialog, 'ana.souza@gmail.com');
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();

      expect(find.text('Criar conta empresarial'), findsOneWidget);
      expect(find.textContaining('ana.souza@gmail.com'), findsWidgets);

      // 3. Testa botão minimalista de voltar para a homepage no topo direito
      await tester.tap(find.byKey(const Key('botao_voltar_homepage')));
      await tester.pumpAndSettle();
      expect(find.text('Homepage Destino'), findsOneWidget);

      // 4. Volta ao login, tenta Gmail novamente -> cria conta -> loga com Gmail direto no painel
      Navigator.of(
        tester.element(find.text('Homepage Destino')),
      ).pushNamed('/login');
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('botao_login_google')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(TextField),
        ),
        'ana.souza@gmail.com',
      );
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();

      // Na tela de cadastro, senha é o último TextField
      final camposCadastro = find.byType(TextField);
      await tester.enterText(camposCadastro.last, 'Senha@123');
      await tester.tap(find.text('Criar conta e entrar'));
      await tester.pumpAndSettle();
      expect(find.text('Painel Autenticado'), findsOneWidget);

      // Agora no /login novamente, clicar em Continuar com Gmail para ana.souza@gmail.com entra direto!
      Navigator.of(
        tester.element(find.text('Painel Autenticado')),
      ).pushReplacementNamed('/login');
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('botao_login_google')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(TextField),
        ),
        'ana.souza@gmail.com',
      );
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(find.text('Painel Autenticado'), findsOneWidget);
    },
  );

  testWidgets(
    'Todos os logos (Homepage, Login e MenuLateral) possuem exatamente o mesmo tamanho e formato',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: TemaApp.obterTemaClaro(),
          home: const TelaInicial(),
        ),
      );
      await tester.pumpAndSettle();
      final tamanhoHomepage = tester.getSize(find.byType(LogoLicitHub).first);

      await tester.pumpWidget(
        MaterialApp(
          theme: TemaApp.obterTemaClaro(),
          home: const TelaLogin(),
        ),
      );
      await tester.pumpAndSettle();
      final tamanhoLogin = tester.getSize(find.byType(LogoLicitHub));

      await tester.pumpWidget(
        MaterialApp(
          theme: TemaApp.obterTemaClaro(),
          home: Scaffold(
            body: MenuLateral(
              indiceSelecionado: 0,
              exibindoDetalhes: false,
              aoSelecionarItem: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final tamanhoSidebar = tester.getSize(find.byType(LogoLicitHub));

      expect(tamanhoLogin.height, equals(tamanhoHomepage.height));
      expect(tamanhoSidebar.height, equals(tamanhoHomepage.height));
      expect(tamanhoLogin.width, closeTo(tamanhoHomepage.width, 4.0));
      expect(tamanhoSidebar.width, equals(tamanhoLogin.width));
    },
  );
}
