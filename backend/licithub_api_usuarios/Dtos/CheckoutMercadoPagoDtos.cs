using System.ComponentModel.DataAnnotations;

namespace licithub_api_usuarios.Dtos;

public sealed record CheckoutMercadoPagoRequest
{
    [Required(ErrorMessage = "Informe o identificador do plano.")]
    [MaxLength(60)]
    public string PlanoId { get; init; } = string.Empty;

    [Required(ErrorMessage = "Informe o título do plano.")]
    [MaxLength(160)]
    public string Titulo { get; init; } = string.Empty;

    [Range(0.01, 1000000.0, ErrorMessage = "O valor deve ser maior que zero.")]
    public decimal Valor { get; init; }

    [MaxLength(180)]
    public string? EmailPagador { get; init; }
}

public sealed record CheckoutMercadoPagoResponse
{
    public string? CheckoutUrl { get; init; }
    public string? PreferenceId { get; init; }
    public bool ModoSimulado { get; init; }
    public string? Mensagem { get; init; }
}
