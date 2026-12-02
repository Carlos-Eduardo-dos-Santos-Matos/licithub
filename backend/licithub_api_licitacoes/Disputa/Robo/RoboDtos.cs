namespace licithub_api_empresas.Disputa.Robo;

public sealed record ConfigurarRoboRequest(
    bool Ativo,
    string ModoExecucao = "AUTOMATICO",
    string Estrategia = "EQUILIBRADA",
    decimal ValorPisoMinimo = 0m,
    string TipoDegrau = "INTERVALO_EDITAL",
    decimal ValorDegrau = 0m,
    int CooldownSegundos = 4,
    decimal LimiteQuedaUnicaPercentual = 5.0m,
    int MaxLancesSessao = 30
);

public sealed record EventoAuditoriaRoboDto(
    long Id,
    string Decisao,
    decimal MenorLanceSala,
    decimal? LanceCalculado,
    decimal PisoConfigurado,
    int ScorePonderado,
    string Justificativa,
    DateTime HorarioUtc
);

public sealed record EstadoRoboEmpresaDto(
    long IdSala,
    bool Configurado,
    bool Ativo,
    bool KillSwitchAcionado,
    string ModoExecucao,
    string Estrategia,
    decimal ValorPisoMinimo,
    string TipoDegrau,
    decimal ValorDegrau,
    int CooldownSegundos,
    decimal LimiteQuedaUnicaPercentual,
    int MaxLancesSessao,
    int LancesEnviados,
    decimal? LanceSugeridoPendente,
    string? MotivoSugestaoPendente,
    string UltimoStatus,
    int UltimoScorePonderado,
    DateTime? UltimaAvaliacaoUtc,
    List<EventoAuditoriaRoboDto> Auditoria
);

public sealed record RoboConfiguracaoInterna(
    long IdRoboConfig,
    long IdSala,
    long IdEmpresa,
    long IdUsuarioConfigurador,
    bool Ativo,
    bool KillSwitchAcionado,
    string ModoExecucao,
    string Estrategia,
    decimal ValorPisoMinimo,
    string TipoDegrau,
    decimal ValorDegrau,
    int CooldownSegundos,
    decimal LimiteQuedaUnicaPercentual,
    int MaxLancesSessao,
    int LancesEnviados,
    decimal? LanceSugeridoPendente,
    string? UltimoStatus,
    DateTime? UltimoLanceRoboUtc
);

public enum AcaoMotorRobo
{
    AguardarSilencioso,
    EnviarLanceAutomatico,
    ProporSugestaoAssistida,
    BloquearPisoMinimo,
    BloquearQuedaBrusca,
    BloquearLimiteLances
}

public sealed record ResultadoAvaliacaoMotor(
    AcaoMotorRobo Acao,
    decimal? ValorLanceCalculado,
    int ScorePonderado,
    string StatusResumo,
    string Justificativa
);
