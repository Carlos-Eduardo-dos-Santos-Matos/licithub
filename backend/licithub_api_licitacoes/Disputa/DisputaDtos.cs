namespace licithub_api_empresas.Disputa;

public sealed record CriarSalaSandboxRequest(
    long IdLicitacao,
    string ModoTempo = "DEMO_90S",
    decimal? ValorReferenciaBase = null,
    decimal? PropostaInicialCliente = null,
    int QuantidadeBotsMercado = 3
);

public sealed record EnviarLanceRequest(
    decimal ValorLance,
    string Origem = "MANUAL_HUMANO"
);

public sealed record ComandoEnviarLance(
    long IdSala,
    long IdEmpresa,
    long IdUsuario,
    decimal ValorLance,
    string Origem = "MANUAL_HUMANO"
);

public sealed record SalaDisputaResumoDto(
    long IdSala,
    long IdLicitacao,
    string NumeroControlePncp,
    string NumeroEdital,
    string Modalidade,
    string Orgao,
    string Uf,
    string Objeto,
    string ModoTempo,
    string StatusSala,
    decimal ValorReferencia,
    decimal MenorLanceAtual,
    decimal IntervaloMinimo,
    int SegundosRestantes,
    int TotalParticipantes,
    int? MinhaPosicao,
    decimal? MeuUltimoLance,
    DateTime DataAberturaUtc
);

public sealed record ParticipanteRankingDto(
    int Posicao,
    long IdParticipante,
    string IdentificacaoExibida,
    string Porte,
    bool EhMinhaEmpresa,
    bool EhBotMercado,
    decimal PropostaInicial,
    decimal UltimoLance,
    decimal DescontoPercentual,
    DateTime HorarioUltimoLanceUtc
);

public sealed record LanceHistoricoDto(
    long IdLance,
    string IdentificacaoAutor,
    bool EhMinhaEmpresa,
    decimal ValorLance,
    string Origem,
    bool AcionouProrrogacao,
    DateTime HorarioLanceUtc
);

public sealed record MensagemPregoeiroDto(
    long IdMensagem,
    string TipoEvento,
    string Autor,
    string Mensagem,
    DateTime HorarioUtc
);

public sealed record EstadoSalaDisputaDto(
    long IdSala,
    long IdLicitacao,
    string NumeroControlePncp,
    string NumeroEdital,
    string Modalidade,
    string Orgao,
    string Municipio,
    string Uf,
    string Objeto,
    string ModoTempo,
    string StatusSala,
    decimal ValorReferencia,
    decimal IntervaloMinimo,
    decimal MenorLanceAtual,
    decimal ProximoLanceCoberturaSugerido,
    decimal EconomiaPercentual,
    int SegundosRestantes,
    int JanelaProrrogacaoSegundos,
    int DuracaoProrrogacaoSegundos,
    int QuantidadeProrrogacoes,
    int? MinhaPosicao,
    decimal? MeuUltimoLance,
    string? StatusFunilSincronizado,
    DateTime DataAberturaUtc,
    DateTime DataFimPrevistoUtc,
    DateTime? DataEncerramentoUtc,
    List<ParticipanteRankingDto> Ranking,
    List<LanceHistoricoDto> UltimosLances,
    List<MensagemPregoeiroDto> MensagensPregoeiro
);

public sealed record ResultadoLanceDto(
    bool Aceito,
    string Mensagem,
    bool AcionouProrrogacao,
    EstadoSalaDisputaDto? SalaAtualizada
);

public sealed record EventoSalaStreamDto(
    long IdSala,
    string TipoEvento,
    DateTime TimestampUtc
);
