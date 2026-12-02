import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/configuracoes/tema_app.dart';
import 'package:frontend/modelos/edital.dart';
import 'package:frontend/modelos/robo_lances_modelos.dart';
import 'package:frontend/servicos/api_servico.dart';
import 'package:frontend/servicos/disputa_sandbox_servico.dart';
import 'package:frontend/servicos/robo_lances_servico.dart';
import 'package:frontend/telas/painel/disputa/painel_robo_disputa.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const editalBase = Edital(
    id: 888,
    numeroControlePncp: '00394460000141-1-000888/2026',
    titulo: 'Pregão Eletrônico 888/2026',
    orgao: 'Prefeitura Municipal de Santos',
    objeto: 'Contratação de plataforma web em nuvem com suporte',
    valorEstimado: 100000.0,
    valor: 'R\$ 100.000,00',
    uf: 'SP',
    municipio: 'Santos',
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SessaoUsuario.limpar();
    DisputaSandboxServico.limparEstadoLocalTestes();
    RoboLancesServico.limparEstadoLocalTestes();
    SessaoUsuario.accessToken = 'local-jwt-robo';
    SessaoUsuario.emailUsuario = 'robo@empresa.com.br';
    SessaoUsuario.razaoSocial = 'Aurora Robô LTDA';
  });

  test(
    'Robô no modo AUTOMATICO cobre o líder respeitando o Stop-Loss e grava auditoria',
    () async {
      final sala = await DisputaSandboxServico.criarOuEntrarSala(
        edital: editalBase,
        propostaInicialCliente: 100000.0,
        quantidadeBotsMercado: 2,
      );

      final estRobo = await RoboLancesServico.salvarConfiguracao(
        idSala: sala.idSala,
        salaAtual: sala,
        payload: const ConfigurarRoboPayload(
          ativo: true,
          modoExecucao: 'AUTOMATICO',
          estrategia: 'AGRESSIVA',
          valorPisoMinimo: 85000.0,
        ),
      );

      expect(estRobo.lancesEnviados, 1);
      expect(
        estRobo.auditoria.any((a) => a.decisao == 'LANCE_ENVIADO'),
        isTrue,
      );

      final salaApos = await DisputaSandboxServico.obterEstadoSala(
        sala.idSala,
        executarTickBotsLocais: false,
      );
      expect(salaApos!.minhaPosicao, 1);
      expect(salaApos.ultimosLances.first.origem, 'ROBO_CLIENTE');
    },
  );

  test(
    'Trava de Stop-Loss bloqueia e pausa o Robô quando cobrir exigiria ficar abaixo do piso mínimo',
    () async {
      final sala = await DisputaSandboxServico.criarOuEntrarSala(
        edital: editalBase,
        propostaInicialCliente: 100000.0,
        quantidadeBotsMercado: 2,
      );

      // Piso acima do menor lance atual da sala -> Stop-Loss deve bloquear imediatamente
      final estRobo = await RoboLancesServico.salvarConfiguracao(
        idSala: sala.idSala,
        salaAtual: sala,
        payload: ConfigurarRoboPayload(
          ativo: true,
          modoExecucao: 'AUTOMATICO',
          estrategia: 'AGRESSIVA',
          valorPisoMinimo: sala.menorLanceAtual + 500.0,
        ),
      );

      expect(estRobo.ativo, isFalse);
      expect(estRobo.ultimoStatus, 'BLOQUEADO_PISO');
      expect(estRobo.lancesEnviados, 0);
      expect(
        estRobo.auditoria.any((a) => a.decisao == 'BLOQUEADO_PISO_MINIMO'),
        isTrue,
      );
    },
  );

  test(
    'Modo ASSISTIDO gera sugestão pendente e só envia após aprovação humana explícita',
    () async {
      final sala = await DisputaSandboxServico.criarOuEntrarSala(
        edital: editalBase,
        propostaInicialCliente: 100000.0,
        quantidadeBotsMercado: 2,
      );

      final estAssistido = await RoboLancesServico.salvarConfiguracao(
        idSala: sala.idSala,
        salaAtual: sala,
        payload: const ConfigurarRoboPayload(
          ativo: true,
          modoExecucao: 'ASSISTIDO',
          estrategia: 'AGRESSIVA',
          valorPisoMinimo: 82000.0,
        ),
      );

      expect(estAssistido.lancesEnviados, 0);
      expect(estAssistido.lanceSugeridoPendente, isNotNull);
      expect(
        estAssistido.auditoria.any((a) => a.decisao == 'SUGESTAO_ASSISTIDA'),
        isTrue,
      );

      final aprovacao =
          await RoboLancesServico.aprovarSugestaoAssistida(sala.idSala);
      expect(aprovacao.resultado.aceito, isTrue);
      expect(aprovacao.estadoRobo.lancesEnviados, 1);
      expect(aprovacao.estadoRobo.lanceSugeridoPendente, isNull);
    },
  );

  testWidgets(
    'PainelRoboDisputa renderiza controles de pesos/contrapesos e aciona KILL SWITCH com 1 clique',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final sala = await DisputaSandboxServico.criarOuEntrarSala(
        edital: editalBase,
        propostaInicialCliente: 100000.0,
        quantidadeBotsMercado: 2,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: TemaApp.obterTemaClaro(),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: PainelRoboDisputa(
                sala: sala,
                onSalaModificadaPeloRobo: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Robô Automático de Lances'), findsOneWidget);

      // Aciona Kill Switch e valida parada imediata + registro na auditoria
      final btnKill = find.byKey(const Key('botao_kill_switch_robo'));
      await tester.ensureVisible(btnKill);
      await tester.tap(btnKill);
      await tester.pumpAndSettle();

      expect(find.text('KILL SWITCH ATIVO'), findsOneWidget);
      expect(find.textContaining('KILL_SWITCH_ACIONADO'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
