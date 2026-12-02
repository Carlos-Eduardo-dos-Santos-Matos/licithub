using System.Security.Claims;
using licithub_api_usuarios.Dtos;
using licithub_api_usuarios.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace licithub_api_usuarios.Controllers;

[ApiController]
[Route("api/cofre-empresa")]
[Authorize]
[EnableRateLimiting("cofre")]
public sealed class CofreEmpresaController(ICofreEmpresaService cofreService) : ControllerBase
{
    [HttpGet("status")]
    [ProducesResponseType<StatusCofreResponse>(StatusCodes.Status200OK)]
    public async Task<ActionResult<StatusCofreResponse>> ObterStatus(CancellationToken ct)
    {
        AplicarCabecalhosNaoCache();
        if (!TentarExtrairSessao(out var idUsuario, out var idEmpresa, out var email))
            return Unauthorized();

        var status = await cofreService.ObterStatusAsync(idUsuario, idEmpresa, email, ct);
        return Ok(status);
    }

    [HttpGet("perfil")]
    [ProducesResponseType<PerfilCofreCompletoResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    public async Task<ActionResult<PerfilCofreCompletoResponse>> ObterPerfil(CancellationToken ct)
    {
        AplicarCabecalhosNaoCache();
        if (!TentarExtrairSessao(out var idUsuario, out var idEmpresa, out _))
            return Unauthorized();

        var perfil = await cofreService.ObterPerfilAsync(
            idUsuario,
            idEmpresa,
            ObterIpCliente(),
            Request.Headers.UserAgent.ToString(),
            ct);

        return perfil is null ? NoContent() : Ok(perfil);
    }

    [HttpPut("onboarding")]
    [ProducesResponseType<StatusCofreResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status400BadRequest)]
    public async Task<ActionResult<StatusCofreResponse>> SalvarOnboarding(
        OnboardingEmpresaRequest request,
        CancellationToken ct)
    {
        AplicarCabecalhosNaoCache();
        if (!TentarExtrairSessao(out var idUsuario, out var idEmpresa, out _))
            return Unauthorized();

        var resultado = await cofreService.SalvarOnboardingAsync(
            idUsuario,
            idEmpresa,
            request,
            ObterIpCliente(),
            Request.Headers.UserAgent.ToString(),
            ct);

        return Ok(resultado);
    }

    [HttpGet("lgpd/portabilidade")]
    [ProducesResponseType<PortabilidadeLgpdResponse>(StatusCodes.Status200OK)]
    public async Task<ActionResult<PortabilidadeLgpdResponse>> ExportarPortabilidade(CancellationToken ct)
    {
        AplicarCabecalhosNaoCache();
        if (!TentarExtrairSessao(out var idUsuario, out var idEmpresa, out _))
            return Unauthorized();

        var pacote = await cofreService.ExportarPortabilidadeAsync(
            idUsuario,
            idEmpresa,
            ObterIpCliente(),
            Request.Headers.UserAgent.ToString(),
            ct);

        return Ok(pacote);
    }

    [HttpGet("lgpd/auditoria")]
    [ProducesResponseType<List<EventoAuditoriaCofreDto>>(StatusCodes.Status200OK)]
    public async Task<ActionResult<List<EventoAuditoriaCofreDto>>> ListarAuditoria(CancellationToken ct)
    {
        AplicarCabecalhosNaoCache();
        if (!TentarExtrairSessao(out var idUsuario, out var idEmpresa, out _))
            return Unauthorized();

        var eventos = await cofreService.ListarAuditoriaAsync(idUsuario, idEmpresa, ct);
        return Ok(eventos);
    }

    [HttpPost("lgpd/revogar-consentimento")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    public async Task<IActionResult> RevogarConsentimento(
        RevogarConsentimentoRequest request,
        CancellationToken ct)
    {
        AplicarCabecalhosNaoCache();
        if (!TentarExtrairSessao(out var idUsuario, out var idEmpresa, out _))
            return Unauthorized();

        await cofreService.RevogarConsentimentoAsync(
            idUsuario,
            idEmpresa,
            request.Finalidade,
            ObterIpCliente(),
            Request.Headers.UserAgent.ToString(),
            ct);

        return NoContent();
    }

    [HttpDelete("lgpd/excluir-conta")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    public async Task<IActionResult> ExcluirEAnonimizarConta(CancellationToken ct)
    {
        AplicarCabecalhosNaoCache();
        if (!TentarExtrairSessao(out var idUsuario, out var idEmpresa, out _))
            return Unauthorized();

        await cofreService.ExcluirEAnonimizarContaAsync(
            idUsuario,
            idEmpresa,
            ObterIpCliente(),
            Request.Headers.UserAgent.ToString(),
            ct);

        return NoContent();
    }

    private bool TentarExtrairSessao(out long idUsuario, out long idEmpresa, out string email)
    {
        idUsuario = 0;
        idEmpresa = 0;
        email = User.FindFirstValue(ClaimTypes.Email) ?? User.FindFirstValue("email") ?? string.Empty;

        var sub = User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub");
        var emp = User.FindFirstValue("id_empresa");

        return long.TryParse(sub, out idUsuario) && idUsuario > 0 &&
               long.TryParse(emp, out idEmpresa) && idEmpresa > 0;
    }

    private string? ObterIpCliente() =>
        HttpContext.Connection.RemoteIpAddress?.ToString();

    private void AplicarCabecalhosNaoCache()
    {
        Response.Headers.CacheControl = "no-store, no-cache, must-revalidate, max-age=0";
        Response.Headers.Pragma = "no-cache";
    }
}
