using System.ComponentModel.DataAnnotations;

namespace licithub_api_usuarios.Dtos;

public sealed record DadosIdentificacaoEmpresaDto(
    [Required, MinLength(3), MaxLength(200)] string RazaoSocial,
    [MaxLength(200)] string? NomeFantasia,
    [Required, MinLength(14), MaxLength(18)] string Cnpj,
    [MaxLength(30)] string? InscricaoEstadual,
    [MaxLength(30)] string? InscricaoMunicipal,
    [Required, MaxLength(20)] string Porte,
    [Required, MaxLength(40)] string RegimeTributario,
    int? AnoFundacao,
    [MaxLength(12)] string? Cep,
    [Required, MaxLength(200)] string Logradouro,
    [MaxLength(30)] string? Numero,
    [MaxLength(100)] string? Complemento,
    [MaxLength(100)] string? Bairro,
    [Required, MaxLength(100)] string MunicipioSede,
    [Required, MinLength(2), MaxLength(2)] string UfSede
);

public sealed record DadosResponsavelLegalDto(
    [Required, MinLength(3), MaxLength(150)] string NomeCompleto,
    [Required, MinLength(11), MaxLength(14)] string Cpf,
    [Required, MaxLength(80)] string Cargo,
    [Required, EmailAddress, MaxLength(254)] string EmailCorporativo,
    [Required, MinLength(10), MaxLength(25)] string TelefoneWhatsapp
);

public sealed record DadosEstrategicosPerfilamentoDto(
    bool AtuacaoNacional,
    List<string> UfsAtuacao,
    List<string> EsferasInteresse,
    [Required, MaxLength(20)] string CnaePrincipal,
    [MaxLength(200)] string? DescricaoCnaePrincipal,
    List<string> CnaesSecundarios,
    List<string> SegmentosAtuacao,
    string PalavrasChavePositivas,
    string? PalavrasChaveNegativas,
    List<string> ModalidadesPreferidas,
    decimal? CapitalSocial,
    decimal? TicketMinimo,
    decimal? TicketMaximo,
    decimal? MargemMinimaAlvoPercentual,
    bool BeneficioMeEpp,
    List<string> CertidoesDisponiveis
);

public sealed record ConsentimentoTermosLgpdDto(
    bool AceiteTermosUsoCondicoes,
    bool AceitePoliticaPrivacidadeLgpd,
    bool AceitePerfilamentoLicitacoes,
    bool AceiteComunicacoesAlertas,
    [Required, MinLength(3), MaxLength(150)] string NomeAssinanteEletronico,
    string? VersaoTermo,
    string? TextoIntegralAssinado
);

public sealed record OnboardingEmpresaRequest(
    [Required] DadosIdentificacaoEmpresaDto Identificacao,
    [Required] DadosResponsavelLegalDto Responsavel,
    [Required] DadosEstrategicosPerfilamentoDto Perfilamento,
    [Required] ConsentimentoTermosLgpdDto ConsentimentoLgpd
);

public sealed record StatusCofreResponse(
    bool OnboardingConcluido,
    bool EhAdmin,
    string CofreUuid,
    string VersaoTermoAtual,
    List<ResumoConsentimentoDto> ConsentimentosAtivos
);

public sealed record ResumoConsentimentoDto(
    string Finalidade,
    string VersaoTermo,
    string? NomeAssinante,
    bool Concedido,
    DateTime DataRegistro,
    DateTime? DataRevogacao
);

public sealed record PerfilCofreCompletoResponse(
    string CofreUuid,
    bool OnboardingConcluido,
    DateTime DataAtualizacao,
    DadosIdentificacaoEmpresaDto Identificacao,
    DadosResponsavelLegalDto Responsavel,
    DadosEstrategicosPerfilamentoDto Perfilamento,
    List<ResumoConsentimentoDto> Consentimentos
);

public sealed record EventoAuditoriaCofreDto(
    long Id,
    string Operacao,
    string? Detalhe,
    DateTime DataOcorrencia
);

public sealed record PortabilidadeLgpdResponse(
    string Controlador,
    string BaseLegal,
    DateTime DataExportacaoUtc,
    string CofreUuid,
    UsuarioResponse DadosContaLogin,
    PerfilCofreCompletoResponse? DadosCofreSensivel,
    List<EventoAuditoriaCofreDto> HistoricoAuditoria
);

public sealed record RevogarConsentimentoRequest(
    [Required] string Finalidade
);
