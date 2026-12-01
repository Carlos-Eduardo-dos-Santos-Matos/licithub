using System.ComponentModel.DataAnnotations;

namespace licithub_api_usuarios.Dtos;

public sealed record GoogleLoginRequest
{
    [Required, EmailAddress, StringLength(254)]
    public required string Email { get; init; }

    [StringLength(150)]
    public string? Nome { get; init; }
}
