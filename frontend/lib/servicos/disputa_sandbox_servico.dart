import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../modelos/disputa_modelos.dart';
import '../modelos/edital.dart';
import 'api_servico.dart';
import 'formatadores.dart';

/// Serviço de comunicação em tempo real com a Sandbox de Pregão Eletrônico (`/api/disputas/*`),
/// incluindo streaming SSE (`text/event-stream`), sincronia de cache do Funil e simulador
/// local idêntico (Lei nº 14.133/2021 + IN SEGES 73/2022) caso o backend esteja offline.
class DisputaSandboxServico {
  const DisputaSandboxServico._();

  static final Map<int, _SalaLocalSimulada> _salasLocais = {};
  static int _seqSalaLocal = 9001;

  static bool get _possuiSessaoRemota {
    final t = SessaoUsuario.accessToken;
    return t != null &&
        t.isNotEmpty &&
        !t.startsWith('local-') &&
        !t.startsWith('local_');
  }

  static void limparEstadoLocalTestes() {
    _salasLocais.clear();
  }

  /// Lista licitações vigentes prontas para abertura de sala Sandbox.
  static Future<List<Edital>> listarLicitacoesVigentes({
    int limite = 50,
  }) async {
    if (_possuiSessaoRemota) {
      try {
        final resp = await http.get(
          Uri.parse(
            '$apiLicitacoesUrl/api/disputas/licitacoes-vigentes?limite=$limite',
          ),
          headers: SessaoUsuario.headersAutenticados,
        );
        if (resp.statusCode == 200) {
          final lista = jsonDecode(resp.body) as List<dynamic>;
          if (lista.isNotEmpty) {
            return lista
                .map((e) => Edital.fromJson(e as RegistroJson, formatarMoeda))
                .toList();
          }
        }
      } catch (_) {}

      try {
        final abertas = await buscarLicitacoes(tamanhoPagina: limite);
        if (abertas.isNotEmpty) return abertas;
      } catch (_) {}
    }

    return _editaisVigentesExemploLocal();
  }

  /// Lista salas de disputa ativas ou recentes em que a empresa participa.
  static Future<List<SalaDisputaResumo>> listarSalas() async {
    if (_possuiSessaoRemota) {
      try {
        final resp = await http.get(
          Uri.parse('$apiLicitacoesUrl/api/disputas/salas'),
          headers: SessaoUsuario.headersAutenticados,
        );
        if (resp.statusCode == 200) {
          final lista = jsonDecode(resp.body) as List<dynamic>;
          return lista
              .map((e) =>
                  SalaDisputaResumo.fromJson(e as Map<String, dynamic>))
              .toList();
        }
      } catch (_) {}
    }

    final resumos = <SalaDisputaResumo>[];
    for (final s in _salasLocais.values) {
      await _atualizarExpiracaoSalaLocal(s);
      resumos.add(s.toResumo());
    }
    resumos.sort((a, b) => b.dataAberturaUtc.compareTo(a.dataAberturaUtc));
    return resumos;
  }

  /// Cria uma nova Sala de Disputa (ou ingressa na sala aberta existente para o mesmo edital)
  /// e atualiza automaticamente o Funil para `PARTICIPANDO`.
  static Future<EstadoSalaDisputa> criarOuEntrarSala({
    required Edital edital,
    String modoTempo = 'DEMO_90S',
    double? valorReferenciaBase,
    double? propostaInicialCliente,
    int quantidadeBotsMercado = 3,
  }) async {
    if (_possuiSessaoRemota) {
      try {
        final resp = await http.post(
          Uri.parse('$apiLicitacoesUrl/api/disputas/salas'),
          headers: SessaoUsuario.headersAutenticados,
          body: jsonEncode({
            'idLicitacao': edital.id,
            'modoTempo': modoTempo,
            'valorReferenciaBase': ?valorReferenciaBase,
            'propostaInicialCliente': ?propostaInicialCliente,
            'quantidadeBotsMercado': quantidadeBotsMercado,
          }),
        );
        if (resp.statusCode == 200) {
          invalidarCachesPainel();
          final estado = EstadoSalaDisputa.fromJson(
            jsonDecode(resp.body) as Map<String, dynamic>,
          );
          return estado;
        }
      } catch (_) {}
    }

    final estadoLocal = await _criarOuEntrarSalaLocal(
      edital: edital,
      modoTempo: modoTempo,
      valorReferenciaBase: valorReferenciaBase,
      propostaInicialCliente: propostaInicialCliente,
      quantidadeBotsMercado: quantidadeBotsMercado,
    );
    invalidarCachesPainel();
    return estadoLocal;
  }

  /// Obtém o estado atualizado da sala (e invalida caches se tiver acabado de encerrar).
  static Future<EstadoSalaDisputa?> obterEstadoSala(
    int idSala, {
    bool executarTickBotsLocais = true,
  }) async {
    if (_possuiSessaoRemota && !_salasLocais.containsKey(idSala)) {
      try {
        final resp = await http.get(
          Uri.parse('$apiLicitacoesUrl/api/disputas/salas/$idSala'),
          headers: SessaoUsuario.headersAutenticados,
        );
        if (resp.statusCode == 200) {
          final est = EstadoSalaDisputa.fromJson(
            jsonDecode(resp.body) as Map<String, dynamic>,
          );
          if (est.estaEncerrada) invalidarCachesPainel();
          return est;
        }
      } catch (_) {}
    }

    final local = _salasLocais[idSala];
    if (local == null) return null;

    if (executarTickBotsLocais) {
      await _processarTickSalaLocal(local);
    } else {
      await _atualizarExpiracaoSalaLocal(local);
    }
    return local.toEstado();
  }

  /// Envia um lance validado pelas regras da Lei nº 14.133/2021 e IN SEGES nº 73/2022.
  static Future<ResultadoEnvioLance> enviarLance({
    required int idSala,
    required double valorLance,
    String origem = 'MANUAL_HUMANO',
  }) async {
    if (_possuiSessaoRemota && !_salasLocais.containsKey(idSala)) {
      try {
        final resp = await http.post(
          Uri.parse('$apiLicitacoesUrl/api/disputas/salas/$idSala/lances'),
          headers: SessaoUsuario.headersAutenticados,
          body: jsonEncode({
            'valorLance': valorLance,
            'origem': origem,
          }),
        );
        if (resp.statusCode == 200 || resp.statusCode == 400) {
          return ResultadoEnvioLance.fromJson(
            jsonDecode(resp.body) as Map<String, dynamic>,
          );
        }
      } catch (_) {}
    }

    final local = _salasLocais[idSala];
    if (local == null) {
      return const ResultadoEnvioLance(
        aceito: false,
        mensagem: 'Sala de disputa não encontrada.',
        acionouProrrogacao: false,
      );
    }
    return _enviarLanceSalaLocal(local, valorLance, origem);
  }

  /// Encerra manualmente uma sessão de treino e sincroniza automaticamente o resultado no Funil.
  static Future<EstadoSalaDisputa?> encerrarSalaManual(int idSala) async {
    if (_possuiSessaoRemota && !_salasLocais.containsKey(idSala)) {
      try {
        final resp = await http.post(
          Uri.parse('$apiLicitacoesUrl/api/disputas/salas/$idSala/encerrar'),
          headers: SessaoUsuario.headersAutenticados,
        );
        if (resp.statusCode == 200) {
          invalidarCachesPainel();
          return EstadoSalaDisputa.fromJson(
            jsonDecode(resp.body) as Map<String, dynamic>,
          );
        }
      } catch (_) {}
    }

    final local = _salasLocais[idSala];
    if (local == null) return null;
    await _encerrarSalaLocal(local, manual: true);
    invalidarCachesPainel();
    return local.toEstado();
  }

  /// Abre assinatura contínua de eventos da sala (SSE quando online, ou loop reativo cancelável de 1s).
  static Stream<EstadoSalaDisputa> assinarSalaEmTempoReal(int idSala) {
    late final StreamController<EstadoSalaDisputa> controller;
    Timer? timerFallback;
    http.Client? sseClient;
    bool cancelado = false;

    void iniciarPollingCancelavel() {
      if (cancelado || controller.isClosed) return;
      timerFallback = Timer.periodic(const Duration(seconds: 1), (t) async {
        if (cancelado || controller.isClosed) {
          t.cancel();
          return;
        }
        final est = await obterEstadoSala(idSala);
        if (cancelado || controller.isClosed) return;
        if (est == null) {
          t.cancel();
          await controller.close();
          return;
        }
        controller.add(est);
        if (est.estaEncerrada) {
          t.cancel();
          await controller.close();
        }
      });
    }

    controller = StreamController<EstadoSalaDisputa>(
      onListen: () async {
        final inicial =
            await obterEstadoSala(idSala, executarTickBotsLocais: false);
        if (cancelado || controller.isClosed) return;
        if (inicial != null) {
          controller.add(inicial);
          if (inicial.estaEncerrada) {
            await controller.close();
            return;
          }
        }

        if (_possuiSessaoRemota && !_salasLocais.containsKey(idSala)) {
          sseClient = http.Client();
          try {
            final req = http.Request(
              'GET',
              Uri.parse(
                '$apiLicitacoesUrl/api/disputas/salas/$idSala/eventos',
              ),
            );
            req.headers.addAll(SessaoUsuario.headersAutenticados);
            req.headers['Accept'] = 'text/event-stream';

            final streamed =
                await sseClient!.send(req).timeout(const Duration(seconds: 6));
            if (streamed.statusCode == 200) {
              await for (final linha in streamed.stream
                  .transform(utf8.decoder)
                  .transform(const LineSplitter())) {
                if (cancelado || controller.isClosed) break;
                if (linha.startsWith('data:')) {
                  final rawJson = linha.substring(5).trim();
                  if (rawJson.isNotEmpty) {
                    final est = EstadoSalaDisputa.fromJson(
                      jsonDecode(rawJson) as Map<String, dynamic>,
                    );
                    if (est.estaEncerrada) invalidarCachesPainel();
                    if (!cancelado && !controller.isClosed) {
                      controller.add(est);
                    }
                    if (est.estaEncerrada) {
                      await controller.close();
                      return;
                    }
                  }
                }
              }
            }
          } catch (_) {
            // Fallback transparente para polling cancelável de 1s
          } finally {
            sseClient?.close();
            sseClient = null;
          }
        }

        iniciarPollingCancelavel();
      },
      onCancel: () {
        cancelado = true;
        timerFallback?.cancel();
        sseClient?.close();
      },
    );

    return controller.stream;
  }

  // ===========================================================================
  // MOTOR DE SIMULAÇÃO LOCAL (ESPELHO FIEL À LEI 14.133/2021 P/ MODO OFFLINE)
  // ===========================================================================

  static Future<EstadoSalaDisputa> _criarOuEntrarSalaLocal({
    required Edital edital,
    required String modoTempo,
    double? valorReferenciaBase,
    double? propostaInicialCliente,
    required int quantidadeBotsMercado,
  }) async {
    for (final existente in _salasLocais.values) {
      await _atualizarExpiracaoSalaLocal(existente);
      if (existente.edital.id == edital.id && existente.estaAtiva) {
        return existente.toEstado();
      }
    }

    final idSala = _seqSalaLocal++;
    final vlRef = edital.valorEstimado > 0
        ? edital.valorEstimado
        : (valorReferenciaBase != null && valorReferenciaBase > 0
            ? valorReferenciaBase
            : 100000.0);
    final intervalo = max(10.0, (vlRef * 0.002 * 100).roundToDouble() / 100);

    final (modoNorm, durInicial, janProrrog, durProrrog) = switch (modoTempo) {
      'RAPIDO_45S' => ('RAPIDO_45S', 45, 15, 15),
      'OFICIAL_10M' => ('OFICIAL_10M', 600, 120, 120),
      _ => ('DEMO_90S', 90, 20, 20),
    };

    final agora = DateTime.now().toUtc();
    final propCliente = (propostaInicialCliente != null &&
            propostaInicialCliente > 0 &&
            propostaInicialCliente <= vlRef)
        ? propostaInicialCliente
        : vlRef;

    final participantes = <_ParticipanteLocal>[
      _ParticipanteLocal(
        idParticipante: 1,
        apelidoAnonimo: 'FORNECEDOR #01',
        razaoSocial: SessaoUsuario.razaoSocial.isNotEmpty
            ? SessaoUsuario.razaoSocial
            : 'Sua Empresa LTDA',
        porte: 'EPP',
        ehMinhaEmpresa: true,
        perfilBot: 'HUMANO',
        propostaInicial: propCliente,
        ultimoLance: propCliente,
        horarioUltimoLance: agora,
      ),
    ];

    final lances = <LanceHistorico>[
      LanceHistorico(
        idLance: 1,
        identificacaoAutor: 'FORNECEDOR #01 • VOCÊ',
        ehMinhaEmpresa: true,
        valorLance: propCliente,
        origem: 'PROPOSTA_INICIAL',
        acionouProrrogacao: false,
        horarioLanceUtc: agora,
      ),
    ];

    const botsCatalogo = [
      ('Alfa Suprimentos Governamentais LTDA', 'EPP', 'COMPETITIVO', 0.80),
      ('TechSul Engenharia e Sistemas EPP', 'EPP', 'CONSERVADOR', 0.82),
      ('Vanguarda Comercial Licitante ME', 'ME', 'AGRESSIVO', 0.78),
      ('BrasilCorp Suprimentos LTDA', 'MEDIO', 'COMPETITIVO', 0.84),
    ];

    final rng = Random(edital.id + idSala);
    final qtdBots = quantidadeBotsMercado.clamp(2, 4);
    for (var i = 0; i < qtdBots; i++) {
      final b = botsCatalogo[i % botsCatalogo.length];
      final apelido = 'FORNECEDOR #${(i + 2).toString().padLeft(2, '0')}';
      final propBot =
          ((vlRef * (0.985 + rng.nextDouble() * 0.015)) * 100).roundToDouble() /
              100;
      final pisoBot = ((vlRef * b.$4) * 100).roundToDouble() / 100;

      participantes.add(
        _ParticipanteLocal(
          idParticipante: i + 2,
          apelidoAnonimo: apelido,
          razaoSocial: b.$1,
          porte: b.$2,
          ehMinhaEmpresa: false,
          perfilBot: b.$3,
          propostaInicial: propBot,
          ultimoLance: propBot,
          pisoOcultoBot: pisoBot,
          horarioUltimoLance: agora.add(Duration(milliseconds: i + 1)),
          proximoTurnoBot: agora.add(Duration(seconds: 3 + i * 2)),
        ),
      );

      lances.insert(
        0,
        LanceHistorico(
          idLance: i + 2,
          identificacaoAutor: apelido,
          ehMinhaEmpresa: false,
          valorLance: propBot,
          origem: 'PROPOSTA_INICIAL',
          acionouProrrogacao: false,
          horarioLanceUtc: agora.add(Duration(milliseconds: i + 1)),
        ),
      );
    }

    final sala = _SalaLocalSimulada(
      idSala: idSala,
      edital: edital,
      modoTempo: modoNorm,
      statusSala: 'ABERTA',
      valorReferencia: vlRef,
      intervaloMinimo: intervalo,
      janelaProrrogacaoSegundos: janProrrog,
      duracaoProrrogacaoSegundos: durProrrog,
      dataAberturaUtc: agora,
      dataFimPrevistoUtc: agora.add(Duration(seconds: durInicial)),
      participantes: participantes,
      lances: lances,
      mensagens: [
        MensagemPregoeiro(
          idMensagem: 1,
          tipoEvento: 'ABERTURA',
          autor: 'Pregoeiro Eletrônico (Sistema)',
          mensagem:
              'Sessão pública iniciada (Modo Aberto — Lei nº 14.133/2021). Intervalo mínimo entre lances: ${formatarMoeda(intervalo)}. Lances nos últimos ${janProrrog}s acionam prorrogação automática de +${durProrrog}s.',
          horarioUtc: agora,
        ),
      ],
    );

    _salasLocais[idSala] = sala;
    await _sincronizarFunilLocal(edital, 'PARTICIPANDO');
    return sala.toEstado();
  }

  static Future<ResultadoEnvioLance> _enviarLanceSalaLocal(
    _SalaLocalSimulada sala,
    double valorBruto,
    String origem,
  ) async {
    await _atualizarExpiracaoSalaLocal(sala);
    if (!sala.estaAtiva) {
      return ResultadoEnvioLance(
        aceito: false,
        mensagem: 'A etapa competitiva de lances já foi encerrada.',
        acionouProrrogacao: false,
        salaAtualizada: sala.toEstado(),
      );
    }

    final valor = (valorBruto * 100).roundToDouble() / 100;
    if (valor <= 0) {
      return ResultadoEnvioLance(
        aceito: false,
        mensagem: 'O valor do lance deve ser maior que zero.',
        acionouProrrogacao: false,
        salaAtualizada: sala.toEstado(),
      );
    }

    final meu = sala.participantes.firstWhere((p) => p.ehMinhaEmpresa);
    final tetoProprio =
        ((meu.ultimoLance - sala.intervaloMinimo) * 100).roundToDouble() / 100;

    if (valor > tetoProprio) {
      return ResultadoEnvioLance(
        aceito: false,
        mensagem:
            'Seu lance deve ser igual ou inferior a ${formatarMoeda(tetoProprio)} (redução mínima de ${formatarMoeda(sala.intervaloMinimo)} sobre seu último lance).',
        acionouProrrogacao: false,
        salaAtualizada: sala.toEstado(),
      );
    }

    final menorSala = sala.menorLanceAtual;
    final tetoLider =
        ((menorSala - sala.intervaloMinimo) * 100).roundToDouble() / 100;
    if (valor <= menorSala && valor > tetoLider) {
      return ResultadoEnvioLance(
        aceito: false,
        mensagem:
            'Para cobrir o 1º colocado (${formatarMoeda(menorSala)}), o lance máximo permitido é ${formatarMoeda(tetoLider)}.',
        acionouProrrogacao: false,
        salaAtualizada: sala.toEstado(),
      );
    }

    final prorrogou = _registrarLanceInternoLocal(
      sala: sala,
      participante: meu,
      valor: valor,
      origem: origem,
    );

    return ResultadoEnvioLance(
      aceito: true,
      mensagem: prorrogou
          ? 'Lance de ${formatarMoeda(valor)} registrado! Sessão prorrogada automaticamente por +${sala.duracaoProrrogacaoSegundos}s.'
          : 'Lance de ${formatarMoeda(valor)} registrado com sucesso.',
      acionouProrrogacao: prorrogou,
      salaAtualizada: sala.toEstado(),
    );
  }

  static bool _registrarLanceInternoLocal({
    required _SalaLocalSimulada sala,
    required _ParticipanteLocal participante,
    required double valor,
    required String origem,
  }) {
    final agora = DateTime.now().toUtc();
    final menorAntes = sala.menorLanceAtual;
    final segRestantes =
        sala.dataFimPrevistoUtc.difference(agora).inMilliseconds / 1000.0;
    final prorrogou = segRestantes <= sala.janelaProrrogacaoSegundos;

    participante.ultimoLance = valor;
    participante.horarioUltimoLance = agora;

    if (prorrogou) {
      sala.statusSala = 'EM_PRORROGACAO';
      sala.quantidadeProrrogacoes++;
      sala.dataFimPrevistoUtc =
          agora.add(Duration(seconds: sala.duracaoProrrogacaoSegundos));
    }

    sala.lances.insert(
      0,
      LanceHistorico(
        idLance: sala.lances.length + 1,
        identificacaoAutor: participante.ehMinhaEmpresa
            ? '${participante.apelidoAnonimo} • VOCÊ'
            : participante.apelidoAnonimo,
        ehMinhaEmpresa: participante.ehMinhaEmpresa,
        valorLance: valor,
        origem: origem,
        acionouProrrogacao: prorrogou,
        horarioLanceUtc: agora,
      ),
    );

    if (prorrogou) {
      sala.mensagens.insert(
        0,
        MensagemPregoeiro(
          idMensagem: sala.mensagens.length + 1,
          tipoEvento: 'PRORROGACAO',
          autor: 'Pregoeiro Eletrônico (Sistema)',
          mensagem:
              'Prorrogação automática acionada (+${sala.duracaoProrrogacaoSegundos}s) após lance de ${participante.apelidoAnonimo} no valor de ${formatarMoeda(valor)}!',
          horarioUtc: agora,
        ),
      );
    } else if (valor < menorAntes) {
      sala.mensagens.insert(
        0,
        MensagemPregoeiro(
          idMensagem: sala.mensagens.length + 1,
          tipoEvento: 'NOVO_LIDER',
          autor: 'Pregoeiro Eletrônico (Sistema)',
          mensagem:
              'Novo menor lance registrado por ${participante.apelidoAnonimo}: ${formatarMoeda(valor)}.',
          horarioUtc: agora,
        ),
      );
    }

    return prorrogou;
  }

  static Future<void> _processarTickSalaLocal(_SalaLocalSimulada sala) async {
    await _atualizarExpiracaoSalaLocal(sala);
    if (!sala.estaAtiva) return;

    final agora = DateTime.now().toUtc();
    final ordenados = sala.participantesOrdenados;
    final lider = ordenados.first;

    for (final bot in sala.participantes) {
      if (bot.ehMinhaEmpresa || bot.idParticipante == lider.idParticipante) {
        continue;
      }
      if (bot.proximoTurnoBot != null && bot.proximoTurnoBot!.isAfter(agora)) {
        continue;
      }

      final segRest = sala.dataFimPrevistoUtc.difference(agora).inSeconds;
      if (bot.perfilBot == 'CONSERVADOR' && segRest > 40) {
        bot.proximoTurnoBot = agora.add(const Duration(seconds: 5));
        continue;
      }

      final mult = bot.perfilBot == 'AGRESSIVO' ? 2 : 1;
      var novoValor =
          ((sala.menorLanceAtual - sala.intervaloMinimo * mult) * 100)
                  .roundToDouble() /
              100;
      final piso = bot.pisoOcultoBot ?? (sala.valorReferencia * 0.80);

      if (novoValor < piso &&
          (sala.menorLanceAtual - sala.intervaloMinimo) >= piso) {
        novoValor =
            ((sala.menorLanceAtual - sala.intervaloMinimo) * 100)
                    .roundToDouble() /
                100;
      }

      if (novoValor >= piso && novoValor > 0) {
        _registrarLanceInternoLocal(
          sala: sala,
          participante: bot,
          valor: novoValor,
          origem: 'BOT_MERCADO',
        );
        bot.proximoTurnoBot = agora.add(const Duration(seconds: 5));
        break;
      } else {
        bot.proximoTurnoBot = agora.add(const Duration(seconds: 25));
      }
    }
  }

  static Future<void> _atualizarExpiracaoSalaLocal(
    _SalaLocalSimulada sala,
  ) async {
    if (sala.estaAtiva &&
        !sala.dataFimPrevistoUtc.isAfter(DateTime.now().toUtc())) {
      await _encerrarSalaLocal(sala, manual: false);
    }
  }

  static Future<void> _encerrarSalaLocal(
    _SalaLocalSimulada sala, {
    required bool manual,
  }) async {
    if (!sala.estaAtiva) return;
    final agora = DateTime.now().toUtc();
    sala.statusSala = 'ENCERRADA';
    sala.dataEncerramentoUtc = agora;

    final ranking = sala.participantesOrdenados;
    final vencedor = ranking.first;
    final econ = sala.valorReferencia > 0
        ? (((sala.valorReferencia - vencedor.ultimoLance) /
                    sala.valorReferencia) *
                100)
            .toStringAsFixed(1)
        : '0.0';

    sala.mensagens.insert(
      0,
      MensagemPregoeiro(
        idMensagem: sala.mensagens.length + 1,
        tipoEvento: 'ENCERRAMENTO',
        autor: 'Pregoeiro Eletrônico (Sistema)',
        mensagem:
            'Sessão encerrada${manual ? " manualmente" : ""}! 1º Colocado: ${vencedor.razaoSocial} pelo valor de ${formatarMoeda(vencedor.ultimoLance)} (economia de $econ%). Funil atualizado automaticamente.',
        horarioUtc: agora,
      ),
    );

    final venci = vencedor.ehMinhaEmpresa;
    await _sincronizarFunilLocal(sala.edital, venci ? 'GANHOU' : 'PERDEU');
  }

  static Future<void> _sincronizarFunilLocal(
    Edital edital,
    String novoStatus,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final overridesRaw = prefs.getString('licithub_funil_overrides');
      final overrides = overridesRaw != null
          ? Map<String, dynamic>.from(jsonDecode(overridesRaw) as Map)
          : <String, dynamic>{};
      overrides['${edital.id}'] = novoStatus;
      await prefs.setString('licithub_funil_overrides', jsonEncode(overrides));

      // Também guarda lista local de acompanhamentos da Sandbox para exibição offline no Funil
      final rawLocal = prefs.getString('licithub_funil_sandbox_cards');
      final cards = rawLocal != null
          ? List<Map<String, dynamic>>.from(
              (jsonDecode(rawLocal) as List<dynamic>)
                  .map((e) => Map<String, dynamic>.from(e as Map)),
            )
          : <Map<String, dynamic>>[];

      final idx = cards.indexWhere((c) => c['idLicitacao'] == edital.id);
      final registro = <String, dynamic>{
        'idAcompanhamento': edital.id,
        'idLicitacao': edital.id,
        'status': novoStatus,
        'numeroControlePncp': edital.numeroControlePncp,
        'titulo': edital.titulo,
        'orgao': edital.orgao,
        'objeto': edital.objeto,
        'valorEstimado': edital.valorEstimado,
        'uf': edital.uf,
        'dataEncerramentoProposta': edital.dataEncerramento,
      };
      if (idx >= 0) {
        cards[idx] = registro;
      } else {
        cards.insert(0, registro);
      }
      await prefs.setString('licithub_funil_sandbox_cards', jsonEncode(cards));
      invalidarCachesPainel();
    } catch (_) {}
  }

  static List<Edital> _editaisVigentesExemploLocal() {
    final prazoFuturo =
        DateTime.now().add(const Duration(days: 12)).toIso8601String();
    return [
      Edital(
        id: 501,
        numeroControlePncp: '00394460000141-1-000142/2026',
        titulo: 'Pregão Eletrônico 142/2026',
        orgao: 'Ministério da Gestão e da Inovação em Serviços Públicos',
        cnpjOrgao: '00394460000141',
        objeto:
            'Contratação de plataforma web em nuvem (SaaS), licenciamento e suporte técnico especializado em TI.',
        valorEstimado: 240000.00,
        valor: 'R\$ 240.000,00',
        uf: 'DF',
        municipio: 'Brasília',
        situacao: 'Divulgada no PNCP (Aberta)',
        dataEncerramento: prazoFuturo,
      ),
      Edital(
        id: 502,
        numeroControlePncp: '46156208000182-1-000089/2026',
        titulo: 'Pregão Eletrônico 089/2026',
        orgao: 'Prefeitura Municipal de Santos',
        cnpjOrgao: '46156208000182',
        objeto:
            'Aquisição de estações de trabalho, notebooks corporativos e equipamentos de rede para secretarias municipais.',
        valorEstimado: 78500.00,
        valor: 'R\$ 78.500,00',
        uf: 'SP',
        municipio: 'Santos',
        situacao: 'Divulgada no PNCP (Aberta)',
        dataEncerramento: prazoFuturo,
      ),
      Edital(
        id: 503,
        numeroControlePncp: '46379400000150-1-000215/2026',
        titulo: 'Concorrência Eletrônica 215/2026',
        orgao: 'Secretaria Estadual da Saúde de São Paulo',
        cnpjOrgao: '46379400000150',
        objeto:
            'Fornecimento de equipamentos médico-hospitalares e monitores multiparamétricos para unidades estaduais.',
        valorEstimado: 420000.00,
        valor: 'R\$ 420.000,00',
        uf: 'SP',
        municipio: 'São Paulo',
        situacao: 'Divulgada no PNCP (Aberta)',
        dataEncerramento: prazoFuturo,
      ),
    ];
  }
}

class _ParticipanteLocal {
  final int idParticipante;
  final String apelidoAnonimo;
  final String razaoSocial;
  final String porte;
  final bool ehMinhaEmpresa;
  final String perfilBot;
  final double propostaInicial;
  double ultimoLance;
  final double? pisoOcultoBot;
  DateTime horarioUltimoLance;
  DateTime? proximoTurnoBot;

  _ParticipanteLocal({
    required this.idParticipante,
    required this.apelidoAnonimo,
    required this.razaoSocial,
    required this.porte,
    required this.ehMinhaEmpresa,
    required this.perfilBot,
    required this.propostaInicial,
    required this.ultimoLance,
    this.pisoOcultoBot,
    required this.horarioUltimoLance,
    this.proximoTurnoBot,
  });
}

class _SalaLocalSimulada {
  final int idSala;
  final Edital edital;
  final String modoTempo;
  String statusSala;
  final double valorReferencia;
  final double intervaloMinimo;
  final int janelaProrrogacaoSegundos;
  final int duracaoProrrogacaoSegundos;
  int quantidadeProrrogacoes = 0;
  final DateTime dataAberturaUtc;
  DateTime dataFimPrevistoUtc;
  DateTime? dataEncerramentoUtc;
  final List<_ParticipanteLocal> participantes;
  final List<LanceHistorico> lances;
  final List<MensagemPregoeiro> mensagens;

  _SalaLocalSimulada({
    required this.idSala,
    required this.edital,
    required this.modoTempo,
    required this.statusSala,
    required this.valorReferencia,
    required this.intervaloMinimo,
    required this.janelaProrrogacaoSegundos,
    required this.duracaoProrrogacaoSegundos,
    required this.dataAberturaUtc,
    required this.dataFimPrevistoUtc,
    required this.participantes,
    required this.lances,
    required this.mensagens,
  });

  bool get estaAtiva =>
      statusSala == 'ABERTA' || statusSala == 'EM_PRORROGACAO';

  List<_ParticipanteLocal> get participantesOrdenados {
    final copia = [...participantes];
    copia.sort((a, b) {
      final cmpVal = a.ultimoLance.compareTo(b.ultimoLance);
      if (cmpVal != 0) return cmpVal;
      return a.horarioUltimoLance.compareTo(b.horarioUltimoLance);
    });
    return copia;
  }

  double get menorLanceAtual => participantesOrdenados.first.ultimoLance;

  SalaDisputaResumo toResumo() {
    final rk = participantesOrdenados;
    final idxMeu = rk.indexWhere((p) => p.ehMinhaEmpresa);
    final seg = estaAtiva
        ? max(0, dataFimPrevistoUtc.difference(DateTime.now().toUtc()).inSeconds)
        : 0;

    return SalaDisputaResumo(
      idSala: idSala,
      idLicitacao: edital.id,
      numeroControlePncp: edital.numeroControlePncp,
      numeroEdital: edital.titulo,
      modalidade: edital.titulo,
      orgao: edital.orgao,
      uf: edital.uf,
      objeto: edital.objeto,
      modoTempo: modoTempo,
      statusSala: statusSala,
      valorReferencia: valorReferencia,
      menorLanceAtual: menorLanceAtual,
      intervaloMinimo: intervaloMinimo,
      segundosRestantes: seg,
      totalParticipantes: participantes.length,
      minhaPosicao: idxMeu >= 0 ? idxMeu + 1 : null,
      meuUltimoLance: idxMeu >= 0 ? rk[idxMeu].ultimoLance : null,
      dataAberturaUtc: dataAberturaUtc,
    );
  }

  EstadoSalaDisputa toEstado() {
    final revelar = statusSala == 'ENCERRADA';
    final ordenados = participantesOrdenados;
    final ranking = <ParticipanteRanking>[];
    final mapaNomes = <String, String>{};

    for (var i = 0; i < ordenados.length; i++) {
      final p = ordenados[i];
      final nome = revelar
          ? (p.ehMinhaEmpresa ? '${p.razaoSocial} (VOCÊ)' : p.razaoSocial)
          : (p.ehMinhaEmpresa ? '${p.apelidoAnonimo} • VOCÊ' : p.apelidoAnonimo);
      mapaNomes[p.apelidoAnonimo] = nome;

      final desc = valorReferencia > 0
          ? max(0.0, ((valorReferencia - p.ultimoLance) / valorReferencia) * 100)
          : 0.0;

      ranking.add(
        ParticipanteRanking(
          posicao: i + 1,
          idParticipante: p.idParticipante,
          identificacaoExibida: nome,
          porte: p.porte,
          ehMinhaEmpresa: p.ehMinhaEmpresa,
          ehBotMercado: !p.ehMinhaEmpresa,
          propostaInicial: p.propostaInicial,
          ultimoLance: p.ultimoLance,
          descontoPercentual: (desc * 100).roundToDouble() / 100,
          horarioUltimoLanceUtc: p.horarioUltimoLance,
        ),
      );
    }

    final lancesMapeados = lances.map((l) {
      if (!revelar) return l;
      final chaveBase = l.identificacaoAutor.split(' • ').first;
      return LanceHistorico(
        idLance: l.idLance,
        identificacaoAutor: mapaNomes[chaveBase] ?? l.identificacaoAutor,
        ehMinhaEmpresa: l.ehMinhaEmpresa,
        valorLance: l.valorLance,
        origem: l.origem,
        acionouProrrogacao: l.acionouProrrogacao,
        horarioLanceUtc: l.horarioLanceUtc,
      );
    }).toList();

    final menor = menorLanceAtual;
    final sugerido =
        max(0.01, ((menor - intervaloMinimo) * 100).roundToDouble() / 100);
    final econ = valorReferencia > 0
        ? (((valorReferencia - menor) / valorReferencia) * 10000)
                .roundToDouble() /
            100
        : 0.0;
    final seg = estaAtiva
        ? max(
            0,
            (dataFimPrevistoUtc
                        .difference(DateTime.now().toUtc())
                        .inMilliseconds /
                    1000)
                .ceil(),
          )
        : 0;

    final meu = ranking.where((r) => r.ehMinhaEmpresa).firstOrNull;
    final statusFunil = meu == null
        ? null
        : revelar
            ? (meu.posicao == 1 ? 'GANHOU' : 'PERDEU')
            : 'PARTICIPANDO';

    return EstadoSalaDisputa(
      idSala: idSala,
      idLicitacao: edital.id,
      numeroControlePncp: edital.numeroControlePncp,
      numeroEdital: edital.titulo,
      modalidade: edital.titulo,
      orgao: edital.orgao,
      municipio: edital.municipio,
      uf: edital.uf,
      objeto: edital.objeto,
      modoTempo: modoTempo,
      statusSala: statusSala,
      valorReferencia: valorReferencia,
      intervaloMinimo: intervaloMinimo,
      menorLanceAtual: menor,
      proximoLanceCoberturaSugerido: sugerido,
      economiaPercentual: econ,
      segundosRestantes: seg,
      janelaProrrogacaoSegundos: janelaProrrogacaoSegundos,
      duracaoProrrogacaoSegundos: duracaoProrrogacaoSegundos,
      quantidadeProrrogacoes: quantidadeProrrogacoes,
      minhaPosicao: meu?.posicao,
      meuUltimoLance: meu?.ultimoLance,
      statusFunilSincronizado: statusFunil,
      dataAberturaUtc: dataAberturaUtc,
      dataFimPrevistoUtc: dataFimPrevistoUtc,
      dataEncerramentoUtc: dataEncerramentoUtc,
      ranking: ranking,
      ultimosLances: lancesMapeados,
      mensagensPregoeiro: mensagens,
    );
  }
}
