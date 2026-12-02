/// Modelos tipados do Robô Automático de Lances (Pesos, Contrapesos, Kill Switch e Auditoria).
library;

class EventoAuditoriaRobo {
  final int id;
  final String decisao;
  final double menorLanceSala;
  final double? lanceCalculado;
  final double pisoConfigurado;
  final int scorePonderado;
  final String justificativa;
  final DateTime horarioUtc;

  const EventoAuditoriaRobo({
    required this.id,
    required this.decisao,
    required this.menorLanceSala,
    this.lanceCalculado,
    required this.pisoConfigurado,
    required this.scorePonderado,
    required this.justificativa,
    required this.horarioUtc,
  });

  factory EventoAuditoriaRobo.fromJson(Map<String, dynamic> json) {
    return EventoAuditoriaRobo(
      id: (json['id'] as num?)?.toInt() ?? 0,
      decisao: json['decisao']?.toString() ?? '',
      menorLanceSala: (json['menorLanceSala'] as num?)?.toDouble() ?? 0,
      lanceCalculado: (json['lanceCalculado'] as num?)?.toDouble(),
      pisoConfigurado: (json['pisoConfigurado'] as num?)?.toDouble() ?? 0,
      scorePonderado: (json['scorePonderado'] as num?)?.toInt() ?? 0,
      justificativa: json['justificativa']?.toString() ?? '',
      horarioUtc: DateTime.tryParse(json['horarioUtc']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

class EstadoRoboEmpresa {
  final int idSala;
  final bool configurado;
  final bool ativo;
  final bool killSwitchAcionado;
  final String modoExecucao;
  final String estrategia;
  final double valorPisoMinimo;
  final String tipoDegrau;
  final double valorDegrau;
  final int cooldownSegundos;
  final double limiteQuedaUnicaPercentual;
  final int maxLancesSessao;
  final int lancesEnviados;
  final double? lanceSugeridoPendente;
  final String? motivoSugestaoPendente;
  final String ultimoStatus;
  final int ultimoScorePonderado;
  final DateTime? ultimaAvaliacaoUtc;
  final List<EventoAuditoriaRobo> auditoria;

  const EstadoRoboEmpresa({
    required this.idSala,
    required this.configurado,
    required this.ativo,
    required this.killSwitchAcionado,
    required this.modoExecucao,
    required this.estrategia,
    required this.valorPisoMinimo,
    required this.tipoDegrau,
    required this.valorDegrau,
    required this.cooldownSegundos,
    required this.limiteQuedaUnicaPercentual,
    required this.maxLancesSessao,
    required this.lancesEnviados,
    this.lanceSugeridoPendente,
    this.motivoSugestaoPendente,
    required this.ultimoStatus,
    required this.ultimoScorePonderado,
    this.ultimaAvaliacaoUtc,
    required this.auditoria,
  });

  factory EstadoRoboEmpresa.fromJson(Map<String, dynamic> json) {
    final aud = ((json['auditoria'] as List<dynamic>?) ?? [])
        .map((e) => EventoAuditoriaRobo.fromJson(e as Map<String, dynamic>))
        .toList();

    return EstadoRoboEmpresa(
      idSala: (json['idSala'] as num?)?.toInt() ?? 0,
      configurado: json['configurado'] == true,
      ativo: json['ativo'] == true,
      killSwitchAcionado: json['killSwitchAcionado'] == true,
      modoExecucao: json['modoExecucao']?.toString() ?? 'AUTOMATICO',
      estrategia: json['estrategia']?.toString() ?? 'EQUILIBRADA',
      valorPisoMinimo: (json['valorPisoMinimo'] as num?)?.toDouble() ?? 0,
      tipoDegrau: json['tipoDegrau']?.toString() ?? 'INTERVALO_EDITAL',
      valorDegrau: (json['valorDegrau'] as num?)?.toDouble() ?? 0,
      cooldownSegundos: (json['cooldownSegundos'] as num?)?.toInt() ?? 4,
      limiteQuedaUnicaPercentual:
          (json['limiteQuedaUnicaPercentual'] as num?)?.toDouble() ?? 5.0,
      maxLancesSessao: (json['maxLancesSessao'] as num?)?.toInt() ?? 30,
      lancesEnviados: (json['lancesEnviados'] as num?)?.toInt() ?? 0,
      lanceSugeridoPendente:
          (json['lanceSugeridoPendente'] as num?)?.toDouble(),
      motivoSugestaoPendente: json['motivoSugestaoPendente']?.toString(),
      ultimoStatus: json['ultimoStatus']?.toString() ?? 'PAUSADO',
      ultimoScorePonderado:
          (json['ultimoScorePonderado'] as num?)?.toInt() ?? 0,
      ultimaAvaliacaoUtc: json['ultimaAvaliacaoUtc'] != null
          ? DateTime.tryParse(json['ultimaAvaliacaoUtc'].toString())
          : null,
      auditoria: aud,
    );
  }
}

class ConfigurarRoboPayload {
  final bool ativo;
  final String modoExecucao;
  final String estrategia;
  final double valorPisoMinimo;
  final String tipoDegrau;
  final double valorDegrau;
  final int cooldownSegundos;
  final double limiteQuedaUnicaPercentual;
  final int maxLancesSessao;

  const ConfigurarRoboPayload({
    required this.ativo,
    this.modoExecucao = 'AUTOMATICO',
    this.estrategia = 'EQUILIBRADA',
    required this.valorPisoMinimo,
    this.tipoDegrau = 'INTERVALO_EDITAL',
    this.valorDegrau = 0,
    this.cooldownSegundos = 4,
    this.limiteQuedaUnicaPercentual = 5.0,
    this.maxLancesSessao = 30,
  });

  Map<String, dynamic> toJson() => {
        'ativo': ativo,
        'modoExecucao': modoExecucao,
        'estrategia': estrategia,
        'valorPisoMinimo': valorPisoMinimo,
        'tipoDegrau': tipoDegrau,
        'valorDegrau': valorDegrau,
        'cooldownSegundos': cooldownSegundos,
        'limiteQuedaUnicaPercentual': limiteQuedaUnicaPercentual,
        'maxLancesSessao': maxLancesSessao,
      };
}
