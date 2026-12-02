namespace licithub_api_empresas.Disputa;

public sealed class SandboxPregaoHostedService(
    DisputaRepository repository,
    ILogger<SandboxPregaoHostedService> logger) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(TimeSpan.FromSeconds(1));
        while (await timer.WaitForNextTickAsync(stoppingToken))
        {
            try
            {
                await repository.ProcessarTickBackgroundAsync(stoppingToken);
            }
            catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
            {
                break;
            }
            catch (Exception ex)
            {
                logger.LogDebug(ex, "Tick do simulador Sandbox ignorado temporariamente (verifique conexão MySQL).");
            }
        }
    }
}
