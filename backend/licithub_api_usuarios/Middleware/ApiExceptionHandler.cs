using System.Security.Cryptography;
using Microsoft.AspNetCore.Diagnostics;
using Microsoft.AspNetCore.Mvc;

namespace licithub_api_usuarios.Middleware;

internal sealed class ApiExceptionHandler(ILogger<ApiExceptionHandler> logger) : IExceptionHandler
{
    public async ValueTask<bool> TryHandleAsync(
        HttpContext httpContext,
        Exception exception,
        CancellationToken cancellationToken)
    {
        var (status, title, detail) = exception switch
        {
            ArgumentException argEx => (
                StatusCodes.Status400BadRequest,
                "Dados inválidos",
                argEx.Message),
            InvalidOperationException invEx => (
                StatusCodes.Status409Conflict,
                "Conflito de operação",
                invEx.Message),
            UnauthorizedAccessException => (
                StatusCodes.Status403Forbidden,
                "Acesso negado",
                "Você não possui permissão para acessar este cofre empresarial."),
            CryptographicException => (
                StatusCodes.Status500InternalServerError,
                "Erro de integridade criptográfica",
                "Não foi possível verificar a autenticidade criptográfica dos dados solicitados."),
            KeyNotFoundException => (
                StatusCodes.Status404NotFound,
                "Não encontrado",
                "O recurso solicitado não foi encontrado."),
            _ => (0, string.Empty, string.Empty)
        };

        if (status == 0)
            return false;

        // Nunca loga payload sensível; apenas o tipo e caminho da rota
        logger.LogWarning("Exceção de domínio tratada ({Status} - {Title}) em {Path}",
            status, title, httpContext.Request.Path);

        httpContext.Response.StatusCode = status;
        await httpContext.Response.WriteAsJsonAsync(new ProblemDetails
        {
            Status = status,
            Title = title,
            Detail = detail,
            Instance = httpContext.Request.Path
        }, cancellationToken);
        return true;
    }
}
