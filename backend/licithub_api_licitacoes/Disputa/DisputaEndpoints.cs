using System.Security.Claims;
using System.Text.Json;

namespace licithub_api_empresas.Disputa;

public static class DisputaEndpoints
{
    private static readonly JsonSerializerOptions JsonCamel = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase
    };

    public static void MapDisputaSandboxEndpoints(this WebApplication app)
    {
        var grupo = app.MapGroup("/api/disputas").RequireRateLimiting("padrao");

        grupo.MapGet("/licitacoes-vigentes", async (
            SandboxPregaoService service,
            int limite = 50,
            CancellationToken ct = default) =>
        {
            var editais = await service.ListarLicitacoesVigentesAsync(limite, ct);
            return Results.Ok(editais);
        });

        grupo.MapGet("/salas", async (
            ClaimsPrincipal user,
            SandboxPregaoService service,
            CancellationToken ct) =>
        {
            var sessao = ExtrairSessao(user);
            if (sessao is null || sessao.Value.idEmpresa <= 0)
                return Results.Unauthorized();

            var salas = await service.ListarSalasAsync(sessao.Value.idEmpresa, ct);
            return Results.Ok(salas);
        });

        grupo.MapPost("/salas", async (
            ClaimsPrincipal user,
            CriarSalaSandboxRequest body,
            SandboxPregaoService service,
            CancellationToken ct) =>
        {
            var sessao = ExtrairSessao(user);
            if (sessao is null || sessao.Value.idEmpresa <= 0)
                return Results.Unauthorized();

            try
            {
                var estado = await service.CriarOuEntrarSalaAsync(
                    sessao.Value.idEmpresa, sessao.Value.idUsuario, body, ct);
                return Results.Ok(estado);
            }
            catch (KeyNotFoundException ex)
            {
                return Results.NotFound(new { detail = ex.Message });
            }
        });

        grupo.MapGet("/salas/{id:long}", async (
            long id,
            ClaimsPrincipal user,
            SandboxPregaoService service,
            CancellationToken ct) =>
        {
            var sessao = ExtrairSessao(user);
            if (sessao is null || sessao.Value.idEmpresa <= 0)
                return Results.Unauthorized();

            var estado = await service.ObterEstadoSalaAsync(id, sessao.Value.idEmpresa, ct);
            return estado is null ? Results.NotFound() : Results.Ok(estado);
        });

        grupo.MapPost("/salas/{id:long}/lances", async (
            long id,
            ClaimsPrincipal user,
            EnviarLanceRequest body,
            IPortalDisputaConnector connector,
            CancellationToken ct) =>
        {
            var sessao = ExtrairSessao(user);
            if (sessao is null || sessao.Value.idEmpresa <= 0)
                return Results.Unauthorized();

            var origem = body.Origem == "ROBO_CLIENTE" ? "ROBO_CLIENTE" : "MANUAL_HUMANO";
            var resultado = await connector.EnviarLanceAsync(
                new ComandoEnviarLance(id, sessao.Value.idEmpresa, sessao.Value.idUsuario, body.ValorLance, origem),
                ct);

            return resultado.Aceito
                ? Results.Ok(resultado)
                : Results.BadRequest(resultado);
        });

        grupo.MapPost("/salas/{id:long}/encerrar", async (
            long id,
            ClaimsPrincipal user,
            SandboxPregaoService service,
            CancellationToken ct) =>
        {
            var sessao = ExtrairSessao(user);
            if (sessao is null || sessao.Value.idEmpresa <= 0)
                return Results.Unauthorized();

            var ok = await service.EncerrarSalaManualAsync(id, sessao.Value.idEmpresa, ct);
            if (!ok)
                return Results.Forbid();

            var estado = await service.ObterEstadoSalaAsync(id, sessao.Value.idEmpresa, ct);
            return Results.Ok(estado);
        });

        // Streaming em tempo real via Server-Sent Events (SSE)
        grupo.MapGet("/salas/{id:long}/eventos", async (
            long id,
            ClaimsPrincipal user,
            HttpContext httpContext,
            IPortalDisputaConnector connector,
            CancellationToken ct) =>
        {
            var sessao = ExtrairSessao(user);
            if (sessao is null || sessao.Value.idEmpresa <= 0)
            {
                httpContext.Response.StatusCode = StatusCodes.Status401Unauthorized;
                return;
            }

            httpContext.Response.Headers.ContentType = "text/event-stream";
            httpContext.Response.Headers.CacheControl = "no-cache";
            httpContext.Response.Headers.Connection = "keep-alive";

            var inicial = await connector.ObterEstadoSalaAsync(id, sessao.Value.idEmpresa, ct);
            if (inicial is not null)
            {
                await EscreverEventoSseAsync(httpContext.Response, inicial, ct);
            }

            await foreach (var _ in connector.AssinarEventosSalaAsync(id, ct))
            {
                var atualizado = await connector.ObterEstadoSalaAsync(id, sessao.Value.idEmpresa, ct);
                if (atualizado is not null)
                {
                    await EscreverEventoSseAsync(httpContext.Response, atualizado, ct);
                    if (atualizado.StatusSala == "ENCERRADA")
                        break;
                }
            }
        });
    }

    private static async Task EscreverEventoSseAsync(
        HttpResponse response,
        EstadoSalaDisputaDto estado,
        CancellationToken ct)
    {
        var json = JsonSerializer.Serialize(estado, JsonCamel);
        await response.WriteAsync($"data: {json}\n\n", ct);
        await response.Body.FlushAsync(ct);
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
