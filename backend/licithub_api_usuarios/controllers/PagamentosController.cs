using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;
using licithub_api_usuarios.Dtos;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace licithub_api_usuarios.Controllers;

[ApiController]
[Route("api/pagamentos")]
public sealed class PagamentosController(
    IConfiguration configuration,
    IHttpClientFactory httpClientFactory,
    ILogger<PagamentosController> logger) : ControllerBase
{
    [HttpPost("checkout")]
    [AllowAnonymous]
    [ProducesResponseType<CheckoutMercadoPagoResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status502BadGateway)]
    public async Task<ActionResult<CheckoutMercadoPagoResponse>> CriarCheckout(
        [FromBody] CheckoutMercadoPagoRequest request,
        CancellationToken cancellationToken)
    {
        var accessToken = configuration["MercadoPago:AccessToken"]?.Trim();

        if (EhTokenPlaceholderOuVazio(accessToken))
        {
            logger.LogWarning(
                "MercadoPago:AccessToken ausente ou placeholder. Retornando modo simulado para o plano {PlanoId}.",
                request.PlanoId);

            return Ok(new CheckoutMercadoPagoResponse
            {
                ModoSimulado = true,
                Mensagem = "Assinatura ativada em modo demonstração."
            });
        }

        var frontendBase = ResolverFrontendBaseUrl();
        var planoEncoded = Uri.EscapeDataString(request.PlanoId.Trim());

        var payload = new Dictionary<string, object>
        {
            ["items"] = new[]
            {
                new Dictionary<string, object>
                {
                    ["id"] = request.PlanoId.Trim(),
                    ["title"] = request.Titulo.Trim(),
                    ["quantity"] = 1,
                    ["currency_id"] = "BRL",
                    ["unit_price"] = Math.Round(request.Valor, 2, MidpointRounding.AwayFromZero)
                }
            },
            ["back_urls"] = new Dictionary<string, string>
            {
                ["success"] = $"{frontendBase}/#/login?pagamento=sucesso&plano={planoEncoded}",
                ["failure"] = $"{frontendBase}/#/?pagamento=falha&plano={planoEncoded}",
                ["pending"] = $"{frontendBase}/#/login?pagamento=pendente&plano={planoEncoded}"
            },
            ["auto_return"] = "approved",
            ["external_reference"] = $"licithub-{request.PlanoId.Trim()}-{DateTimeOffset.UtcNow.ToUnixTimeSeconds()}"
        };

        if (!string.IsNullOrWhiteSpace(request.EmailPagador) && request.EmailPagador.Contains('@'))
        {
            payload["payer"] = new Dictionary<string, string>
            {
                ["email"] = request.EmailPagador.Trim()
            };
        }

        var client = httpClientFactory.CreateClient("MercadoPago");
        using var httpRequest = new HttpRequestMessage(HttpMethod.Post, "checkout/preferences");
        httpRequest.Headers.Authorization = new AuthenticationHeaderValue("Bearer", accessToken);
        httpRequest.Content = new StringContent(
            JsonSerializer.Serialize(payload),
            Encoding.UTF8,
            "application/json");

        try
        {
            using var response = await client.SendAsync(httpRequest, cancellationToken);
            var responseBody = await response.Content.ReadAsStringAsync(cancellationToken);

            if (!response.IsSuccessStatusCode)
            {
                logger.LogError(
                    "Mercado Pago retornou HTTP {StatusCode} ao criar preferência para {PlanoId}: {Body}",
                    (int)response.StatusCode,
                    request.PlanoId,
                    responseBody);

                return StatusCode(StatusCodes.Status502BadGateway, new ProblemDetails
                {
                    Status = StatusCodes.Status502BadGateway,
                    Title = "Falha ao iniciar checkout no Mercado Pago",
                    Detail = "Não foi possível gerar a preferência de pagamento no momento. Tente novamente."
                });
            }

            using var jsonDoc = JsonDocument.Parse(responseBody);
            var root = jsonDoc.RootElement;

            var sandboxInitPoint = root.TryGetProperty("sandbox_init_point", out var sandboxProp)
                ? sandboxProp.GetString()
                : null;
            var initPoint = root.TryGetProperty("init_point", out var initProp)
                ? initProp.GetString()
                : null;
            var preferenceId = root.TryGetProperty("id", out var idProp)
                ? idProp.GetString()
                : null;

            var checkoutUrl = !string.IsNullOrWhiteSpace(sandboxInitPoint)
                ? sandboxInitPoint
                : initPoint;

            if (string.IsNullOrWhiteSpace(checkoutUrl))
            {
                logger.LogError("Resposta do Mercado Pago sem sandbox_init_point/init_point: {Body}", responseBody);
                return StatusCode(StatusCodes.Status502BadGateway, new ProblemDetails
                {
                    Status = StatusCodes.Status502BadGateway,
                    Title = "Resposta inválida do Mercado Pago",
                    Detail = "A preferência foi criada sem URL de checkout."
                });
            }

            return Ok(new CheckoutMercadoPagoResponse
            {
                CheckoutUrl = checkoutUrl,
                PreferenceId = preferenceId,
                ModoSimulado = false
            });
        }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException)
        {
            logger.LogError(ex, "Erro de comunicação com a API do Mercado Pago.");
            return StatusCode(StatusCodes.Status502BadGateway, new ProblemDetails
            {
                Status = StatusCodes.Status502BadGateway,
                Title = "Serviço de pagamento indisponível",
                Detail = "Não foi possível conectar ao Mercado Pago. Tente novamente em instantes."
            });
        }
    }

    private string ResolverFrontendBaseUrl()
    {
        var origin = Request.Headers.Origin.ToString().Trim();
        if (Uri.TryCreate(origin, UriKind.Absolute, out var originUri)
            && (originUri.Scheme == Uri.UriSchemeHttp || originUri.Scheme == Uri.UriSchemeHttps))
        {
            return origin.TrimEnd('/');
        }

        var configurado = configuration["MercadoPago:FrontendBaseUrl"]?.Trim();
        if (!string.IsNullOrWhiteSpace(configurado))
        {
            return configurado.TrimEnd('/');
        }

        return "http://localhost:8080";
    }

    private static bool EhTokenPlaceholderOuVazio(string? token)
    {
        if (string.IsNullOrWhiteSpace(token))
        {
            return true;
        }

        return token.Contains("SEU_TOKEN", StringComparison.OrdinalIgnoreCase)
            || token.Contains("PLACEHOLDER", StringComparison.OrdinalIgnoreCase)
            || token.Contains("YOUR_ACCESS_TOKEN", StringComparison.OrdinalIgnoreCase)
            || token.StartsWith("APP_USR-XXXX", StringComparison.OrdinalIgnoreCase);
    }
}
