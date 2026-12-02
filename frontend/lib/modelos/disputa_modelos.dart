/// Modelos tipados da Sandbox Simuladora de Pregão Eletrônico (Lei nº 14.133/2021).
library;

class SalaDisputaResumo {
  final int idSala;
  final int idLicitacao;
  final String numeroControlePncp;
  final String numeroEdital;
  final String modalidade;
  final String orgao;
  final String uf;
  final String objeto;
  final String modoTempo;
  final String statusSala;
  final double valorReferencia;
  final double menorLanceAtual;
  final double intervaloMinimo;
  final int segundosRestantes;
  final int totalParticipantes;
  final int? minhaPosicao;
  final double? meuUltimoLance;
  final DateTime dataAberturaUtc;

  const SalaDisputaResumo({
    required this.idSala,
    required this.idLicitacao,
    required this.numeroControlePncp,
    required this.numeroEdital,
    required this.modalidade,
    required this.orgao,
    required this.uf,
    required this.objeto,
    required this.modoTempo,
    required this.statusSala,
    required this.valorReferencia,
    required this.menorLanceAtual,
    required this.intervaloMinimo,
    required this.segundosRestantes,
    required this.totalParticipantes,
    this.minhaPosicao,
    this.meuUltimoLance,
    required this.dataAberturaUtc,
  });

  bool get estaAtiva =>
      statusSala == 'ABERTA' || statusSala == 'EM_PRORROGACAO';

  factory SalaDisputaResumo.fromJson(Map<String, dynamic> json) {
    return SalaDisputaResumo(
      idSala: (json['idSala'] as num?)?.toInt() ?? 0,
      idLicitacao: (json['idLicitacao'] as num?)?.toInt() ?? 0,
      numeroControlePncp: json['numeroControlePncp']?.toString() ?? '',
      numeroEdital: json['numeroEdital']?.toString() ?? 'S/N',
      modalidade: json['modalidade']?.toString() ?? 'Pregão Eletrônico',
      orgao: json['orgao']?.toString() ?? 'Órgão Público',
      uf: json['uf']?.toString() ?? 'BR',
      objeto: json['objeto']?.toString() ?? '',
      modoTempo: json['modoTempo']?.toString() ?? 'DEMO_90S',
      statusSala: json['statusSala']?.toString() ?? 'ABERTA',
      valorReferencia: (json['valorReferencia'] as num?)?.toDouble() ?? 0,
      menorLanceAtual: (json['menorLanceAtual'] as num?)?.toDouble() ?? 0,
      intervaloMinimo: (json['intervaloMinimo'] as num?)?.toDouble() ?? 10,
      segundosRestantes: (json['segundosRestantes'] as num?)?.toInt() ?? 0,
      totalParticipantes: (json['totalParticipantes'] as num?)?.toInt() ?? 0,
      minhaPosicao: (json['minhaPosicao'] as num?)?.toInt(),
      meuUltimoLance: (json['meuUltimoLance'] as num?)?.toDouble(),
      dataAberturaUtc:
          DateTime.tryParse(json['dataAberturaUtc']?.toString() ?? '') ??
              DateTime.now().toUtc(),
    );
  }
}

class ParticipanteRanking {
  final int posicao;
  final int idParticipante;
  final String identificacaoExibida;
  final String porte;
  final bool ehMinhaEmpresa;
  final bool ehBotMercado;
  final double propostaInicial;
  final double ultimoLance;
  final double descontoPercentual;
  final DateTime horarioUltimoLanceUtc;

  const ParticipanteRanking({
    required this.posicao,
    required this.idParticipante,
    required this.identificacaoExibida,
    required this.porte,
    required this.ehMinhaEmpresa,
    required this.ehBotMercado,
    required this.propostaInicial,
    required this.ultimoLance,
    required this.descontoPercentual,
    required this.horarioUltimoLanceUtc,
  });

  factory ParticipanteRanking.fromJson(Map<String, dynamic> json) {
    return ParticipanteRanking(
      posicao: (json['posicao'] as num?)?.toInt() ?? 1,
      idParticipante: (json['idParticipante'] as num?)?.toInt() ?? 0,
      identificacaoExibida:
          json['identificacaoExibida']?.toString() ?? 'FORNECEDOR',
      porte: json['porte']?.toString() ?? 'EPP',
      ehMinhaEmpresa: json['ehMinhaEmpresa'] == true,
      ehBotMercado: json['ehBotMercado'] == true,
      propostaInicial: (json['propostaInicial'] as num?)?.toDouble() ?? 0,
      ultimoLance: (json['ultimoLance'] as num?)?.toDouble() ?? 0,
      descontoPercentual:
          (json['descontoPercentual'] as num?)?.toDouble() ?? 0,
      horarioUltimoLanceUtc:
          DateTime.tryParse(json['horarioUltimoLanceUtc']?.toString() ?? '') ??
              DateTime.now().toUtc(),
    );
  }
}

class LanceHistorico {
  final int idLance;
  final String identificacaoAutor;
  final bool ehMinhaEmpresa;
  final double valorLance;
  final String origem;
  final bool acionouProrrogacao;
  final DateTime horarioLanceUtc;

  const LanceHistorico({
    required this.idLance,
    required this.identificacaoAutor,
    required this.ehMinhaEmpresa,
    required this.valorLance,
    required this.origem,
    required this.acionouProrrogacao,
    required this.horarioLanceUtc,
  });

  factory LanceHistorico.fromJson(Map<String, dynamic> json) {
    return LanceHistorico(
      idLance: (json['idLance'] as num?)?.toInt() ?? 0,
      identificacaoAutor:
          json['identificacaoAutor']?.toString() ?? 'FORNECEDOR',
      ehMinhaEmpresa: json['ehMinhaEmpresa'] == true,
      valorLance: (json['valorLance'] as num?)?.toDouble() ?? 0,
      origem: json['origem']?.toString() ?? 'MANUAL_HUMANO',
      acionouProrrogacao: json['acionouProrrogacao'] == true,
      horarioLanceUtc:
          DateTime.tryParse(json['horarioLanceUtc']?.toString() ?? '') ??
              DateTime.now().toUtc(),
    );
  }
}

class MensagemPregoeiro {
  final int idMensagem;
  final String tipoEvento;
  final String autor;
  final String mensagem;
  final DateTime horarioUtc;

  const MensagemPregoeiro({
    required this.idMensagem,
    required this.tipoEvento,
    required this.autor,
    required this.mensagem,
    required this.horarioUtc,
  });

  factory MensagemPregoeiro.fromJson(Map<String, dynamic> json) {
    return MensagemPregoeiro(
      idMensagem: (json['idMensagem'] as num?)?.toInt() ?? 0,
      tipoEvento: json['tipoEvento']?.toString() ?? 'SISTEMA',
      autor: json['autor']?.toString() ?? 'Pregoeiro Eletrônico (Sistema)',
      mensagem: json['mensagem']?.toString() ?? '',
      horarioUtc: DateTime.tryParse(json['horarioUtc']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

class EstadoSalaDisputa {
  final int idSala;
  final int idLicitacao;
  final String numeroControlePncp;
  final String numeroEdital;
  final String modalidade;
  final String orgao;
  final String municipio;
  final String uf;
  final String objeto;
  final String modoTempo;
  final String statusSala;
  final double valorReferencia;
  final double intervaloMinimo;
  final double menorLanceAtual;
  final double proximoLanceCoberturaSugerido;
  final double economiaPercentual;
  final int segundosRestantes;
  final int janelaProrrogacaoSegundos;
  final int duracaoProrrogacaoSegundos;
  final int quantidadeProrrogacoes;
  final int? minhaPosicao;
  final double? meuUltimoLance;
  final String? statusFunilSincronizado;
  final DateTime dataAberturaUtc;
  final DateTime dataFimPrevistoUtc;
  final DateTime? dataEncerramentoUtc;
  final List<ParticipanteRanking> ranking;
  final List<LanceHistorico> ultimosLances;
  final List<MensagemPregoeiro> mensagensPregoeiro;

  const EstadoSalaDisputa({
    required this.idSala,
    required this.idLicitacao,
    required this.numeroControlePncp,
    required this.numeroEdital,
    required this.modalidade,
    required this.orgao,
    required this.municipio,
    required this.uf,
    required this.objeto,
    required this.modoTempo,
    required this.statusSala,
    required this.valorReferencia,
    required this.intervaloMinimo,
    required this.menorLanceAtual,
    required this.proximoLanceCoberturaSugerido,
    required this.economiaPercentual,
    required this.segundosRestantes,
    required this.janelaProrrogacaoSegundos,
    required this.duracaoProrrogacaoSegundos,
    required this.quantidadeProrrogacoes,
    this.minhaPosicao,
    this.meuUltimoLance,
    this.statusFunilSincronizado,
    required this.dataAberturaUtc,
    required this.dataFimPrevistoUtc,
    this.dataEncerramentoUtc,
    required this.ranking,
    required this.ultimosLances,
    required this.mensagensPregoeiro,
  });

  bool get estaAtiva =>
      statusSala == 'ABERTA' || statusSala == 'EM_PRORROGACAO';

  bool get estaEncerrada => statusSala == 'ENCERRADA';

  bool get estouEmPrimeiro => minhaPosicao == 1;

  factory EstadoSalaDisputa.fromJson(Map<String, dynamic> json) {
    final rk = ((json['ranking'] as List<dynamic>?) ?? [])
        .map((e) => ParticipanteRanking.fromJson(e as Map<String, dynamic>))
        .toList();
    final ls = ((json['ultimosLances'] as List<dynamic>?) ?? [])
        .map((e) => LanceHistorico.fromJson(e as Map<String, dynamic>))
        .toList();
    final ms = ((json['mensagensPregoeiro'] as List<dynamic>?) ?? [])
        .map((e) => MensagemPregoeiro.fromJson(e as Map<String, dynamic>))
        .toList();

    return EstadoSalaDisputa(
      idSala: (json['idSala'] as num?)?.toInt() ?? 0,
      idLicitacao: (json['idLicitacao'] as num?)?.toInt() ?? 0,
      numeroControlePncp: json['numeroControlePncp']?.toString() ?? '',
      numeroEdital: json['numeroEdital']?.toString() ?? 'S/N',
      modalidade: json['modalidade']?.toString() ?? 'Pregão Eletrônico',
      orgao: json['orgao']?.toString() ?? 'Órgão Público',
      municipio: json['municipio']?.toString() ?? '',
      uf: json['uf']?.toString() ?? 'BR',
      objeto: json['objeto']?.toString() ?? '',
      modoTempo: json['modoTempo']?.toString() ?? 'DEMO_90S',
      statusSala: json['statusSala']?.toString() ?? 'ABERTA',
      valorReferencia: (json['valorReferencia'] as num?)?.toDouble() ?? 0,
      intervaloMinimo: (json['intervaloMinimo'] as num?)?.toDouble() ?? 10,
      menorLanceAtual: (json['menorLanceAtual'] as num?)?.toDouble() ?? 0,
      proximoLanceCoberturaSugerido:
          (json['proximoLanceCoberturaSugerido'] as num?)?.toDouble() ?? 0,
      economiaPercentual:
          (json['economiaPercentual'] as num?)?.toDouble() ?? 0,
      segundosRestantes: (json['segundosRestantes'] as num?)?.toInt() ?? 0,
      janelaProrrogacaoSegundos:
          (json['janelaProrrogacaoSegundos'] as num?)?.toInt() ?? 20,
      duracaoProrrogacaoSegundos:
          (json['duracaoProrrogacaoSegundos'] as num?)?.toInt() ?? 20,
      quantidadeProrrogacoes:
          (json['quantidadeProrrogacoes'] as num?)?.toInt() ?? 0,
      minhaPosicao: (json['minhaPosicao'] as num?)?.toInt(),
      meuUltimoLance: (json['meuUltimoLance'] as num?)?.toDouble(),
      statusFunilSincronizado: json['statusFunilSincronizado']?.toString(),
      dataAberturaUtc:
          DateTime.tryParse(json['dataAberturaUtc']?.toString() ?? '') ??
              DateTime.now().toUtc(),
      dataFimPrevistoUtc:
          DateTime.tryParse(json['dataFimPrevistoUtc']?.toString() ?? '') ??
              DateTime.now().toUtc().add(const Duration(seconds: 90)),
      dataEncerramentoUtc: json['dataEncerramentoUtc'] != null
          ? DateTime.tryParse(json['dataEncerramentoUtc'].toString())
          : null,
      ranking: rk,
      ultimosLances: ls,
      mensagensPregoeiro: ms,
    );
  }
}

class ResultadoEnvioLance {
  final bool aceito;
  final String mensagem;
  final bool acionouProrrogacao;
  final EstadoSalaDisputa? salaAtualizada;

  const ResultadoEnvioLance({
    required this.aceito,
    required this.mensagem,
    required this.acionouProrrogacao,
    this.salaAtualizada,
  });

  factory ResultadoEnvioLance.fromJson(Map<String, dynamic> json) {
    return ResultadoEnvioLance(
      aceito: json['aceito'] == true,
      mensagem: json['mensagem']?.toString() ?? '',
      acionouProrrogacao: json['acionouProrrogacao'] == true,
      salaAtualizada: json['salaAtualizada'] is Map<String, dynamic>
          ? EstadoSalaDisputa.fromJson(
              json['salaAtualizada'] as Map<String, dynamic>,
            )
          : null,
    );
  }
}
