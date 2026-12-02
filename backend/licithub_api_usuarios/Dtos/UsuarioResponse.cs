namespace licithub_api_usuarios.Dtos;

public sealed record UsuarioResponse(
    long Id,
    string Nome,
    string Email,
    bool OnboardingConcluido = true,
    bool EhAdmin = false,
    string? RazaoSocial = null,
    string? Cnpj = null
);
