import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/componentes/cnpj_input.dart';
import 'package:frontend/componentes/menu_lateral.dart';
import 'package:frontend/configuracoes/tema_app.dart';
import 'package:frontend/modelos/edital.dart';
import 'package:frontend/modelos/perfil_empresa_cofre.dart';
import 'package:frontend/servicos/api_servico.dart';
import 'package:frontend/servicos/cofre_servico.dart';
import 'package:frontend/servicos/servico_recomendacao.dart';
import 'package:frontend/telas/onboarding/tela_onboarding_empresa.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'GeradorEmpresaFicticia gera CPFs e CNPJs matematicamente válidos em todos os presets',
    () {
      for (var i = 0; i < 3; i++) {
        final empresa = GeradorEmpresaFicticia.gerar(indicePreset: i);
        expect(
          ValidadorDocumentosBrasil.validarCnpj(empresa.identificacao.cnpj),
          isTrue,
          reason: 'Preset $i deve gerar CNPJ válido',
        );
        expect(
          ValidadorDocumentosBrasil.validarCpf(empresa.responsavel.cpf),
          isTrue,
          reason: 'Preset $i deve gerar CPF válido',
        );
      }
      expect(ValidadorDocumentosBrasil.validarCnpj('11.111.111/1111-11'), isFalse);
      expect(ValidadorDocumentosBrasil.validarCpf('111.111.111-11'), isFalse);
    },
  );

  test(
    'ServicoRecomendacao prioriza perfil detalhado e filtra palavras-chave negativas',
    () {
      final editais = [
        const Edital(
          id: 1,
          numeroControlePncp: '001',
          titulo: 'Pregão Eletrônico Nº 10/2026',
          orgao: 'Prefeitura Municipal de Santos',
          uf: 'SP',
          municipio: 'Santos',
          valor: 'R\$ 75.000,00',
          valorEstimado: 75000,
          dataEncerramento: '2026-12-30',
          situacao: 'Aberta',
          objeto: 'Contratação de sistema web em cloud e suporte técnico de TI',
          itens: [],
        ),
        const Edital(
          id: 2,
          numeroControlePncp: '002',
          titulo: 'Pregão Eletrônico Nº 11/2026',
          orgao: 'Prefeitura Municipal de Santos',
          uf: 'SP',
          municipio: 'Santos',
          valor: 'R\$ 60.000,00',
          valorEstimado: 60000,
          dataEncerramento: '2026-12-30',
          situacao: 'Aberta',
          objeto: 'Aquisição de gêneros para merenda escolar da rede municipal',
          itens: [],
        ),
      ];

      final perfil = {
        'ufs': ['SP'],
        'palavrasChave': 'Sistema Web, Cloud, Suporte Técnico',
        'palavrasNegativas': 'Merenda Escolar, Medicamento',
        'modalidades': ['Pregão'],
        'esferas': ['MUNICIPAL'],
        'porte': 'EPP',
        'valorMinimo': 10000,
        'valorMaximo': 500000,
        'beneficioMeEpp': true,
      };

      final ranqueados = ServicoRecomendacao.ranquear(
        editais: editais,
        perfil: perfil,
      );

      expect(ranqueados.length, 1);
      expect(ranqueados.first.edital.id, 1);
      expect(ranqueados.first.score, greaterThanOrEqualTo(90));
      expect(ranqueados.first.motivos, contains('Segmento compatível'));
      expect(ranqueados.first.motivos, contains('Dentro do ticket'));
    },
  );

  testWidgets(
    'Nova conta cliente exige Onboarding em tela cheia (sem sidebar), valida assinatura LGPD e grava no Cofre',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await SessaoUsuario.limpar();

      await tester.binding.setSurfaceSize(const Size(1440, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await registrarEAcessar(
        nome: 'Carlos Cliente Teste',
        email: 'carlos.cliente@empresa.com.br',
        senha: 'Cliente@123',
      );

      expect(SessaoUsuario.estaAutenticado, isTrue);
      expect(SessaoUsuario.ehAdmin, isFalse);
      expect(SessaoUsuario.onboardingConcluido, isFalse);
      expect(SessaoUsuario.precisaOnboarding, isTrue);

      bool concluiuParaPainel = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: TemaApp.obterTemaClaro(),
          home: TelaOnboardingEmpresa(
            onConcluido: () {
              concluiuParaPainel = true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Garante que NÃO há MenuLateral/sidebar durante o Onboarding
      expect(find.byType(MenuLateral), findsNothing);
      expect(
        find.text('Configuração Inicial e Perfilamento da Empresa'),
        findsOneWidget,
      );

      // Preenche dados fictícios válidos em 1 clique
      await tester.tap(find.byKey(const Key('botao_preencher_empresa_ficticia')));
      await tester.pumpAndSettle();

      // Avança pelas etapas 1 -> 2 -> 3 -> 4 -> 5
      for (var i = 0; i < 4; i++) {
        final btnProx = find.byKey(const Key('botao_proxima_etapa_onboarding'));
        await tester.ensureVisible(btnProx);
        await tester.tap(btnProx);
        await tester.pumpAndSettle();
      }

      // Volta para etapa anterior sem limpar e retorna pelo stepper clicável
      final btnVoltar = find.byKey(const Key('botao_etapa_anterior_onboarding'));
      await tester.ensureVisible(btnVoltar);
      await tester.tap(btnVoltar);
      await tester.pumpAndSettle();
      expect(find.text('4. Capacidade Operacional, Financeira e Habilitação'), findsOneWidget);

      final stepperEtapa5 = find.byKey(const Key('stepper_etapa_4'));
      await tester.ensureVisible(stepperEtapa5);
      await tester.tap(stepperEtapa5);
      await tester.pumpAndSettle();

      // Testar proteção contra perda no botão Sair
      final btnSair = find.byKey(const Key('botao_sair_wizard'));
      await tester.ensureVisible(btnSair);
      await tester.tap(btnSair);
      await tester.pumpAndSettle();
      expect(
        find.text('Seus dados ainda não foram salvos. Deseja sair mesmo assim?'),
        findsOneWidget,
      );
      await tester.tap(find.text('Continuar preenchendo'));
      await tester.pumpAndSettle();

      // Na etapa 5, o botão "Confirmar e concluir cadastro" deve estar desabilitado até o aceite
      final btnConcluirFinder = find.byKey(const Key('botao_concluir_onboarding'));
      await tester.ensureVisible(btnConcluirFinder);
      final btnConcluirDesabilitado =
          tester.widget<ElevatedButton>(btnConcluirFinder);
      expect(btnConcluirDesabilitado.onPressed, isNull);
      expect(concluiuParaPainel, isFalse);

      // Marca aceites obrigatórios com 1 clique e conclui com assinatura eletrônica
      final btnMarcarTodos = find.byKey(const Key('botao_marcar_todos_termos'));
      await tester.ensureVisible(btnMarcarTodos);
      await tester.tap(btnMarcarTodos);
      await tester.pumpAndSettle();

      final btnConcluirHabilitado =
          tester.widget<ElevatedButton>(btnConcluirFinder);
      expect(btnConcluirHabilitado.onPressed, isNotNull);

      await tester.ensureVisible(btnConcluirFinder);
      await tester.tap(btnConcluirFinder);
      await tester.pumpAndSettle();

      expect(concluiuParaPainel, isTrue);
      expect(SessaoUsuario.onboardingConcluido, isTrue);
      expect(SessaoUsuario.precisaOnboarding, isFalse);

      // Valida Portabilidade JSON e Trilha de Auditoria LGPD
      final jsonPortabilidade = await CofreServico.exportarPortabilidadeJson(
        iniciarDownloadNavegador: false,
      );
      final mapaPortabilidade =
          jsonDecode(jsonPortabilidade) as Map<String, dynamic>;
      expect(mapaPortabilidade['dadosCofreSensivel'], isNotNull);

      final auditoria = await CofreServico.listarAuditoriaCofre();
      expect(
        auditoria.any((e) => e.operacao == 'CONCLUIR_ONBOARDING'),
        isTrue,
      );
      expect(
        auditoria.any((e) => e.operacao == 'ASSINATURA_TERMOS_CONSENTIMENTO'),
        isTrue,
      );
    },
  );

  testWidgets(
    'CnpjInput aplica máscara, aceita alfanumérico em maiúsculas, normaliza colagem e exibe erros exatos',
    (WidgetTester tester) async {
      // Validação algorítmica alfanumérica (ASCII - 48, módulo 11): 12.ABC.345/01DE-35
      expect(
        ValidadorDocumentosBrasil.validarCnpjComMensagem('12ABC34501DE35'),
        isNull,
      );
      expect(
        ValidadorDocumentosBrasil.validarCnpjComMensagem('12ABC345'),
        'CNPJ incompleto',
      );
      expect(
        ValidadorDocumentosBrasil.validarCnpjComMensagem('12ABC34501DE99'),
        'CNPJ inválido',
      );

      final ctrl = TextEditingController();
      final formKey = GlobalKey<FormState>();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Form(
              key: formKey,
              child: CnpjInput(controller: ctrl),
            ),
          ),
        ),
      );

      // Colagem sem pontuação com minúsculas e letras nos DVs (DVs só aceitam números)
      await tester.enterText(find.byType(TextFormField), '12abc34501de3a5');
      await tester.pump();
      expect(ctrl.text, '12.ABC.345/01DE-35');
      expect(formKey.currentState!.validate(), isTrue);

      // Menos de 14 caracteres -> "CNPJ incompleto"
      await tester.enterText(find.byType(TextFormField), '12abc345');
      await tester.pump();
      expect(ctrl.text, '12.ABC.345');
      expect(formKey.currentState!.validate(), isFalse);
      await tester.pump();
      expect(find.text('CNPJ incompleto'), findsOneWidget);

      // 14 caracteres com DV errado -> "CNPJ inválido"
      await tester.enterText(find.byType(TextFormField), '12.abc.345/01de-99');
      await tester.pump();
      expect(ctrl.text, '12.ABC.345/01DE-99');
      expect(formKey.currentState!.validate(), isFalse);
      await tester.pump();
      expect(find.text('CNPJ inválido'), findsOneWidget);
    },
  );
}
