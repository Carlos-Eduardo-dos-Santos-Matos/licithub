namespace licithub_api_empresas.Disputa;

/// <summary>
/// Contrato desacoplado de interação com uma sala de disputa eletrônica.
/// Na Fase A (Sandbox) conecta-se ao simulador oficial da Lei nº 14.133/2021;
/// na Fase B é consumido diretamente pelo Motor do Robô Automático de Lances.
/// </summary>
public interface IPortalDisputaConnector
{
    string CodigoPortal { get; }
    Task<EstadoSalaDisputaDto?> ObterEstadoSalaAsync(long idSala, long idEmpresaSolicitante, CancellationToken ct);
    Task<ResultadoLanceDto> EnviarLanceAsync(ComandoEnviarLance comando, CancellationToken ct);
    IAsyncEnumerable<EventoSalaStreamDto> AssinarEventosSalaAsync(long idSala, CancellationToken ct);
}
