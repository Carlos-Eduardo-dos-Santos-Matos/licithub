import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;
import '../modelos/disputa_modelos.dart';
import '../modelos/robo_lances_modelos.dart';
import 'api_servico.dart';
import 'cofre_servico.dart';
import 'disputa_sandbox_servico.dart';
import 'formatadores.dart';

/// Cliente do Robô Automático de Lances (`/api/disputas/salas/{id}/robo/*`)
/// com motor espelho local de Pesos e Contrapesos para operação offline e testes.
class RoboLancesServico {
  const RoboLancesServico._();

  static final Map<int, _EstadoRoboLocal> _robosLocais = {};

  static bool get _possuiSessaoRemota {
    final t = SessaoUsuario.accessToken;
    return t != null &&
        t.isNotEmpty &&
        !t.startsWith('local-') &&
        !t.startsWith('local_');
  }

  static void limparEstadoLocalTestes() {
    _robosLocais.clear();
  }

  /// Calcula uma sugestão inicial de Piso Mínimo (Stop-Loss) usando a margem alvo salva no Cofre.
  static Future<double> sugerirPisoPeloCofre(double valorReferencia) async {
    double fatorPiso = 0.85;
    try {
      final perfil = await CofreServico.carregarPerfilCofre();
      final margem = perfil?.perfilamento.margemMinimaAlvoPercentual;
      if (margem != null && margem >= 5 && margem <= 50) {
        // Ex.: margem mínima de 18% -> sugere piso conservador em ~82% do estimado
        fatorPiso = (100 - margem) / 100.0;
      }
    } catch (_) {}
    return ((valorReferencia * fatorPiso) * 100).roundToDouble() / 100;
  }

  static Future<EstadoRoboEmpresa> obterEstadoRobo(
    int idSala, {
    EstadoSalaDisputa? salaAtual,
  }) async {
    if (_possuiSessaoRemota && !_robosLocais.containsKey(idSala)) {
      try {
        final resp = await http.get(
          Uri.parse('$apiLicitacoesUrl/api/disputas/salas/$idSala/robo'),
          headers: SessaoUsuario.headersAutenticados,
        );
        if (resp.statusCode == 200) {
          return EstadoRoboEmpresa.fromJson(
            jsonDecode(resp.body) as Map<String, dynamic>,
          );
        }
      } catch (_) {}
    }

    final local = _robosLocais[idSala];
    if (local == null) {
      final pisoSug = salaAtual != null
          ? await sugerirPisoPeloCofre(salaAtual.valorReferencia)
          : 0.0;
      return EstadoRoboEmpresa(
        idSala: idSala,
        configurado: false,
        ativo: false,
        killSwitchAcionado: false,
        modoExecucao: 'AUTOMATICO',
        estrategia: 'EQUILIBRADA',
        valorPisoMinimo: pisoSug,
        tipoDegrau: 'INTERVALO_EDITAL',
        valorDegrau: 0,
        cooldownSegundos: 4,
        limiteQuedaUnicaPercentual: 5.0,
        maxLancesSessao: 30,
        lancesEnviados: 0,
        ultimoStatus: 'NAO_CONFIGURADO',
        ultimoScorePonderado: 0,
        auditoria: const [],
      );
    }

    if (salaAtual != null) {
      await _avaliarCicloLocal(local, salaAtual);
    }
    return local.toDto();
  }

  static Future<EstadoRoboEmpresa> salvarConfiguracao({
    required int idSala,
    required ConfigurarRoboPayload payload,
    EstadoSalaDisputa? salaAtual,
  }) async {
    if (payload.valorPisoMinimo <= 0) {
      throw Exception(
        'Informe um valor de Piso Mínimo (Stop-Loss) maior que zero.',
      );
    }

    if (_possuiSessaoRemota && !_robosLocais.containsKey(idSala)) {
      try {
        final resp = await http.put(
          Uri.parse('$apiLicitacoesUrl/api/disputas/salas/$idSala/robo'),
          headers: SessaoUsuario.headersAutenticados,
          body: jsonEncode(payload.toJson()),
        );
        if (resp.statusCode == 200) {
          return EstadoRoboEmpresa.fromJson(
            jsonDecode(resp.body) as Map<String, dynamic>,
          );
        }
        if (resp.statusCode == 400) {
          final m = jsonDecode(resp.body) as Map<String, dynamic>;
          throw Exception(m['detail']?.toString() ?? 'Configuração inválida.');
        }
      } catch (e) {
        if (e.toString().contains('Stop-Loss') ||
            e.toString().contains('Configuração inválida')) {
          rethrow;
        }
      }
    }

    final existente = _robosLocais[idSala] ?? _EstadoRoboLocal(idSala: idSala);
    existente.configurado = true;
    existente.ativo = payload.ativo;
    if (payload.ativo) existente.killSwitchAcionado = false;
    existente.modoExecucao = payload.modoExecucao;
    existente.estrategia = payload.estrategia;
    existente.valorPisoMinimo = payload.valorPisoMinimo;
    existente.tipoDegrau = payload.tipoDegrau;
    existente.valorDegrau = payload.valorDegrau;
    existente.cooldownSegundos = payload.cooldownSegundos.clamp(2, 60);
    existente.limiteQuedaUnicaPercentual =
        payload.limiteQuedaUnicaPercentual.clamp(0.5, 50.0);
    existente.maxLancesSessao = payload.maxLancesSessao.clamp(1, 200);
    existente.ultimoStatus = payload.ativo ? 'ATIVO_MONITORANDO' : 'PAUSADO';
    existente.lanceSugeridoPendente = null;
    existente.motivoSugestaoPendente = null;
    existente.registrarAuditoria(
      decisao: 'CONFIGURACAO_ATUALIZADA',
      menorSala: salaAtual?.menorLanceAtual ?? payload.valorPisoMinimo,
      lanceCalc: null,
      score: 0,
      justificativa: payload.ativo
          ? 'Robô ATIVADO (${payload.modoExecucao} • ${payload.estrategia}) com Stop-Loss em ${formatarMoeda(payload.valorPisoMinimo)}.'
          : 'Robô PAUSADO pelo operador (Stop-Loss: ${formatarMoeda(payload.valorPisoMinimo)}).',
    );
    _robosLocais[idSala] = existente;

    if (salaAtual != null && payload.ativo) {
      await _avaliarCicloLocal(existente, salaAtual);
    }

    return existente.toDto();
  }

  static Future<EstadoRoboEmpresa> acionarKillSwitch(
    int idSala, {
    EstadoSalaDisputa? salaAtual,
  }) async {
    if (_possuiSessaoRemota && !_robosLocais.containsKey(idSala)) {
      try {
        final resp = await http.post(
          Uri.parse(
            '$apiLicitacoesUrl/api/disputas/salas/$idSala/robo/kill-switch',
          ),
          headers: SessaoUsuario.headersAutenticados,
        );
        if (resp.statusCode == 200) {
          return EstadoRoboEmpresa.fromJson(
            jsonDecode(resp.body) as Map<String, dynamic>,
          );
        }
      } catch (_) {}
    }

    final local = _robosLocais[idSala] ?? _EstadoRoboLocal(idSala: idSala);
    local.ativo = false;
    local.killSwitchAcionado = true;
    local.ultimoStatus = 'KILL_SWITCH';
    local.lanceSugeridoPendente = null;
    local.motivoSugestaoPendente = null;
    local.registrarAuditoria(
      decisao: 'KILL_SWITCH_ACIONADO',
      menorSala: salaAtual?.menorLanceAtual ?? 0,
      lanceCalc: null,
      score: 0,
      justificativa:
          'PARADA DE EMERGÊNCIA (Kill Switch) acionada: robô desligado imediatamente e sugestões pendentes canceladas.',
    );
    _robosLocais[idSala] = local;
    return local.toDto();
  }

  static Future<({ResultadoEnvioLance resultado, EstadoRoboEmpresa estadoRobo})>
      aprovarSugestaoAssistida(int idSala) async {
    if (_possuiSessaoRemota && !_robosLocais.containsKey(idSala)) {
      try {
        final resp = await http.post(
          Uri.parse(
            '$apiLicitacoesUrl/api/disputas/salas/$idSala/robo/aprovar-sugestao',
          ),
          headers: SessaoUsuario.headersAutenticados,
        );
        if (resp.statusCode == 200 || resp.statusCode == 400) {
          final map = jsonDecode(resp.body) as Map<String, dynamic>;
          return (
            resultado: ResultadoEnvioLance.fromJson(
              map['resultado'] as Map<String, dynamic>,
            ),
            estadoRobo: EstadoRoboEmpresa.fromJson(
              map['estadoRobo'] as Map<String, dynamic>,
            ),
          );
        }
      } catch (_) {}
    }

    final local = _robosLocais[idSala];
    final sugerido = local?.lanceSugeridoPendente;
    if (local == null || sugerido == null || sugerido <= 0) {
      final est = await obterEstadoRobo(idSala);
      return (
        resultado: const ResultadoEnvioLance(
          aceito: false,
          mensagem: 'Não há sugestão pendente do robô para aprovar.',
          acionouProrrogacao: false,
        ),
        estadoRobo: est,
      );
    }

    final res = await DisputaSandboxServico.enviarLance(
      idSala: idSala,
      valorLance: sugerido,
      origem: 'ROBO_CLIENTE',
    );

    local.lanceSugeridoPendente = null;
    local.motivoSugestaoPendente = null;
    if (res.aceito) {
      local.lancesEnviados++;
      local.ultimoLanceRoboUtc = DateTime.now().toUtc();
      local.ultimoStatus = 'LANCE_APROVADO';
    } else {
      local.ultimoStatus = 'ERRO_ENVIO';
    }
    local.registrarAuditoria(
      decisao: res.aceito ? 'LANCE_ENVIADO' : 'ERRO_ENVIO',
      menorSala: res.salaAtualizada?.menorLanceAtual ?? sugerido,
      lanceCalc: sugerido,
      score: 100,
      justificativa: res.aceito
          ? 'Sugestão do Robô APROVADA pelo operador e enviada (${formatarMoeda(sugerido)}).'
          : 'Falha ao enviar sugestão aprovada: ${res.mensagem}',
    );
    return (resultado: res, estadoRobo: local.toDto());
  }

  static Future<void> _avaliarCicloLocal(
    _EstadoRoboLocal cfg,
    EstadoSalaDisputa sala,
  ) async {
    final agora = DateTime.now().toUtc();
    cfg.ultimaAvaliacaoUtc = agora;

    if (cfg.killSwitchAcionado || !cfg.ativo || !sala.estaAtiva) {
      if (sala.estaEncerrada) cfg.ultimoStatus = 'SALA_ENCERRADA';
      return;
    }

    if (sala.minhaPosicao == 1) {
      cfg.ultimoStatus = 'LIDERANDO';
      cfg.ultimoScorePonderado = 100;
      return;
    }

    if (cfg.lancesEnviados >= cfg.maxLancesSessao) {
      cfg.ativo = false;
      cfg.ultimoStatus = 'LIMITE_LANCES';
      cfg.registrarAuditoria(
        decisao: 'BLOQUEADO_LIMITE_LANCES',
        menorSala: sala.menorLanceAtual,
        lanceCalc: null,
        score: 0,
        justificativa:
            'Trava de segurança: limite máximo de ${cfg.maxLancesSessao} lances automáticos atingido.',
      );
      return;
    }

    if (cfg.ultimoLanceRoboUtc != null &&
        agora.difference(cfg.ultimoLanceRoboUtc!).inSeconds <
            max(2, cfg.cooldownSegundos)) {
      cfg.ultimoStatus = 'COOLDOWN';
      return;
    }

    // Calcula degrau efetivo >= intervalo mínimo do edital
    double degrau = sala.intervaloMinimo;
    if (cfg.tipoDegrau == 'FIXO' && cfg.valorDegrau > 0) {
      degrau = max(sala.intervaloMinimo, cfg.valorDegrau);
    } else if (cfg.tipoDegrau == 'PERCENTUAL' && cfg.valorDegrau > 0) {
      final pctVal =
          ((sala.menorLanceAtual * (cfg.valorDegrau / 100.0)) * 100)
                  .roundToDouble() /
              100;
      degrau = max(sala.intervaloMinimo, pctVal);
    }

    var candidato =
        ((sala.menorLanceAtual - degrau) * 100).roundToDouble() / 100;
    if (sala.meuUltimoLance != null) {
      final tetoProp =
          ((sala.meuUltimoLance! - sala.intervaloMinimo) * 100)
                  .roundToDouble() /
              100;
      if (candidato > tetoProp) candidato = tetoProp;
    }
    if (candidato < cfg.valorPisoMinimo) {
      final minEdital =
          ((sala.menorLanceAtual - sala.intervaloMinimo) * 100)
                  .roundToDouble() /
              100;
      if (minEdital >= cfg.valorPisoMinimo) candidato = minEdital;
    }

    // TRAVA STOP-LOSS (PISO MÍNIMO INEGOCIÁVEL)
    if (candidato < cfg.valorPisoMinimo || candidato <= 0) {
      cfg.ativo = false;
      cfg.ultimoStatus = 'BLOQUEADO_PISO';
      cfg.ultimoScorePonderado = 0;
      cfg.registrarAuditoria(
        decisao: 'BLOQUEADO_PISO_MINIMO',
        menorSala: sala.menorLanceAtual,
        lanceCalc: candidato,
        score: 0,
        justificativa:
            'STOP-LOSS acionado: cobrir ${formatarMoeda(sala.menorLanceAtual)} exigiria ${formatarMoeda(candidato)}, abaixo do piso mínimo de ${formatarMoeda(cfg.valorPisoMinimo)}. Robô pausado automaticamente.',
      );
      return;
    }

    // TRAVA DE QUEDA BRUSCA (CIRCUIT BREAKER)
    final baseComp = sala.meuUltimoLance ?? sala.valorReferencia;
    final quedaPct = sala.valorReferencia > 0
        ? max(0.0, ((baseComp - candidato) / sala.valorReferencia) * 100.0)
        : 0.0;
    if (quedaPct > cfg.limiteQuedaUnicaPercentual) {
      if (cfg.lanceSugeridoPendente != candidato) {
        cfg.lanceSugeridoPendente = candidato;
        cfg.ultimoStatus = 'BLOQUEADO_QUEDA_BRUSCA';
        cfg.ultimoScorePonderado = 30;
        final msg =
            'Trava de queda brusca: corte único de ${quedaPct.toStringAsFixed(1)}% excede o limite de ${cfg.limiteQuedaUnicaPercentual.toStringAsFixed(1)}%. Aguardando aprovação humana.';
        cfg.motivoSugestaoPendente = msg;
        cfg.registrarAuditoria(
          decisao: 'BLOQUEADO_QUEDA_BRUSCA',
          menorSala: sala.menorLanceAtual,
          lanceCalc: candidato,
          score: 30,
          justificativa: msg,
        );
      }
      return;
    }

    // PESOS DE ESTRATÉGIA (Tempo 40% • Margem 35% • Distância 25%)
    final emCritico = sala.statusSala == 'EM_PRORROGACAO' ||
        sala.segundosRestantes <= sala.janelaProrrogacaoSegundos;
    final pTempo = emCritico
        ? 100
        : sala.segundosRestantes <= 45
            ? 85
            : sala.segundosRestantes <= 90
                ? 68
                : 45;
    final faixa = max(1.0, sala.valorReferencia - cfg.valorPisoMinimo);
    final pMargem =
        (((candidato - cfg.valorPisoMinimo) / faixa) * 100).round().clamp(10, 100);
    final diffPct = sala.valorReferencia > 0
        ? (max(0.0, baseComp - sala.menorLanceAtual) / sala.valorReferencia) * 100
        : 0.0;
    final pDist = (95.0 - diffPct * 8.0).round().clamp(20, 100);
    final score =
        ((0.40 * pTempo) + (0.35 * pMargem) + (0.25 * pDist)).round().clamp(1, 100);
    cfg.ultimoScorePonderado = score;

    if (cfg.estrategia == 'CONSERVADORA' &&
        !emCritico &&
        sala.segundosRestantes > 30) {
      cfg.ultimoStatus = 'AGUARDANDO_SNIPER';
      return;
    }
    if (cfg.estrategia == 'EQUILIBRADA' && !emCritico && score < 55) {
      cfg.ultimoStatus = 'AVALIANDO_PESOS';
      return;
    }

    final resumo =
        'Score $score/100 [Tempo:$pTempo, Margem:$pMargem, Dist:$pDist]';

    if (cfg.modoExecucao == 'ASSISTIDO') {
      if (cfg.lanceSugeridoPendente != candidato) {
        cfg.lanceSugeridoPendente = candidato;
        cfg.ultimoStatus = 'AGUARDANDO_APROVACAO';
        final msg =
            'Modo Assistido (${cfg.estrategia} • $resumo): sugere cobrir ${formatarMoeda(sala.menorLanceAtual)} com ${formatarMoeda(candidato)}.';
        cfg.motivoSugestaoPendente = msg;
        cfg.registrarAuditoria(
          decisao: 'SUGESTAO_ASSISTIDA',
          menorSala: sala.menorLanceAtual,
          lanceCalc: candidato,
          score: score,
          justificativa: msg,
        );
      }
      return;
    }

    // MODO AUTOMÁTICO — dispara via conector
    final envio = await DisputaSandboxServico.enviarLance(
      idSala: sala.idSala,
      valorLance: candidato,
      origem: 'ROBO_CLIENTE',
    );
    if (envio.aceito) {
      cfg.lancesEnviados++;
      cfg.ultimoLanceRoboUtc = agora;
      cfg.ultimoStatus = 'LANCE_ENVIADO';
      cfg.lanceSugeridoPendente = null;
      cfg.motivoSugestaoPendente = null;
    } else {
      cfg.ultimoStatus = 'ERRO_ENVIO';
    }
    cfg.registrarAuditoria(
      decisao: envio.aceito ? 'LANCE_ENVIADO' : 'ERRO_ENVIO',
      menorSala: sala.menorLanceAtual,
      lanceCalc: candidato,
      score: score,
      justificativa: envio.aceito
          ? 'Estratégia ${cfg.estrategia} ($resumo): lance automático de ${formatarMoeda(candidato)} enviado respeitando piso de ${formatarMoeda(cfg.valorPisoMinimo)}.'
          : 'Rejeitado pela sala: ${envio.mensagem}',
    );
  }
}

class _EstadoRoboLocal {
  final int idSala;
  bool configurado = false;
  bool ativo = false;
  bool killSwitchAcionado = false;
  String modoExecucao = 'AUTOMATICO';
  String estrategia = 'EQUILIBRADA';
  double valorPisoMinimo = 0;
  String tipoDegrau = 'INTERVALO_EDITAL';
  double valorDegrau = 0;
  int cooldownSegundos = 4;
  double limiteQuedaUnicaPercentual = 5.0;
  int maxLancesSessao = 30;
  int lancesEnviados = 0;
  double? lanceSugeridoPendente;
  String? motivoSugestaoPendente;
  String ultimoStatus = 'PAUSADO';
  int ultimoScorePonderado = 0;
  DateTime? ultimoLanceRoboUtc;
  DateTime? ultimaAvaliacaoUtc;
  final List<EventoAuditoriaRobo> auditoria = [];

  _EstadoRoboLocal({required this.idSala});

  void registrarAuditoria({
    required String decisao,
    required double menorSala,
    required double? lanceCalc,
    required int score,
    required String justificativa,
  }) {
    auditoria.insert(
      0,
      EventoAuditoriaRobo(
        id: auditoria.length + 1,
        decisao: decisao,
        menorLanceSala: menorSala,
        lanceCalculado: lanceCalc,
        pisoConfigurado: valorPisoMinimo,
        scorePonderado: score,
        justificativa: justificativa,
        horarioUtc: DateTime.now().toUtc(),
      ),
    );
  }

  EstadoRoboEmpresa toDto() => EstadoRoboEmpresa(
        idSala: idSala,
        configurado: configurado,
        ativo: ativo,
        killSwitchAcionado: killSwitchAcionado,
        modoExecucao: modoExecucao,
        estrategia: estrategia,
        valorPisoMinimo: valorPisoMinimo,
        tipoDegrau: tipoDegrau,
        valorDegrau: valorDegrau,
        cooldownSegundos: cooldownSegundos,
        limiteQuedaUnicaPercentual: limiteQuedaUnicaPercentual,
        maxLancesSessao: maxLancesSessao,
        lancesEnviados: lancesEnviados,
        lanceSugeridoPendente: lanceSugeridoPendente,
        motivoSugestaoPendente: motivoSugestaoPendente,
        ultimoStatus: ultimoStatus,
        ultimoScorePonderado: ultimoScorePonderado,
        ultimaAvaliacaoUtc: ultimaAvaliacaoUtc,
        auditoria: List.unmodifiable(auditoria.take(30)),
      );
}
