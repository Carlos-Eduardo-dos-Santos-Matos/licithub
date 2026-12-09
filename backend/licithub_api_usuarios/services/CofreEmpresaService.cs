using System.Data;
using System.Text.Json;
using licithub_api_usuarios.Configuration;
using licithub_api_usuarios.Data;
using licithub_api_usuarios.Dtos;
using licithub_api_usuarios.Models;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using MySqlConnector;

namespace licithub_api_usuarios.Services;

public interface ICofreEmpresaService
{
    Task<StatusCofreResponse> ObterStatusAsync(long idUsuario, long idEmpresa, string emailUsuario, CancellationToken ct);
    Task<PerfilCofreCompletoResponse?> ObterPerfilAsync(long idUsuario, long idEmpresa, string? ipOrigem, string? userAgent, CancellationToken ct);
    Task<StatusCofreResponse> SalvarOnboardingAsync(long idUsuario, long idEmpresa, OnboardingEmpresaRequest request, string? ipOrigem, string? userAgent, CancellationToken ct);
    Task<PortabilidadeLgpdResponse> ExportarPortabilidadeAsync(long idUsuario, long idEmpresa, string? ipOrigem, string? userAgent, CancellationToken ct);
    Task<List<EventoAuditoriaCofreDto>> ListarAuditoriaAsync(long idUsuario, long idEmpresa, CancellationToken ct);
    Task RevogarConsentimentoAsync(long idUsuario, long idEmpresa, string finalidade, string? ipOrigem, string? userAgent, CancellationToken ct);
    Task ExcluirEAnonimizarContaAsync(long idUsuario, long idEmpresa, string? ipOrigem, string? userAgent, CancellationToken ct);
}

public sealed class CofreEmpresaService(
    ContextoBanco contextoOperacional,
    ContextoCofre contextoCofre,
    ICriptografiaCofreService criptografia,
    IOptions<CofreSecurityOptions> opcoesCofre) : ICofreEmpresaService
{
    private const string EmailAdminPadrao = "admin@licithub.com";
    private static readonly HashSet<string> PortesValidos = ["MEI", "ME", "EPP", "MEDIO", "GRANDE"];
    private static readonly HashSet<string> UfsValidas =
    [
        "AC", "AL", "AP", "AM", "BA", "CE", "DF", "ES", "GO", "MA", "MT", "MS", "MG",
        "PA", "PB", "PR", "PE", "PI", "RJ", "RN", "RS", "RO", "RR", "SC", "SP", "SE", "TO"
    ];

    private readonly CofreSecurityOptions _cfg = opcoesCofre.Value;

    public async Task<StatusCofreResponse> ObterStatusAsync(
        long idUsuario,
        long idEmpresa,
        string emailUsuario,
        CancellationToken ct)
    {
        var ehAdmin = string.Equals(emailUsuario.Trim(), EmailAdminPadrao, StringComparison.OrdinalIgnoreCase);
        var (cofreUuid, onboardingOp) = await GarantirVinculoCofreEmpresaAsync(idUsuario, idEmpresa, ehAdmin, ct);

        var registroCofre = await contextoCofre.EmpresasCofre
            .AsNoTracking()
            .SingleOrDefaultAsync(c => c.CofreUuid == cofreUuid && !c.Anonimizado, ct);

        var consentimentos = await ObterConsentimentosAtivosAsync(cofreUuid, ct);
        var concluido = ehAdmin || onboardingOp || (registroCofre?.OnboardingConcluido ?? false);

        return new StatusCofreResponse(
            concluido,
            ehAdmin,
            cofreUuid,
            _cfg.VersaoTermoLgpd,
            consentimentos);
    }

    public async Task<PerfilCofreCompletoResponse?> ObterPerfilAsync(
        long idUsuario,
        long idEmpresa,
        string? ipOrigem,
        string? userAgent,
        CancellationToken ct)
    {
        var (cofreUuid, _) = await GarantirVinculoCofreEmpresaAsync(idUsuario, idEmpresa, false, ct);

        var cofre = await contextoCofre.EmpresasCofre
            .AsNoTracking()
            .SingleOrDefaultAsync(c => c.CofreUuid == cofreUuid && !c.Anonimizado, ct);

        if (cofre is null)
            return null;

        var identificacao = criptografia.DescifrarObjeto<DadosIdentificacaoEmpresaDto>(
            cofre.DadosIdentificacaoCifrados, cofreUuid, "ct_dados_identificacao");
        var responsavel = criptografia.DescifrarObjeto<DadosResponsavelLegalDto>(
            cofre.DadosResponsavelCifrados, cofreUuid, "ct_dados_responsavel");
        var perfilamento = criptografia.DescifrarObjeto<DadosEstrategicosPerfilamentoDto>(
            cofre.DadosEstrategicosCifrados, cofreUuid, "ct_dados_estrategicos");

        await RegistrarAuditoriaAsync(
            cofreUuid,
            idUsuario,
            "LEITURA_PERFIL",
            "Titular consultou e decifrou dados do cofre empresarial.",
            ipOrigem,
            userAgent,
            ct);

        var consentimentos = await ObterConsentimentosAtivosAsync(cofreUuid, ct);

        return new PerfilCofreCompletoResponse(
            cofreUuid,
            cofre.OnboardingConcluido,
            cofre.DataAtualizacao,
            identificacao,
            responsavel,
            perfilamento,
            consentimentos);
    }

    public async Task<StatusCofreResponse> SalvarOnboardingAsync(
        long idUsuario,
        long idEmpresa,
        OnboardingEmpresaRequest request,
        string? ipOrigem,
        string? userAgent,
        CancellationToken ct)
    {
        ValidarRequisicaoOnboarding(request);

        var (cofreUuid, _) = await GarantirVinculoCofreEmpresaAsync(idUsuario, idEmpresa, false, ct);

        var cnpjNorm = criptografia.NormalizarDocumento(request.Identificacao.Cnpj);
        var cpfNorm = criptografia.NormalizarDocumento(request.Responsavel.Cpf);

        var blindCnpj = criptografia.GerarBlindIndex($"CNPJ:{cnpjNorm}");
        var blindCpf = criptografia.GerarBlindIndex($"CPF:{cpfNorm}");

        var cnpjEmUso = await contextoCofre.EmpresasCofre
            .AnyAsync(c => c.HashCnpjBlind == blindCnpj && c.CofreUuid != cofreUuid && !c.Anonimizado, ct);
        if (cnpjEmUso)
            throw new InvalidOperationException("Este CNPJ já está registrado em outra conta empresarial ativa.");

        var blobIdentificacao = criptografia.CifrarObjeto(
            request.Identificacao with { Cnpj = cnpjNorm, UfSede = request.Identificacao.UfSede.Trim().ToUpperInvariant() },
            cofreUuid,
            "ct_dados_identificacao");

        var blobResponsavel = criptografia.CifrarObjeto(
            request.Responsavel with { Cpf = cpfNorm, EmailCorporativo = request.Responsavel.EmailCorporativo.Trim().ToLowerInvariant() },
            cofreUuid,
            "ct_dados_responsavel");

        var blobEstrategico = criptografia.CifrarObjeto(
            request.Perfilamento,
            cofreUuid,
            "ct_dados_estrategicos");

        var agora = DateTime.UtcNow;
        var existente = await contextoCofre.EmpresasCofre
            .SingleOrDefaultAsync(c => c.CofreUuid == cofreUuid, ct);

        var operacaoAuditoria = existente is null ? "CONCLUIR_ONBOARDING" : "ATUALIZACAO_PERFIL";

        if (existente is null)
        {
            existente = new CofreEmpresa
            {
                CofreUuid = cofreUuid,
                HashCnpjBlind = blindCnpj,
                HashCpfResponsavelBlind = blindCpf,
                DadosIdentificacaoCifrados = blobIdentificacao,
                DadosResponsavelCifrados = blobResponsavel,
                DadosEstrategicosCifrados = blobEstrategico,
                VersaoChave = criptografia.VersaoChaveAtual,
                OnboardingConcluido = true,
                Anonimizado = false,
                DataCriacao = agora,
                DataAtualizacao = agora
            };
            contextoCofre.EmpresasCofre.Add(existente);
        }
        else
        {
            existente.HashCnpjBlind = blindCnpj;
            existente.HashCpfResponsavelBlind = blindCpf;
            existente.DadosIdentificacaoCifrados = blobIdentificacao;
            existente.DadosResponsavelCifrados = blobResponsavel;
            existente.DadosEstrategicosCifrados = blobEstrategico;
            existente.VersaoChave = criptografia.VersaoChaveAtual;
            existente.OnboardingConcluido = true;
            existente.Anonimizado = false;
            existente.DataAnonimizacao = null;
            existente.DataAtualizacao = agora;
        }

        // Registra assinatura eletrônica dos Termos e consentimentos granulares (LGPD Art. 8º)
        var versaoTermo = string.IsNullOrWhiteSpace(request.ConsentimentoLgpd.VersaoTermo)
            ? _cfg.VersaoTermoLgpd
            : request.ConsentimentoLgpd.VersaoTermo.Trim();
        var hashTexto = criptografia.GerarHashSha256Hex(
            request.ConsentimentoLgpd.TextoIntegralAssinado ?? $"LicitHub-Termos-{versaoTermo}");
        var (ipMasc, ipHmac) = criptografia.ProtegerIpOrigem(ipOrigem);
        var uaTruncado = Truncar(userAgent, 255);
        var nomeAssinante = Truncar(request.ConsentimentoLgpd.NomeAssinanteEletronico.Trim(), 150);

        (string finalidade, bool concedido)[] itensConsentimento =
        [
            ("TERMOS_USO_E_CONDICOES", request.ConsentimentoLgpd.AceiteTermosUsoCondicoes),
            ("POLITICA_PRIVACIDADE_LGPD", request.ConsentimentoLgpd.AceitePoliticaPrivacidadeLgpd),
            ("PERFILAMENTO_LICITACOES", request.ConsentimentoLgpd.AceitePerfilamentoLicitacoes),
            ("COMUNICACOES_ALERTAS", request.ConsentimentoLgpd.AceiteComunicacoesAlertas)
        ];

        foreach (var (finalidade, concedido) in itensConsentimento)
        {
            contextoCofre.Consentimentos.Add(new CofreConsentimento
            {
                CofreUuid = cofreUuid,
                Finalidade = finalidade,
                VersaoTermo = versaoTermo,
                HashTextoTermo = hashTexto,
                NomeAssinante = nomeAssinante,
                Concedido = concedido,
                IpMascarado = ipMasc,
                HashIpOrigem = ipHmac,
                UserAgent = uaTruncado,
                DataRegistro = agora,
                DataRevogacao = concedido ? null : agora
            });
        }

        contextoCofre.Auditorias.Add(new CofreAuditoria
        {
            CofreUuid = cofreUuid,
            IdUsuarioAtor = idUsuario,
            Operacao = operacaoAuditoria,
            Detalhe = $"Dados empresariais cifrados (AES-256-GCM v{criptografia.VersaoChaveAtual}).",
            HashIpOrigem = ipHmac,
            UserAgent = uaTruncado,
            DataOcorrencia = agora
        });

        contextoCofre.Auditorias.Add(new CofreAuditoria
        {
            CofreUuid = cofreUuid,
            IdUsuarioAtor = idUsuario,
            Operacao = "ASSINATURA_TERMOS_CONSENTIMENTO",
            Detalhe = $"Termos {versaoTermo} assinados eletronicamente (SHA256={hashTexto[..16]}...).",
            HashIpOrigem = ipHmac,
            UserAgent = uaTruncado,
            DataOcorrencia = agora
        });

        await contextoCofre.SaveChangesAsync(ct);

        // Sincroniza APENAS metadados operacionais e filtros não-sensíveis no banco operacional
        await SincronizarFiltrosOperacionaisAsync(idEmpresa, cnpjNorm, request, ct);

        var consentimentosAtivos = await ObterConsentimentosAtivosAsync(cofreUuid, ct);
        return new StatusCofreResponse(true, false, cofreUuid, versaoTermo, consentimentosAtivos);
    }

    public async Task<PortabilidadeLgpdResponse> ExportarPortabilidadeAsync(
        long idUsuario,
        long idEmpresa,
        string? ipOrigem,
        string? userAgent,
        CancellationToken ct)
    {
        var usuario = await contextoOperacional.Usuarios
            .AsNoTracking()
            .SingleOrDefaultAsync(u => u.Id == idUsuario && u.Ativo, ct)
            ?? throw new KeyNotFoundException("Usuário autenticado não encontrado.");

        var ehAdmin = string.Equals(usuario.Email, EmailAdminPadrao, StringComparison.OrdinalIgnoreCase);
        var (cofreUuid, onboardingOp) = await GarantirVinculoCofreEmpresaAsync(idUsuario, idEmpresa, ehAdmin, ct);

        var perfilCofre = await ObterPerfilAsync(idUsuario, idEmpresa, ipOrigem, userAgent, ct);

        await RegistrarAuditoriaAsync(
            cofreUuid,
            idUsuario,
            "EXPORTACAO_PORTABILIDADE",
            "Pacote JSON de portabilidade gerado conforme Art. 18, V da LGPD.",
            ipOrigem,
            userAgent,
            ct);

        var auditoria = await ListarAuditoriaAsync(idUsuario, idEmpresa, ct);

        return new PortabilidadeLgpdResponse(
            Controlador: "LicitHub Plataforma Inteligente de Licitações",
            BaseLegal: "Lei nº 13.709/2018 (LGPD - Art. 7º, I e V; Art. 18, II e V) e Lei nº 12.965/2014 (Marco Civil)",
            DataExportacaoUtc: DateTime.UtcNow,
            CofreUuid: cofreUuid,
            DadosContaLogin: new UsuarioResponse(
                usuario.Id,
                usuario.Nome,
                usuario.Email,
                ehAdmin || onboardingOp || (perfilCofre?.OnboardingConcluido ?? false),
                ehAdmin,
                perfilCofre?.Identificacao.RazaoSocial,
                perfilCofre?.Identificacao.Cnpj),
            DadosCofreSensivel: perfilCofre,
            HistoricoAuditoria: auditoria);
    }

    public async Task<List<EventoAuditoriaCofreDto>> ListarAuditoriaAsync(
        long idUsuario,
        long idEmpresa,
        CancellationToken ct)
    {
        var (cofreUuid, _) = await GarantirVinculoCofreEmpresaAsync(idUsuario, idEmpresa, false, ct);

        return await contextoCofre.Auditorias
            .AsNoTracking()
            .Where(a => a.CofreUuid == cofreUuid)
            .OrderByDescending(a => a.DataOcorrencia)
            .ThenByDescending(a => a.Id)
            .Take(100)
            .Select(a => new EventoAuditoriaCofreDto(a.Id, a.Operacao, a.Detalhe, a.DataOcorrencia))
            .ToListAsync(ct);
    }

    public async Task RevogarConsentimentoAsync(
        long idUsuario,
        long idEmpresa,
        string finalidade,
        string? ipOrigem,
        string? userAgent,
        CancellationToken ct)
    {
        var finNorm = finalidade.Trim().ToUpperInvariant();
        if (finNorm is "TERMOS_USO_E_CONDICOES" or "POLITICA_PRIVACIDADE_LGPD" or "PERFILAMENTO_LICITACOES")
        {
            throw new InvalidOperationException(
                "Este consentimento é essencial para o funcionamento da conta. Para encerrá-lo, utilize a opção de Exclusão e Anonimização da Conta (Art. 18, VI da LGPD).");
        }

        var (cofreUuid, _) = await GarantirVinculoCofreEmpresaAsync(idUsuario, idEmpresa, false, ct);
        var agora = DateTime.UtcNow;

        var ativos = await contextoCofre.Consentimentos
            .Where(c => c.CofreUuid == cofreUuid && c.Finalidade == finNorm && c.Concedido && c.DataRevogacao == null)
            .ToListAsync(ct);

        foreach (var item in ativos)
        {
            item.Concedido = false;
            item.DataRevogacao = agora;
        }

        var (_, ipHmac) = criptografia.ProtegerIpOrigem(ipOrigem);
        contextoCofre.Auditorias.Add(new CofreAuditoria
        {
            CofreUuid = cofreUuid,
            IdUsuarioAtor = idUsuario,
            Operacao = "REVOGACAO_CONSENTIMENTO",
            Detalhe = $"Consentimento opcional revogado: {finNorm}.",
            HashIpOrigem = ipHmac,
            UserAgent = Truncar(userAgent, 255),
            DataOcorrencia = agora
        });

        await contextoCofre.SaveChangesAsync(ct);
    }

    public async Task ExcluirEAnonimizarContaAsync(
        long idUsuario,
        long idEmpresa,
        string? ipOrigem,
        string? userAgent,
        CancellationToken ct)
    {
        var usuario = await contextoOperacional.Usuarios
            .SingleOrDefaultAsync(u => u.Id == idUsuario, ct)
            ?? throw new KeyNotFoundException("Usuário não encontrado.");

        if (string.Equals(usuario.Email, EmailAdminPadrao, StringComparison.OrdinalIgnoreCase))
            throw new InvalidOperationException("A conta administrativa padrão de demonstração não pode ser anonimizada.");

        var (cofreUuid, _) = await GarantirVinculoCofreEmpresaAsync(idUsuario, idEmpresa, false, ct);
        var agora = DateTime.UtcNow;
        var (_, ipHmac) = criptografia.ProtegerIpOrigem(ipOrigem);

        // 1. Destruição criptográfica dos BLOBs sensíveis no banco Cofre
        var registroCofre = await contextoCofre.EmpresasCofre
            .SingleOrDefaultAsync(c => c.CofreUuid == cofreUuid, ct);

        if (registroCofre is not null)
        {
            registroCofre.DadosIdentificacaoCifrados = [0];
            registroCofre.DadosResponsavelCifrados = [0];
            registroCofre.DadosEstrategicosCifrados = [0];
            registroCofre.HashCnpjBlind = criptografia.GerarHashSha256Hex($"ANON:{cofreUuid}:{Guid.NewGuid():N}");
            registroCofre.HashCpfResponsavelBlind = null;
            registroCofre.OnboardingConcluido = false;
            registroCofre.Anonimizado = true;
            registroCofre.DataAnonimizacao = agora;
            registroCofre.DataAtualizacao = agora;
        }

        var consentimentos = await contextoCofre.Consentimentos
            .Where(c => c.CofreUuid == cofreUuid && c.DataRevogacao == null)
            .ToListAsync(ct);
        foreach (var c in consentimentos)
        {
            c.Concedido = false;
            c.NomeAssinante = "ANONIMIZADO_LGPD";
            c.DataRevogacao = agora;
        }

        contextoCofre.Auditorias.Add(new CofreAuditoria
        {
            CofreUuid = cofreUuid,
            IdUsuarioAtor = idUsuario,
            Operacao = "ANONIMIZACAO_EXCLUSAO",
            Detalhe = "Dados sensíveis destruídos no cofre e conta operacional anonimizada (Art. 18, VI LGPD).",
            HashIpOrigem = ipHmac,
            UserAgent = Truncar(userAgent, 255),
            DataOcorrencia = agora
        });

        await contextoCofre.SaveChangesAsync(ct);

        // 2. Anonimização e bloqueio no banco operacional (`db_licitacoes`)
        var sufixoAnon = Guid.NewGuid().ToString("N")[..14].ToUpperInvariant();
        var conn = (MySqlConnection)contextoOperacional.Database.GetDbConnection();
        if (conn.State != ConnectionState.Open)
            await conn.OpenAsync(ct);

        await using var tx = await conn.BeginTransactionAsync(ct);

        await using (var cmdUser = new MySqlCommand(@"
            UPDATE tb_usuarios
            SET nm_usuario = 'Titular Anonimizado (LGPD)',
                ds_email = @EmailAnon,
                cd_refresh_token = NULL,
                dh_expiracao_refresh_token = NULL,
                fl_ativo = 0,
                dh_exclusao = @Agora
            WHERE id_usuario = @IdUsuario;", conn, tx))
        {
            cmdUser.Parameters.AddWithValue("@EmailAnon", $"anon.{sufixoAnon.ToLowerInvariant()}@removido.lgpd");
            cmdUser.Parameters.AddWithValue("@Agora", agora);
            cmdUser.Parameters.AddWithValue("@IdUsuario", idUsuario);
            await cmdUser.ExecuteNonQueryAsync(ct);
        }

        await using (var cmdContatos = new MySqlCommand(@"
            DELETE FROM tb_empresas_emails WHERE id_empresa = @IdEmpresa;
            DELETE FROM tb_empresas_telefones WHERE id_empresa = @IdEmpresa;
            UPDATE tb_empresas
            SET nm_razao_social = 'Empresa Anonimizada LGPD',
                nm_fantasia = NULL,
                nr_cnpj = @CnpjAnon,
                fl_onboarding_concluido = 0,
                dh_exclusao = @Agora
            WHERE id_empresa = @IdEmpresa;", conn, tx))
        {
            cmdContatos.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
            cmdContatos.Parameters.AddWithValue("@CnpjAnon", sufixoAnon);
            cmdContatos.Parameters.AddWithValue("@Agora", agora);
            await cmdContatos.ExecuteNonQueryAsync(ct);
        }

        await tx.CommitAsync(ct);
    }

    private void ValidarRequisicaoOnboarding(OnboardingEmpresaRequest req)
    {
        if (!req.ConsentimentoLgpd.AceiteTermosUsoCondicoes ||
            !req.ConsentimentoLgpd.AceitePoliticaPrivacidadeLgpd ||
            !req.ConsentimentoLgpd.AceitePerfilamentoLicitacoes)
        {
            throw new ArgumentException(
                "É obrigatório aceitar os Termos e Condições de Uso, a Política de Privacidade (LGPD) e o tratamento para Perfilamento de Licitações.");
        }

        if (string.IsNullOrWhiteSpace(req.ConsentimentoLgpd.NomeAssinanteEletronico) ||
            req.ConsentimentoLgpd.NomeAssinanteEletronico.Trim().Length < 3)
        {
            throw new ArgumentException("Informe o nome completo para assinatura eletrônica dos Termos e Condições.");
        }

        if (!criptografia.ValidarCnpj(req.Identificacao.Cnpj))
            throw new ArgumentException("O CNPJ informado é inválido (dígitos verificadores incorretos).");

        if (!criptografia.ValidarCpf(req.Responsavel.Cpf))
            throw new ArgumentException("O CPF do responsável legal é inválido (dígitos verificadores incorretos).");

        var porte = req.Identificacao.Porte.Trim().ToUpperInvariant();
        if (!PortesValidos.Contains(porte))
            throw new ArgumentException("Porte empresarial inválido. Use MEI, ME, EPP, MEDIO ou GRANDE.");

        var ufSede = req.Identificacao.UfSede.Trim().ToUpperInvariant();
        if (!UfsValidas.Contains(ufSede))
            throw new ArgumentException("UF sede inválida.");

        if (!req.Perfilamento.AtuacaoNacional && (req.Perfilamento.UfsAtuacao is null || req.Perfilamento.UfsAtuacao.Count == 0))
            throw new ArgumentException("Selecione pelo menos um estado (UF) de atuação ou marque Atuação Nacional.");

        if (req.Perfilamento.TicketMinimo.HasValue &&
            req.Perfilamento.TicketMaximo.HasValue &&
            req.Perfilamento.TicketMaximo.Value < req.Perfilamento.TicketMinimo.Value)
        {
            throw new ArgumentException("O Ticket Máximo não pode ser menor que o Ticket Mínimo.");
        }
    }

    private async Task<(string cofreUuid, bool onboardingConcluido)> GarantirVinculoCofreEmpresaAsync(
        long idUsuario,
        long idEmpresa,
        bool ehAdmin,
        CancellationToken ct)
    {
        // Valida ownership multi-tenant: usuário deve possuir vínculo ATIVO com idEmpresa
        var possuiVinculo = await contextoOperacional.UsuariosEmpresas
            .AsNoTracking()
            .AnyAsync(v => v.IdUsuario == idUsuario && v.IdEmpresa == idEmpresa && v.StatusVinculo == "ATIVO", ct);

        if (!possuiVinculo)
            throw new UnauthorizedAccessException("Acesso negado ao cofre desta empresa.");

        var conn = (MySqlConnection)contextoOperacional.Database.GetDbConnection();
        if (conn.State != ConnectionState.Open)
            await conn.OpenAsync(ct);

        await using var cmd = new MySqlCommand(
            "SELECT cd_cofre_uuid, fl_onboarding_concluido FROM tb_empresas WHERE id_empresa = @IdEmpresa LIMIT 1;",
            conn);
        cmd.Parameters.AddWithValue("@IdEmpresa", idEmpresa);

        string? uuidExistente = null;
        var onboarding = ehAdmin;

        await using (var reader = await cmd.ExecuteReaderAsync(ct))
        {
            if (await reader.ReadAsync(ct))
            {
                uuidExistente = reader.IsDBNull(0) ? null : reader.GetGuid(0).ToString("D");
                onboarding = ehAdmin || (!reader.IsDBNull(1) && reader.GetBoolean(1));
            }
        }

        if (!string.IsNullOrWhiteSpace(uuidExistente))
            return (uuidExistente, onboarding);

        var novoUuid = Guid.NewGuid().ToString("D");
        await using var cmdUpd = new MySqlCommand(@"
            UPDATE tb_empresas
            SET cd_cofre_uuid = @Uuid,
                fl_onboarding_concluido = @Onboarding
            WHERE id_empresa = @IdEmpresa;", conn);
        cmdUpd.Parameters.AddWithValue("@Uuid", novoUuid);
        cmdUpd.Parameters.AddWithValue("@Onboarding", onboarding ? 1 : 0);
        cmdUpd.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
        await cmdUpd.ExecuteNonQueryAsync(ct);

        return (novoUuid, onboarding);
    }

    private async Task SincronizarFiltrosOperacionaisAsync(
        long idEmpresa,
        string cnpjNorm,
        OnboardingEmpresaRequest req,
        CancellationToken ct)
    {
        var conn = (MySqlConnection)contextoOperacional.Database.GetDbConnection();
        if (conn.State != ConnectionState.Open)
            await conn.OpenAsync(ct);

        await using var tx = await conn.BeginTransactionAsync(ct);

        var porte = PortesValidos.Contains(req.Identificacao.Porte.Trim().ToUpperInvariant())
            ? req.Identificacao.Porte.Trim().ToUpperInvariant()
            : "EPP";

        // Verifica se outro registro operacional já usa o mesmo CNPJ antes de atualizar nr_cnpj
        await using var cmdCheckCnpj = new MySqlCommand(
            "SELECT COUNT(*) FROM tb_empresas WHERE nr_cnpj = @Cnpj AND id_empresa <> @IdEmpresa;",
            conn, tx);
        cmdCheckCnpj.Parameters.AddWithValue("@Cnpj", cnpjNorm);
        cmdCheckCnpj.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
        var cnpjConflitoOp = Convert.ToInt32(await cmdCheckCnpj.ExecuteScalarAsync(ct)) > 0;

        await using (var cmdEmp = new MySqlCommand($@"
            UPDATE tb_empresas
            SET nm_razao_social = @Razao,
                nm_fantasia = @Fantasia,
                tp_porte = @Porte,
                {(cnpjConflitoOp ? "" : "nr_cnpj = @Cnpj,")}
                fl_onboarding_concluido = 1
            WHERE id_empresa = @IdEmpresa;", conn, tx))
        {
            cmdEmp.Parameters.AddWithValue("@Razao", Truncar(req.Identificacao.RazaoSocial.Trim(), 200));
            cmdEmp.Parameters.AddWithValue("@Fantasia", (object?)Truncar(req.Identificacao.NomeFantasia?.Trim(), 200) ?? DBNull.Value);
            cmdEmp.Parameters.AddWithValue("@Porte", porte);
            if (!cnpjConflitoOp)
                cmdEmp.Parameters.AddWithValue("@Cnpj", cnpjNorm);
            cmdEmp.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
            await cmdEmp.ExecuteNonQueryAsync(ct);
        }

        // Atualiza regiões de atuação (não-sensível)
        await using (var cmdDelReg = new MySqlCommand(
            "DELETE FROM tb_empresas_regioes WHERE id_empresa = @IdEmpresa;", conn, tx))
        {
            cmdDelReg.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
            await cmdDelReg.ExecuteNonQueryAsync(ct);
        }

        var ufsParaGravar = req.Perfilamento.AtuacaoNacional
            ? UfsValidas.ToList()
            : (req.Perfilamento.UfsAtuacao ?? [])
                .Select(u => u.Trim().ToUpperInvariant())
                .Where(UfsValidas.Contains)
                .Distinct()
                .ToList();

        foreach (var uf in ufsParaGravar)
        {
            await using var cmdUf = new MySqlCommand(
                "INSERT INTO tb_empresas_regioes (id_empresa, sg_uf) VALUES (@IdEmpresa, @Uf);", conn, tx);
            cmdUf.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
            cmdUf.Parameters.AddWithValue("@Uf", uf);
            await cmdUf.ExecuteNonQueryAsync(ct);
        }

        // Grava filtro público de recomendação (sem expor CPF, endereço, margem ou capital social)
        var metadadosPublicos = new
        {
            mods = req.Perfilamento.ModalidadesPreferidas ?? [],
            neg = req.Perfilamento.PalavrasChaveNegativas ?? "",
            esf = req.Perfilamento.EsferasInteresse ?? [],
            cnaes = new[] { req.Perfilamento.CnaePrincipal }
                .Concat(req.Perfilamento.CnaesSecundarios ?? [])
                .Where(x => !string.IsNullOrWhiteSpace(x))
                .Distinct()
                .ToArray(),
            porte,
            nac = req.Perfilamento.AtuacaoNacional,
            meEpp = req.Perfilamento.BeneficioMeEpp
        };

        var modsCsv = string.Join(",", req.Perfilamento.ModalidadesPreferidas ?? []);
        var jsonCompacto = JsonSerializer.Serialize(metadadosPublicos);
        var termosPositivos = string.Join(", ",
            new[] { req.Perfilamento.PalavrasChavePositivas }
                .Concat(req.Perfilamento.SegmentosAtuacao ?? [])
                .Where(s => !string.IsNullOrWhiteSpace(s)));

        var payloadFiltro = Truncar($"{termosPositivos}||MODS:{modsCsv}||META:{jsonCompacto}", 500);

        await using (var cmdDelFiltro = new MySqlCommand(
            "DELETE FROM tb_filtros_alertas WHERE id_empresa = @IdEmpresa AND nm_filtro = 'PERFIL_PRINCIPAL';",
            conn, tx))
        {
            cmdDelFiltro.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
            await cmdDelFiltro.ExecuteNonQueryAsync(ct);
        }

        await using (var cmdInsFiltro = new MySqlCommand(@"
            INSERT INTO tb_filtros_alertas
                (id_empresa, nm_filtro, fl_usar_perfil_empresa, ds_palavras_chave, vl_minimo, vl_maximo, tp_frequencia, fl_ativo)
            VALUES
                (@IdEmpresa, 'PERFIL_PRINCIPAL', 1, @Palavras, @VlMin, @VlMax, 'DIARIA', 1);", conn, tx))
        {
            cmdInsFiltro.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
            cmdInsFiltro.Parameters.AddWithValue("@Palavras", (object?)payloadFiltro ?? DBNull.Value);
            cmdInsFiltro.Parameters.AddWithValue("@VlMin", (object?)req.Perfilamento.TicketMinimo ?? DBNull.Value);
            cmdInsFiltro.Parameters.AddWithValue("@VlMax", (object?)req.Perfilamento.TicketMaximo ?? DBNull.Value);
            await cmdInsFiltro.ExecuteNonQueryAsync(ct);
        }

        await tx.CommitAsync(ct);
    }

    private async Task<List<ResumoConsentimentoDto>> ObterConsentimentosAtivosAsync(
        string cofreUuid,
        CancellationToken ct)
    {
        var todos = await contextoCofre.Consentimentos
            .AsNoTracking()
            .Where(c => c.CofreUuid == cofreUuid)
            .OrderByDescending(c => c.DataRegistro)
            .ThenByDescending(c => c.Id)
            .ToListAsync(ct);

        return todos
            .GroupBy(c => c.Finalidade)
            .Select(g => g.First())
            .Select(c => new ResumoConsentimentoDto(
                c.Finalidade,
                c.VersaoTermo,
                c.NomeAssinante,
                c.Concedido && c.DataRevogacao == null,
                c.DataRegistro,
                c.DataRevogacao))
            .ToList();
    }

    private async Task RegistrarAuditoriaAsync(
        string cofreUuid,
        long idUsuario,
        string operacao,
        string detalhe,
        string? ipOrigem,
        string? userAgent,
        CancellationToken ct)
    {
        var (_, ipHmac) = criptografia.ProtegerIpOrigem(ipOrigem);
        contextoCofre.Auditorias.Add(new CofreAuditoria
        {
            CofreUuid = cofreUuid,
            IdUsuarioAtor = idUsuario,
            Operacao = operacao,
            Detalhe = Truncar(detalhe, 300),
            HashIpOrigem = ipHmac,
            UserAgent = Truncar(userAgent, 255),
            DataOcorrencia = DateTime.UtcNow
        });
        await contextoCofre.SaveChangesAsync(ct);
    }

    private static string? Truncar(string? texto, int max) =>
        string.IsNullOrEmpty(texto) ? texto : (texto.Length <= max ? texto : texto[..max]);
}
