namespace licithub_api_usuarios.Models;

public sealed class CofreEmpresa
{
    public long Id { get; set; }
    public string CofreUuid { get; set; } = string.Empty;
    public string HashCnpjBlind { get; set; } = string.Empty;
    public string? HashCpfResponsavelBlind { get; set; }
    public byte[] DadosIdentificacaoCifrados { get; set; } = [];
    public byte[] DadosResponsavelCifrados { get; set; } = [];
    public byte[] DadosEstrategicosCifrados { get; set; } = [];
    public short VersaoChave { get; set; } = 1;
    public bool OnboardingConcluido { get; set; }
    public bool Anonimizado { get; set; }
    public DateTime DataCriacao { get; set; } = DateTime.UtcNow;
    public DateTime DataAtualizacao { get; set; } = DateTime.UtcNow;
    public DateTime? DataAnonimizacao { get; set; }
}

public sealed class CofreConsentimento
{
    public long Id { get; set; }
    public string CofreUuid { get; set; } = string.Empty;
    public string Finalidade { get; set; } = string.Empty;
    public string VersaoTermo { get; set; } = string.Empty;
    public string HashTextoTermo { get; set; } = string.Empty;
    public string? NomeAssinante { get; set; }
    public bool Concedido { get; set; } = true;
    public string? IpMascarado { get; set; }
    public string? HashIpOrigem { get; set; }
    public string? UserAgent { get; set; }
    public DateTime DataRegistro { get; set; } = DateTime.UtcNow;
    public DateTime? DataRevogacao { get; set; }
}

public sealed class CofreAuditoria
{
    public long Id { get; set; }
    public string CofreUuid { get; set; } = string.Empty;
    public long IdUsuarioAtor { get; set; }
    public string Operacao { get; set; } = string.Empty;
    public string? Detalhe { get; set; }
    public string? HashIpOrigem { get; set; }
    public string? UserAgent { get; set; }
    public DateTime DataOcorrencia { get; set; } = DateTime.UtcNow;
}
