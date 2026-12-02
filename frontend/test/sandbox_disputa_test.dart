import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/configuracoes/tema_app.dart';
import 'package:frontend/modelos/edital.dart';
import 'package:frontend/servicos/api_servico.dart';
import 'package:frontend/servicos/disputa_sandbox_servico.dart';
import 'package:frontend/telas/painel/disputa/tela_central_disputas.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'Sandbox aplica regras da Lei 14.133 / IN 73, anonimiza concorrentes e atualiza o Funil automaticamente (PARTICIPANDO -> GANHOU)',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await SessaoUsuario.limpar();
      DisputaSandboxServico.limparEstadoLocalTestes();

      SessaoUsuario.accessToken = 'local-jwt-teste';
      SessaoUsuario.emailUsuario = 'empresa@teste.com.br';
      SessaoUsuario.razaoSocial = 'Aurora Tech Gov LTDA';

      const edital = Edital(
        id: 777,
        numeroControlePncp: '00394460000141-1-000777/2026',
        titulo: 'Pregão Eletrônico 777/2026',
        orgao: 'Prefeitura Municipal de Santos',
        objeto: 'Contratação de sistema web e nuvem corporativa',
        valorEstimado: 100000.0,
        valor: 'R\$ 100.000,00',
        uf: 'SP',
        municipio: 'Santos',
      );

      // 1. Cria a sala -> Funil vai automaticamente para PARTICIPANDO e concorrentes ficam anonimizados
      final sala = await DisputaSandboxServico.criarOuEntrarSala(
        edital: edital,
        modoTempo: 'DEMO_90S',
        quantidadeBotsMercado: 2,
      );

      expect(sala.estaAtiva, isTrue);
      expect(sala.statusFunilSincronizado, 'PARTICIPANDO');
      expect(
        sala.ranking.where((r) => !r.ehMinhaEmpresa).every(
              (r) => r.identificacaoExibida.startsWith('FORNECEDOR #'),
            ),
        isTrue,
      );

      final funilAberto =
          await listarAcompanhamentosFunil(forcarAtualizacao: true);
      expect(
        funilAberto.any(
          (c) => c['idLicitacao'] == 777 && c['status'] == 'PARTICIPANDO',
        ),
        isTrue,
      );

      // 2. Rejeita lance inválido (sem respeitar intervalo mínimo)
      final invalido = await DisputaSandboxServico.enviarLance(
        idSala: sala.idSala,
        valorLance: sala.valorReferencia - 1.0,
      );
      expect(invalido.aceito, isFalse);

      // 3. Aceita lance cobrindo o líder -> assume 1º lugar
      final valido = await DisputaSandboxServico.enviarLance(
        idSala: sala.idSala,
        valorLance: sala.proximoLanceCoberturaSugerido,
      );
      expect(valido.aceito, isTrue);
      expect(valido.salaAtualizada!.minhaPosicao, 1);

      // 4. Ao encerrar a sessão, revela Razões Sociais e move AUTOMATICAMENTE para GANHOU no Funil!
      final encerrada =
          await DisputaSandboxServico.encerrarSalaManual(sala.idSala);
      expect(encerrada, isNotNull);
      expect(encerrada!.estaEncerrada, isTrue);
      expect(encerrada.statusFunilSincronizado, 'GANHOU');
      expect(
        encerrada.ranking.any(
          (r) => r.identificacaoExibida.contains('Aurora Tech Gov LTDA'),
        ),
        isTrue,
      );

      final funilFinal =
          await listarAcompanhamentosFunil(forcarAtualizacao: true);
      expect(
        funilFinal.any(
          (c) => c['idLicitacao'] == 777 && c['status'] == 'GANHOU',
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'TelaCentralDisputas lista licitações vigentes, abre Sala ao Vivo, envia lance de cobertura e exibe Ata Final',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await SessaoUsuario.limpar();
      DisputaSandboxServico.limparEstadoLocalTestes();

      SessaoUsuario.accessToken = 'local-jwt-ui';
      SessaoUsuario.emailUsuario = 'cliente.ui@empresa.com.br';
      SessaoUsuario.razaoSocial = 'Cliente UI Licitante LTDA';

      await tester.binding.setSurfaceSize(const Size(1440, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: TemaApp.obterTemaClaro(),
          home: const Scaffold(
            body: TelaCentralDisputas(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Sala de Disputa (Sandbox)'), findsOneWidget);

      // Abre modal para o edital vigente de exemplo #501
      final btnDisputar = find.byKey(const Key('botao_simular_edital_501'));
      await tester.ensureVisible(btnDisputar);
      await tester.tap(btnDisputar);
      await tester.pumpAndSettle();

      // Confirma entrada na Sala ao Vivo
      await tester.tap(find.byKey(const Key('botao_confirmar_abertura_sandbox')));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byKey(const Key('cronometro_sala_disputa')), findsOneWidget);

      // Clica em Cobrir Menor Lance (1 clique) para assumir o 1º lugar
      final btnCobrir = find.byKey(const Key('botao_cobrir_menor_lance'));
      await tester.ensureVisible(btnCobrir);
      await tester.tap(btnCobrir);
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('1º Lugar'), findsOneWidget);

      // Encerra sessão e valida Ata Final com atualização automática para GANHA no Funil
      final btnEncerrar = find.byKey(const Key('botao_encerrar_disputa_sandbox'));
      await tester.ensureVisible(btnEncerrar);
      await tester.pump();
      await tester.tap(btnEncerrar);
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byKey(const Key('banner_ata_final_sandbox')), findsOneWidget);
      expect(find.textContaining('GANHA no Funil'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
