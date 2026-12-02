using licithub_api_empresas.Services;

namespace licithub_api_empresas.Disputa;

public sealed class SandboxPregaoService(
    DisputaRepository repository,
    DisputaEventBus eventBus) : IPortalDisputaConnector
{
    public string CodigoPortal => "SANDBOX_LEI_14133";

    public Task<List<LicitacaoResumoDto>> ListarLicitacoesVigentesAsync(int limite, CancellationToken ct) =>
        repository.ListarLicitacoesVigentesAsync(limite, ct);

    public Task<List<SalaDisputaResumoDto>> ListarSalasAsync(long idEmpresa, CancellationToken ct) =>
        repository.ListarSalasAsync(idEmpresa, ct);

    public Task<EstadoSalaDisputaDto> CriarOuEntrarSalaAsync(
        long idEmpresa, long idUsuario, CriarSalaSandboxRequest req, CancellationToken ct) =>
        repository.CriarOuEntrarSalaAsync(idEmpresa, idUsuario, req, ct);

    public Task<EstadoSalaDisputaDto?> ObterEstadoSalaAsync(
        long idSala, long idEmpresaSolicitante, CancellationToken ct) =>
        repository.ObterEstadoSalaAsync(idSala, idEmpresaSolicitante, ct);

    public Task<ResultadoLanceDto> EnviarLanceAsync(ComandoEnviarLance comando, CancellationToken ct) =>
        repository.EnviarLanceAtomicoAsync(comando, ct);

    public Task<bool> EncerrarSalaManualAsync(long idSala, long idEmpresaSolicitante, CancellationToken ct) =>
        repository.EncerrarSalaManualAsync(idSala, idEmpresaSolicitante, ct);

    public IAsyncEnumerable<EventoSalaStreamDto> AssinarEventosSalaAsync(long idSala, CancellationToken ct) =>
        eventBus.AssinarAsync(idSala, ct);
}
