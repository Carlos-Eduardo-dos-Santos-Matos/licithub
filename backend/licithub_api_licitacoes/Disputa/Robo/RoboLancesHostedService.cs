namespace licithub_api_empresas.Disputa.Robo;

public sealed class RoboLancesHostedService(
    RoboRepository repository,
    ILogger<RoboLancesHostedService> logger) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(TimeSpan.FromSeconds(1));
        while (await timer.WaitForNextTickAsync(stoppingToken))
        {
            try
            {
                await repository.ProcessarCicloRobosAtivosAsync(stoppingToken);
            }
            catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
            {
                break;
            }
            catch (Exception ex)
            {
                logger.LogDebug(ex, "Ciclo do robô de lances aguardando conexão MySQL.");
            }
        }
    }
}
