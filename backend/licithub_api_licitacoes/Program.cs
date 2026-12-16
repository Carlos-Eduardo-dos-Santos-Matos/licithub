using System.Security.Claims;
using System.Text;
using System.Threading.RateLimiting;
using licithub_api_empresas.Disputa;
using licithub_api_empresas.Disputa.Robo;
using licithub_api_empresas.Services;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.IdentityModel.Tokens;
using MySqlConnector;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddCors(options =>
{
    options.AddPolicy("Frontend", policy =>
    {
        if (builder.Environment.IsDevelopment())
        {
            policy.SetIsOriginAllowed(origem =>
                Uri.TryCreate(origem, UriKind.Absolute, out var uri) && uri.IsLoopback);
        }
        else
        {
            var origens = builder.Configuration.GetSection("Cors:OrigensPermitidas").Get<string[]>() ?? [];
            policy.WithOrigins(origens);
        }
        policy.AllowAnyMethod().AllowAnyHeader();
    });
});

builder.Services.AddRateLimiter(options =>
{
    options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
    options.AddFixedWindowLimiter("padrao", limitador =>
    {
        limitador.PermitLimit = 240;
        limitador.Window = TimeSpan.FromMinutes(1);
        limitador.QueueLimit = 0;
    });
});

var jwtSection = builder.Configuration.GetSection("Jwt");
var jwtKey = jwtSection["Key"];
if (string.IsNullOrWhiteSpace(jwtKey) || jwtKey.Length < 32)
{
    throw new InvalidOperationException("Jwt:Key deve estar configurada com pelo menos 32 caracteres.");
}

builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(options =>
    {
        options.MapInboundClaims = false;
        options.TokenValidationParameters = new TokenValidationParameters
        {
            ValidateIssuerSigningKey = true,
            IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(jwtKey)),
            ValidateIssuer = true,
            ValidIssuer = jwtSection["Issuer"] ?? "licithub",
            ValidateAudience = true,
            ValidAudience = jwtSection["Audience"] ?? "licithub",
            ValidateLifetime = true,
            ClockSkew = TimeSpan.FromSeconds(30)
        };
    });

builder.Services.AddAuthorization();

builder.Services.AddHttpClient<PncpService>(cliente =>
{
    cliente.BaseAddress = new Uri("https://pncp.gov.br/api/consulta/");
    cliente.Timeout = TimeSpan.FromSeconds(60);
    cliente.DefaultRequestHeaders.Add("Accept", "application/json");
    cliente.DefaultRequestHeaders.Add("User-Agent", "LicitHub/1.0");
});

builder.Services.AddSingleton<EditalRepository>();
builder.Services.AddSingleton<DisputaEventBus>();
builder.Services.AddSingleton<DisputaRepository>();
builder.Services.AddSingleton<SandboxPregaoService>();
builder.Services.AddSingleton<IPortalDisputaConnector>(sp => sp.GetRequiredService<SandboxPregaoService>());
builder.Services.AddHostedService<SandboxPregaoHostedService>();
builder.Services.AddSingleton<RoboRepository>();
builder.Services.AddHostedService<RoboLancesHostedService>();
builder.Services.AddSingleton<SincronizacaoPncpService>();
builder.Services.AddHostedService(sp => sp.GetRequiredService<SincronizacaoPncpService>());

var app = builder.Build();

try
{
    var repoInit = app.Services.GetRequiredService<EditalRepository>();
    await repoInit.GarantirTabelaDocumentosAsync();
    var disputaInit = app.Services.GetRequiredService<DisputaRepository>();
    await disputaInit.GarantirTabelasSandboxAsync();
    var roboInit = app.Services.GetRequiredService<RoboRepository>();
    await roboInit.GarantirTabelasRoboAsync();
}
catch (Exception ex)
{
    app.Logger.LogWarning(ex, "Não foi possível verificar tabelas iniciais no MySQL.");
}

if (!app.Environment.IsDevelopment())
    app.UseHttpsRedirection();

app.UseCors("Frontend");
app.UseRateLimiter();
app.UseAuthentication();
app.UseAuthorization();

static (long idUsuario, long idEmpresa)? ExtrairSessao(ClaimsPrincipal user)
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

app.MapGet("/api/dashboard", async (ClaimsPrincipal user, EditalRepository repository, ILogger<Program> logger) =>
{
    try
    {
        var sessao = ExtrairSessao(user);
        var dashboard = await repository.ObterDashboardCompletoAsync(sessao?.idEmpresa);
        return Results.Ok(dashboard);
    }
    catch (MySqlException ex)
    {
        logger.LogError(ex, "Falha ao consultar métricas do dashboard");
        return Results.Problem(title: "Banco de dados indisponível", detail: ex.Message, statusCode: 503);
    }
}).RequireRateLimiting("padrao");

app.MapPost("/api/sincronizar", async (SincronizacaoPncpService syncService, CancellationToken ct) =>
{
    var resultado = await syncService.SincronizarAgoraAsync(ct);
    return resultado.Sucesso
        ? Results.Ok(resultado)
        : Results.Problem(title: "Falha na sincronização PNCP", detail: resultado.Mensagem, statusCode: 502);
}).RequireRateLimiting("padrao");

app.MapGet("/api/licitacoes", async (
    EditalRepository repository,
    string? q,
    string? uf,
    decimal? valorMin,
    decimal? valorMax,
    string? modalidade,
    string? situacao,
    string? municipio,
    bool? apenasAbertas,
    string? ordenarPor,
    int pagina = 1,
    int tamanhoPagina = 20) =>
{
    var resultado = await repository.BuscarLicitacoesAsync(
        q, uf, valorMin, valorMax, modalidade, situacao, municipio, apenasAbertas, ordenarPor, pagina, tamanhoPagina);
    return Results.Ok(resultado);
}).RequireRateLimiting("padrao");

app.MapGet("/api/licitacoes/{id:long}", async (
    long id,
    EditalRepository repository,
    PncpService pncpService,
    CancellationToken ct) =>
{
    var detalhe = await repository.ObterLicitacaoDetalheAsync(id, pncpService, ct);
    return detalhe is null
        ? Results.NotFound(new { mensagem = "Licitação não encontrada." })
        : Results.Ok(detalhe);
}).RequireRateLimiting("padrao");

app.MapGet("/api/acompanhamentos", async (ClaimsPrincipal user, EditalRepository repository) =>
{
    var sessao = ExtrairSessao(user);
    if (sessao is null || sessao.Value.idEmpresa <= 0)
        return Results.Unauthorized();

    var lista = await repository.ListarAcompanhamentosAsync(sessao.Value.idEmpresa);
    return Results.Ok(lista);
}).RequireRateLimiting("padrao");

app.MapPost("/api/acompanhamentos", async (
    ClaimsPrincipal user,
    AdicionarAcompanhamentoRequest body,
    EditalRepository repository) =>
{
    var sessao = ExtrairSessao(user);
    if (sessao is null || sessao.Value.idEmpresa <= 0)
        return Results.Unauthorized();

    var id = await repository.AdicionarAcompanhamentoAsync(
        sessao.Value.idEmpresa, sessao.Value.idUsuario, body.IdLicitacao, body.Anotacoes);
    return Results.Ok(new { idAcompanhamento = id });
}).RequireRateLimiting("padrao");

app.MapPatch("/api/acompanhamentos/{id:long}/status", async (
    long id,
    ClaimsPrincipal user,
    AtualizarStatusAcompanhamentoRequest body,
    EditalRepository repository) =>
{
    var sessao = ExtrairSessao(user);
    if (sessao is null || sessao.Value.idEmpresa <= 0)
        return Results.Unauthorized();

    var ok = await repository.AtualizarStatusAcompanhamentoAsync(
        sessao.Value.idEmpresa, sessao.Value.idUsuario, id, body.Status, body.Observacao);
    return ok ? Results.NoContent() : Results.NotFound();
}).RequireRateLimiting("padrao");

app.MapDelete("/api/acompanhamentos/{id:long}", async (
    long id,
    ClaimsPrincipal user,
    EditalRepository repository) =>
{
    var sessao = ExtrairSessao(user);
    if (sessao is null || sessao.Value.idEmpresa <= 0)
        return Results.Unauthorized();

    var ok = await repository.ExcluirAcompanhamentoAsync(sessao.Value.idEmpresa, id);
    return ok ? Results.NoContent() : Results.NotFound();
}).RequireRateLimiting("padrao");

app.MapGet("/api/documentos", async (ClaimsPrincipal user, EditalRepository repository) =>
{
    var sessao = ExtrairSessao(user);
    if (sessao is null || sessao.Value.idEmpresa <= 0)
        return Results.Unauthorized();

    var lista = await repository.ListarDocumentosEmpresaAsync(sessao.Value.idEmpresa);
    return Results.Ok(lista);
}).RequireRateLimiting("padrao");

app.MapPost("/api/documentos", async (
    ClaimsPrincipal user,
    SalvarDocumentoRequest body,
    EditalRepository repository) =>
{
    var sessao = ExtrairSessao(user);
    if (sessao is null || sessao.Value.idEmpresa <= 0)
        return Results.Unauthorized();

    var salvo = await repository.SalvarDocumentoEmpresaAsync(
        sessao.Value.idEmpresa,
        sessao.Value.idUsuario,
        body.Titulo,
        body.NomeArquivo,
        body.Extensao ?? "pdf",
        body.TamanhoBytes,
        body.DataValidade,
        body.ConteudoBase64);
    return Results.Ok(salvo);
}).RequireRateLimiting("padrao");

app.MapDelete("/api/documentos/{id:long}", async (
    long id,
    ClaimsPrincipal user,
    EditalRepository repository) =>
{
    var sessao = ExtrairSessao(user);
    if (sessao is null || sessao.Value.idEmpresa <= 0)
        return Results.Unauthorized();

    var ok = await repository.ExcluirDocumentoEmpresaAsync(sessao.Value.idEmpresa, id);
    return ok ? Results.NoContent() : Results.NotFound();
}).RequireRateLimiting("padrao");

app.MapGet("/api/perfil-licitacoes", async (ClaimsPrincipal user, EditalRepository repository) =>
{
    var sessao = ExtrairSessao(user);
    if (sessao is null || sessao.Value.idEmpresa <= 0)
        return Results.Unauthorized();

    var perfil = await repository.ObterPerfilEmpresaAsync(sessao.Value.idEmpresa);
    return perfil is null ? Results.NoContent() : Results.Ok(perfil);
}).RequireRateLimiting("padrao");

app.MapPut("/api/perfil-licitacoes", async (
    ClaimsPrincipal user,
    PerfilLicitacoesDto body,
    EditalRepository repository) =>
{
    var sessao = ExtrairSessao(user);
    if (sessao is null || sessao.Value.idEmpresa <= 0)
        return Results.Unauthorized();

    await repository.SalvarPerfilEmpresaAsync(sessao.Value.idEmpresa, body);
    return Results.NoContent();
}).RequireRateLimiting("padrao");

app.MapGet("/api/alertas-config", async (ClaimsPrincipal user, EditalRepository repository) =>
{
    var sessao = ExtrairSessao(user);
    if (sessao is null || sessao.Value.idEmpresa <= 0)
        return Results.Unauthorized();

    var alertas = await repository.ObterAlertasEmpresaAsync(sessao.Value.idEmpresa);
    return alertas is null ? Results.NoContent() : Results.Ok(alertas);
}).RequireRateLimiting("padrao");

app.MapPut("/api/alertas-config", async (
    ClaimsPrincipal user,
    AlertasConfigDto body,
    EditalRepository repository) =>
{
    var sessao = ExtrairSessao(user);
    if (sessao is null || sessao.Value.idEmpresa <= 0)
        return Results.Unauthorized();

    await repository.SalvarAlertasEmpresaAsync(sessao.Value.idEmpresa, body);
    return Results.NoContent();
}).RequireRateLimiting("padrao");

app.MapDisputaSandboxEndpoints();
app.MapRoboLancesEndpoints();

app.Run();

public record AdicionarAcompanhamentoRequest(long IdLicitacao, string? Anotacoes);
public record AtualizarStatusAcompanhamentoRequest(string Status, string? Observacao);
public record SalvarDocumentoRequest(
    string Titulo,
    string NomeArquivo,
    string? Extensao,
    int TamanhoBytes,
    DateTime? DataValidade,
    string ConteudoBase64);
