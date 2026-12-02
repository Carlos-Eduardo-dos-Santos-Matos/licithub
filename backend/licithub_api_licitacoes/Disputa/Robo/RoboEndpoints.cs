using System.Security.Claims;

namespace licithub_api_empresas.Disputa.Robo;

public static class RoboEndpoints
{
    public static void MapRoboLancesEndpoints(this WebApplication app)
    {
        var grupo = app.MapGroup("/api/disputas/salas/{idSala:long}/robo")
            .RequireRateLimiting("padrao");

        grupo.MapGet("", async (
            long idSala,
            ClaimsPrincipal user,
            RoboRepository repo,
            CancellationToken ct) =>
        {
            var sessao = ExtrairSessao(user);
            if (sessao is null || sessao.Value.idEmpresa <= 0)
                return Results.Unauthorized();

            var estado = await repo.ObterEstadoRoboAsync(idSala, sessao.Value.idEmpresa, ct);
            return Results.Ok(estado);
        });

        grupo.MapPut("", async (
            long idSala,
            ClaimsPrincipal user,
            ConfigurarRoboRequest body,
            RoboRepository repo,
            CancellationToken ct) =>
        {
            var sessao = ExtrairSessao(user);
            if (sessao is null || sessao.Value.idEmpresa <= 0)
                return Results.Unauthorized();

            try
            {
                var estado = await repo.SalvarConfiguracaoAsync(
                    idSala, sessao.Value.idEmpresa, sessao.Value.idUsuario, body, ct);
                return Results.Ok(estado);
            }
            catch (ArgumentException ex)
            {
                return Results.BadRequest(new { detail = ex.Message });
            }
        });

        grupo.MapPost("/kill-switch", async (
            long idSala,
            ClaimsPrincipal user,
            RoboRepository repo,
            CancellationToken ct) =>
        {
            var sessao = ExtrairSessao(user);
            if (sessao is null || sessao.Value.idEmpresa <= 0)
                return Results.Unauthorized();

            var estado = await repo.AcionarKillSwitchAsync(idSala, sessao.Value.idEmpresa, ct);
            return Results.Ok(estado);
        });

        grupo.MapPost("/aprovar-sugestao", async (
            long idSala,
            ClaimsPrincipal user,
            RoboRepository repo,
            CancellationToken ct) =>
        {
            var sessao = ExtrairSessao(user);
            if (sessao is null || sessao.Value.idEmpresa <= 0)
                return Results.Unauthorized();

            var (resultado, estadoRobo) = await repo.AprovarSugestaoAssistidaAsync(
                idSala, sessao.Value.idEmpresa, sessao.Value.idUsuario, ct);

            return resultado.Aceito
                ? Results.Ok(new { resultado, estadoRobo })
                : Results.BadRequest(new { resultado, estadoRobo });
        });
    }

    private static (long idUsuario, long idEmpresa)? ExtrairSessao(ClaimsPrincipal user)
    {
        if (user.Identity?.IsAuthenticated != true)
            return null;

        var sub = user.FindFirstValue("sub") ?? user.FindFirstValue(ClaimTypes.NameIdentifier);
        if (!long.TryParse(sub, out var idUsuario) || idUsuario <= 0)
            return null;

        var empClaim = user.FindFirstValue("id_empresa");
        long.TryParse(empClaim, out var idEmpresa);
        return (idUsuario, idEmpresa);
    }
}
