using System.Text.Json;
using MySqlConnector;

namespace licithub_api_empresas.Services;

public class EditalRepository
{
    private static readonly HashSet<string> UfsValidas = new(StringComparer.OrdinalIgnoreCase)
    {
        "AC", "AL", "AP", "AM", "BA", "CE", "DF", "ES", "GO", "MA", "MT", "MS", "MG",
        "PA", "PB", "PR", "PE", "PI", "RJ", "RN", "RS", "RO", "RR", "SC", "SP", "SE", "TO"
    };

    private static readonly HashSet<string> StatusAcompanhamentoValidos = new(StringComparer.OrdinalIgnoreCase)
    {
        "INTERESSE", "ANALISANDO", "PROPOSTA_EM_PREPARO", "PARTICIPANDO", "GANHOU", "PERDEU", "DESCARTADO"
    };

    private static string NormalizarStatusAcompanhamento(string statusRaw)
    {
        var s = (statusRaw ?? string.Empty).Trim().ToUpperInvariant();
        return s switch
        {
            "INTERESSE" => "INTERESSE",
            "EM_ANALISE" or "ANALISANDO" => "ANALISANDO",
            "EMPACADA" or "PROPOSTA_EM_PREPARO" => "PROPOSTA_EM_PREPARO",
            "PROPOSTA_ENVIADA" or "PARTICIPANDO" => "PARTICIPANDO",
            "GANHA" or "GANHOU" => "GANHOU",
            "PERDIDA" or "PERDEU" => "PERDEU",
            "DESCARTADO" => "DESCARTADO",
            _ => s
        };
    }

    private readonly string _connectionString;

    public EditalRepository(IConfiguration configuration)
    {
        var connectionString = configuration.GetConnectionString("DefaultConnection");
        if (string.IsNullOrWhiteSpace(connectionString))
            throw new InvalidOperationException("ConnectionStrings:DefaultConnection não configurada.");

        _connectionString = connectionString;
    }

    public async Task<long> IniciarExecucaoSyncAsync(CancellationToken ct)
    {
        using var conn = new MySqlConnection(_connectionString);
        await conn.OpenAsync(ct);

        using var cmd = new MySqlCommand(@"
            INSERT INTO tb_execucoes_sincronizacao (dh_inicio, st_execucao, dh_janela_inicio, dh_janela_fim)
            VALUES (UTC_TIMESTAMP(), 'EXECUTANDO', DATE_SUB(UTC_TIMESTAMP(), INTERVAL 7 DAY), DATE_ADD(UTC_TIMESTAMP(), INTERVAL 30 DAY));
            SELECT LAST_INSERT_ID();", conn);

        return Convert.ToInt64(await cmd.ExecuteScalarAsync(ct));
    }

    public async Task FinalizarExecucaoSyncAsync(
        long idExecucao, string status, int lidos, int gravados, string? erro, CancellationToken ct)
    {
        using var conn = new MySqlConnection(_connectionString);
        await conn.OpenAsync(ct);

        using var cmd = new MySqlCommand(@"
            UPDATE tb_execucoes_sincronizacao
            SET dh_fim = UTC_TIMESTAMP(),
                st_execucao = @Status,
                qt_registros_lidos = @Lidos,
                qt_registros_novos = @Gravados,
                ds_erro = @Erro
            WHERE id_execucao_sincronizacao = @Id;", conn);

        cmd.Parameters.AddWithValue("@Status", status);
        cmd.Parameters.AddWithValue("@Lidos", lidos);
        cmd.Parameters.AddWithValue("@Gravados", gravados);
        cmd.Parameters.AddWithValue("@Erro", (object?)erro ?? DBNull.Value);
        cmd.Parameters.AddWithValue("@Id", idExecucao);
        await cmd.ExecuteNonQueryAsync(ct);
    }

    public async Task<ResultadoGravacao> SalvarEditaisAsync(List<ContratacaoPncp> contratacoes, CancellationToken cancellationToken)
    {
        var gravados = 0;
        var descartados = 0;

        using var conexao = new MySqlConnection(_connectionString);
        await conexao.OpenAsync(cancellationToken);

        var orgaosPorCnpj = new Dictionary<string, long>();

        foreach (var contratacao in contratacoes)
        {
            var dados = contratacao.Dados;
            var cnpjOrgao = SomenteAlfanumericos(dados.Orgao?.Cnpj);

            if (string.IsNullOrWhiteSpace(dados.NumeroControlePncp)
                || string.IsNullOrWhiteSpace(dados.Objeto)
                || dados.ModalidadeId is null
                || string.IsNullOrWhiteSpace(dados.ModalidadeNome)
                || string.IsNullOrWhiteSpace(dados.SituacaoNome)
                || string.IsNullOrWhiteSpace(dados.Orgao?.RazaoSocial)
                || cnpjOrgao.Length != 14)
            {
                descartados++;
                continue;
            }

            try
            {
                if (!orgaosPorCnpj.TryGetValue(cnpjOrgao, out var idOrgao))
                {
                    idOrgao = await GarantirOrgaoAsync(
                        conexao, cnpjOrgao, Truncar(dados.Orgao!.RazaoSocial!, 255)!, dados.Orgao!.EsferaId, cancellationToken);
                    orgaosPorCnpj[cnpjOrgao] = idOrgao;
                }

                var dhPub = PncpService.HorarioBrasiliaParaUtc(dados.DataPublicacao);
                var dhInicio = PncpService.HorarioBrasiliaParaUtc(dados.DataAberturaProposta);
                var dhFim = PncpService.HorarioBrasiliaParaUtc(dados.DataEncerramentoProposta);

                if (dhInicio.HasValue && dhFim.HasValue && dhFim.Value < dhInicio.Value)
                {
                    dhInicio = null;
                }

                const string sql = @"
                    INSERT INTO tb_licitacoes
                        (nr_controle_pncp, id_orgao, nr_edital, cd_modalidade, nm_modalidade, nm_modo_disputa,
                         st_situacao, ds_objeto, vl_estimado, sg_uf, nm_municipio, dh_publicacao,
                         dh_inicio_propostas, dh_fim_propostas, ds_link_origem, js_payload, dh_sincronizacao)
                    VALUES
                        (@NrControlePncp, @IdOrgao, @NrEdital, @CdModalidade, @NmModalidade, @NmModoDisputa,
                         @StSituacao, @DsObjeto, @VlEstimado, @SgUf, @NmMunicipio, @DhPublicacao,
                         @DhInicioPropostas, @DhFimPropostas, @DsLinkOrigem, @JsPayload, @DhSincronizacao)
                    ON DUPLICATE KEY UPDATE
                        id_orgao = VALUES(id_orgao),
                        nr_edital = VALUES(nr_edital),
                        cd_modalidade = VALUES(cd_modalidade),
                        nm_modalidade = VALUES(nm_modalidade),
                        nm_modo_disputa = VALUES(nm_modo_disputa),
                        st_situacao = VALUES(st_situacao),
                        ds_objeto = VALUES(ds_objeto),
                        vl_estimado = VALUES(vl_estimado),
                        sg_uf = VALUES(sg_uf),
                        nm_municipio = VALUES(nm_municipio),
                        dh_publicacao = VALUES(dh_publicacao),
                        dh_inicio_propostas = VALUES(dh_inicio_propostas),
                        dh_fim_propostas = VALUES(dh_fim_propostas),
                        ds_link_origem = VALUES(ds_link_origem),
                        js_payload = VALUES(js_payload),
                        dh_sincronizacao = VALUES(dh_sincronizacao);";

                using var comando = new MySqlCommand(sql, conexao);
                comando.Parameters.AddWithValue("@NrControlePncp", Truncar(dados.NumeroControlePncp, 60));
                comando.Parameters.AddWithValue("@IdOrgao", idOrgao);
                comando.Parameters.AddWithValue("@NrEdital", (object?)Truncar(dados.NumeroEdital, 80) ?? DBNull.Value);
                comando.Parameters.AddWithValue("@CdModalidade", dados.ModalidadeId!.Value);
                comando.Parameters.AddWithValue("@NmModalidade", Truncar(dados.ModalidadeNome, 80));
                comando.Parameters.AddWithValue("@NmModoDisputa", (object?)Truncar(dados.ModoDisputaNome, 40) ?? DBNull.Value);
                comando.Parameters.AddWithValue("@StSituacao", Truncar(dados.SituacaoNome, 40));
                comando.Parameters.AddWithValue("@DsObjeto", dados.Objeto);
                comando.Parameters.AddWithValue("@VlEstimado", (object?)dados.ValorEstimado ?? DBNull.Value);
                comando.Parameters.AddWithValue("@SgUf", (object?)NormalizarUf(dados.Unidade?.UfSigla) ?? DBNull.Value);
                comando.Parameters.AddWithValue("@NmMunicipio", (object?)Truncar(dados.Unidade?.MunicipioNome, 100) ?? DBNull.Value);
                comando.Parameters.AddWithValue("@DhPublicacao", (object?)dhPub ?? DBNull.Value);
                comando.Parameters.AddWithValue("@DhInicioPropostas", (object?)dhInicio ?? DBNull.Value);
                comando.Parameters.AddWithValue("@DhFimPropostas", (object?)dhFim ?? DBNull.Value);
                comando.Parameters.AddWithValue("@DsLinkOrigem", (object?)Truncar(dados.LinkOrigem, 500) ?? DBNull.Value);
                comando.Parameters.AddWithValue("@JsPayload", contratacao.PayloadBruto);
                comando.Parameters.AddWithValue("@DhSincronizacao", DateTime.UtcNow);

                await comando.ExecuteNonQueryAsync(cancellationToken);
                gravados++;
            }
            catch
            {
                descartados++;
            }
        }

        return new ResultadoGravacao(gravados, descartados);
    }

    public async Task<DashboardCompletoDto> ObterDashboardCompletoAsync(long? idEmpresa)
    {
        using var conexao = new MySqlConnection(_connectionString);
        await conexao.OpenAsync();

        using var cmdAtivas = new MySqlCommand(
            @"SELECT COUNT(*) FROM tb_licitacoes
              WHERE dh_fim_propostas IS NULL OR dh_fim_propostas >= UTC_TIMESTAMP()", conexao);
        var ativas = Convert.ToInt32(await cmdAtivas.ExecuteScalarAsync());

        decimal totalGanho = 0;
        if (idEmpresa.HasValue && idEmpresa.Value > 0)
        {
            using var cmdGanhas = new MySqlCommand(
                @"SELECT COALESCE(SUM(l.vl_estimado), 0)
                  FROM tb_acompanhamentos a
                  INNER JOIN tb_licitacoes l ON l.id_licitacao = a.id_licitacao
                  WHERE a.id_empresa = @IdEmpresa AND a.st_acompanhamento = 'GANHOU'", conexao);
            cmdGanhas.Parameters.AddWithValue("@IdEmpresa", idEmpresa.Value);
            totalGanho = Convert.ToDecimal(await cmdGanhas.ExecuteScalarAsync());
        }

        using var cmdUltimo = new MySqlCommand(
            @"SELECT o.nm_razao_social FROM tb_licitacoes l
              INNER JOIN tb_orgaos o ON o.id_orgao = l.id_orgao
              ORDER BY l.dh_publicacao IS NULL, l.dh_publicacao DESC, l.id_licitacao DESC LIMIT 1", conexao);
        var ultimoOrgao = (await cmdUltimo.ExecuteScalarAsync())?.ToString() ?? string.Empty;

        // Volume por UF (top 7 estados com mais editais reais no banco)
        var volumePorUf = new List<PontoGraficoDto>();
        using (var cmdGrafico = new MySqlCommand(
            @"SELECT COALESCE(sg_uf, 'BR') AS label, COUNT(*) AS qtd
              FROM tb_licitacoes
              GROUP BY COALESCE(sg_uf, 'BR')
              ORDER BY qtd DESC LIMIT 7", conexao))
        using (var reader = await cmdGrafico.ExecuteReaderAsync())
        {
            while (await reader.ReadAsync())
            {
                volumePorUf.Add(new PontoGraficoDto(
                    reader.GetString("label"),
                    reader.GetInt32("qtd")));
            }
        }

        // Últimas 5 oportunidades reais gravadas no banco
        var recentes = new List<LicitacaoResumoDto>();
        using (var cmdRecentes = new MySqlCommand(
            @"SELECT l.id_licitacao, l.nr_controle_pncp, l.nr_edital, l.nm_modalidade, l.st_situacao,
                     l.ds_objeto, l.vl_estimado, l.sg_uf, l.nm_municipio, l.dh_fim_propostas, l.ds_link_origem,
                     o.nm_razao_social, o.nr_cnpj
              FROM tb_licitacoes l
              INNER JOIN tb_orgaos o ON o.id_orgao = l.id_orgao
              ORDER BY l.dh_publicacao IS NULL, l.dh_publicacao DESC, l.id_licitacao DESC
              LIMIT 5", conexao))
        using (var reader = await cmdRecentes.ExecuteReaderAsync())
        {
            while (await reader.ReadAsync())
            {
                recentes.Add(LerLicitacaoResumo(reader));
            }
        }

        var alerta = string.IsNullOrEmpty(ultimoOrgao)
            ? "Nenhuma licitação encontrada no banco. Clique em 'Sincronizar PNCP' para importar editais reais."
            : $"Publicação mais recente importada do PNCP: {ultimoOrgao}";

        return new DashboardCompletoDto(ativas, totalGanho, alerta, volumePorUf, recentes);
    }

    public async Task<ResultadoBuscaLicitacoesDto> BuscarLicitacoesAsync(
        string? termo,
        string? uf,
        decimal? valorMinimo,
        decimal? valorMaximo = null,
        string? modalidade = null,
        string? situacao = null,
        string? municipio = null,
        bool? apenasAbertas = null,
        string? ordenarPor = null,
        int pagina = 1,
        int tamanhoPagina = 20)
    {
        pagina = Math.Max(1, pagina);
        tamanhoPagina = Math.Clamp(tamanhoPagina, 5, 100);
        var offset = (pagina - 1) * tamanhoPagina;

        using var conexao = new MySqlConnection(_connectionString);
        await conexao.OpenAsync();

        var filtros = new List<string>();
        var parametros = new List<MySqlParameter>();

        if (!string.IsNullOrWhiteSpace(termo))
        {
            var limpo = termo.Trim();
            var tokensFt = limpo
                .Split(' ', StringSplitOptions.RemoveEmptyEntries)
                .Select(SomenteAlfanumericos)
                .Where(t => t.Length >= 3)
                .Select(t => $"+{t}*")
                .ToList();

            if (tokensFt.Count > 0)
            {
                filtros.Add("(MATCH(l.ds_objeto) AGAINST (@TermoFt IN BOOLEAN MODE) OR o.nm_razao_social LIKE @Termo OR l.nm_municipio LIKE @Termo OR l.nr_edital LIKE @Termo)");
                parametros.Add(new MySqlParameter("@TermoFt", string.Join(" ", tokensFt)));
                parametros.Add(new MySqlParameter("@Termo", $"%{limpo}%"));
            }
            else
            {
                filtros.Add("(l.ds_objeto LIKE @Termo OR o.nm_razao_social LIKE @Termo OR l.nm_municipio LIKE @Termo)");
                parametros.Add(new MySqlParameter("@Termo", $"%{limpo}%"));
            }
        }

        if (!string.IsNullOrWhiteSpace(uf) && UfsValidas.Contains(uf.Trim()))
        {
            filtros.Add("l.sg_uf = @Uf");
            parametros.Add(new MySqlParameter("@Uf", uf.Trim().ToUpperInvariant()));
        }

        if (valorMinimo.HasValue && valorMinimo.Value > 0)
        {
            filtros.Add("l.vl_estimado >= @ValorMin");
            parametros.Add(new MySqlParameter("@ValorMin", valorMinimo.Value));
        }

        if (valorMaximo.HasValue && valorMaximo.Value > 0)
        {
            filtros.Add("l.vl_estimado IS NOT NULL AND l.vl_estimado <= @ValorMax");
            parametros.Add(new MySqlParameter("@ValorMax", valorMaximo.Value));
        }

        if (!string.IsNullOrWhiteSpace(modalidade))
        {
            filtros.Add("l.nm_modalidade LIKE @Modalidade");
            parametros.Add(new MySqlParameter("@Modalidade", $"%{modalidade.Trim()}%"));
        }

        if (!string.IsNullOrWhiteSpace(situacao))
        {
            filtros.Add("l.st_situacao LIKE @Situacao");
            parametros.Add(new MySqlParameter("@Situacao", $"%{situacao.Trim()}%"));
        }

        if (!string.IsNullOrWhiteSpace(municipio))
        {
            filtros.Add("l.nm_municipio LIKE @Municipio");
            parametros.Add(new MySqlParameter("@Municipio", $"%{municipio.Trim()}%"));
        }

        if (apenasAbertas == true)
        {
            filtros.Add("(l.dh_fim_propostas IS NULL OR l.dh_fim_propostas >= UTC_TIMESTAMP())");
        }

        var orderBy = (ordenarPor ?? string.Empty).Trim().ToLowerInvariant() switch
        {
            "prazo_proximo" => "l.dh_fim_propostas IS NULL, l.dh_fim_propostas ASC, l.id_licitacao DESC",
            "maior_valor" => "l.vl_estimado IS NULL, l.vl_estimado DESC, l.id_licitacao DESC",
            "menor_valor" => "l.vl_estimado IS NULL, l.vl_estimado ASC, l.id_licitacao DESC",
            _ => "l.dh_publicacao IS NULL, l.dh_publicacao DESC, l.id_licitacao DESC"
        };

        var where = filtros.Count > 0 ? "WHERE " + string.Join(" AND ", filtros) : "";

        using var cmdCount = new MySqlCommand(
            $"SELECT COUNT(*) FROM tb_licitacoes l INNER JOIN tb_orgaos o ON o.id_orgao = l.id_orgao {where}", conexao);
        foreach (var p in parametros) cmdCount.Parameters.Add(new MySqlParameter(p.ParameterName, p.Value));
        var total = Convert.ToInt32(await cmdCount.ExecuteScalarAsync());

        var itens = new List<LicitacaoResumoDto>();
        using var cmdLista = new MySqlCommand($@"
            SELECT l.id_licitacao, l.nr_controle_pncp, l.nr_edital, l.nm_modalidade, l.st_situacao,
                   l.ds_objeto, l.vl_estimado, l.sg_uf, l.nm_municipio, l.dh_fim_propostas, l.ds_link_origem,
                   o.nm_razao_social, o.nr_cnpj
            FROM tb_licitacoes l
            INNER JOIN tb_orgaos o ON o.id_orgao = l.id_orgao
            {where}
            ORDER BY {orderBy}
            LIMIT @Limit OFFSET @Offset", conexao);

        foreach (var p in parametros) cmdLista.Parameters.Add(new MySqlParameter(p.ParameterName, p.Value));
        cmdLista.Parameters.AddWithValue("@Limit", tamanhoPagina);
        cmdLista.Parameters.AddWithValue("@Offset", offset);

        using var reader = await cmdLista.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            itens.Add(LerLicitacaoResumo(reader));
        }

        return new ResultadoBuscaLicitacoesDto(total, pagina, tamanhoPagina, itens);
    }

    public async Task<LicitacaoDetalheDto?> ObterLicitacaoDetalheAsync(
        long idLicitacao, PncpService pncpService, CancellationToken ct)
    {
        using var conexao = new MySqlConnection(_connectionString);
        await conexao.OpenAsync(ct);

        LicitacaoResumoDto? resumo = null;
        using (var cmd = new MySqlCommand(@"
            SELECT l.id_licitacao, l.nr_controle_pncp, l.nr_edital, l.nm_modalidade, l.st_situacao,
                   l.ds_objeto, l.vl_estimado, l.sg_uf, l.nm_municipio, l.dh_fim_propostas, l.ds_link_origem,
                   o.nm_razao_social, o.nr_cnpj
            FROM tb_licitacoes l
            INNER JOIN tb_orgaos o ON o.id_orgao = l.id_orgao
            WHERE l.id_licitacao = @Id", conexao))
        {
            cmd.Parameters.AddWithValue("@Id", idLicitacao);
            using var reader = await cmd.ExecuteReaderAsync(ct);
            if (await reader.ReadAsync(ct))
                resumo = LerLicitacaoResumo(reader);
        }

        if (resumo is null)
            return null;

        var itens = await LerItensBancoAsync(conexao, idLicitacao, ct);
        if (itens.Count == 0)
        {
            var itensPncp = await pncpService.ObterItensContratacaoAsync(resumo.NumeroControlePncp, ct);
            if (itensPncp.Count > 0)
            {
                await SalvarItensLicitacaoAsync(conexao, idLicitacao, itensPncp, ct);
                itens = await LerItensBancoAsync(conexao, idLicitacao, ct);
            }
        }

        return new LicitacaoDetalheDto(resumo, itens);
    }

    public async Task<List<AcompanhamentoItemDto>> ListarAcompanhamentosAsync(long idEmpresa)
    {
        using var conexao = new MySqlConnection(_connectionString);
        await conexao.OpenAsync();

        var lista = new List<AcompanhamentoItemDto>();
        using var cmd = new MySqlCommand(@"
            SELECT a.id_acompanhamento, a.id_licitacao, a.st_acompanhamento, a.ds_anotacoes,
                   l.nr_controle_pncp, l.nr_edital, l.nm_modalidade, l.ds_objeto, l.vl_estimado, l.sg_uf, l.dh_fim_propostas,
                   o.nm_razao_social
            FROM tb_acompanhamentos a
            INNER JOIN tb_licitacoes l ON l.id_licitacao = a.id_licitacao
            INNER JOIN tb_orgaos o ON o.id_orgao = l.id_orgao
            WHERE a.id_empresa = @IdEmpresa
            ORDER BY a.dh_atualizacao DESC", conexao);

        cmd.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
        using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            lista.Add(new AcompanhamentoItemDto(
                reader.GetInt64("id_acompanhamento"),
                reader.GetInt64("id_licitacao"),
                reader.GetString("st_acompanhamento"),
                reader.IsDBNull(reader.GetOrdinal("ds_anotacoes")) ? null : reader.GetString("ds_anotacoes"),
                reader.GetString("nr_controle_pncp"),
                reader.IsDBNull(reader.GetOrdinal("nr_edital")) ? "S/N" : reader.GetString("nr_edital"),
                reader.GetString("nm_modalidade"),
                reader.GetString("nm_razao_social"),
                reader.GetString("ds_objeto"),
                reader.IsDBNull(reader.GetOrdinal("vl_estimado")) ? 0m : reader.GetDecimal("vl_estimado"),
                reader.IsDBNull(reader.GetOrdinal("sg_uf")) ? "" : reader.GetString("sg_uf"),
                reader.IsDBNull(reader.GetOrdinal("dh_fim_propostas")) ? null : reader.GetDateTime("dh_fim_propostas")
            ));
        }

        return lista;
    }

    public async Task<long> AdicionarAcompanhamentoAsync(long idEmpresa, long idUsuario, long idLicitacao, string? anotacoes)
    {
        using var conexao = new MySqlConnection(_connectionString);
        await conexao.OpenAsync();
        using var tx = await conexao.BeginTransactionAsync();

        using var cmd = new MySqlCommand(@"
            INSERT INTO tb_acompanhamentos (id_empresa, id_licitacao, id_usuario_criacao, st_acompanhamento, ds_anotacoes)
            VALUES (@IdEmpresa, @IdLicitacao, @IdUsuario, 'INTERESSE', @Anotacoes)
            ON DUPLICATE KEY UPDATE dh_atualizacao = CURRENT_TIMESTAMP;
            SELECT id_acompanhamento FROM tb_acompanhamentos WHERE id_empresa = @IdEmpresa AND id_licitacao = @IdLicitacao;", conexao, tx);

        cmd.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
        cmd.Parameters.AddWithValue("@IdLicitacao", idLicitacao);
        cmd.Parameters.AddWithValue("@IdUsuario", idUsuario);
        cmd.Parameters.AddWithValue("@Anotacoes", (object?)anotacoes ?? DBNull.Value);

        var idAcomp = Convert.ToInt64(await cmd.ExecuteScalarAsync());

        using var cmdEv = new MySqlCommand(@"
            INSERT INTO tb_acompanhamentos_eventos (id_acompanhamento, id_usuario, st_anterior, st_novo, ds_observacao)
            VALUES (@IdAcomp, @IdUsuario, NULL, 'INTERESSE', 'Licitação adicionada ao funil');", conexao, tx);
        cmdEv.Parameters.AddWithValue("@IdAcomp", idAcomp);
        cmdEv.Parameters.AddWithValue("@IdUsuario", idUsuario);
        await cmdEv.ExecuteNonQueryAsync();

        await tx.CommitAsync();
        return idAcomp;
    }

    public async Task<bool> AtualizarStatusAcompanhamentoAsync(
        long idEmpresa, long idUsuario, long idAcompanhamento, string novoStatus, string? observacao)
    {
        var statusNorm = NormalizarStatusAcompanhamento(novoStatus);
        if (!StatusAcompanhamentoValidos.Contains(statusNorm))
            throw new ArgumentException($"Status inválido: {novoStatus}");

        using var conexao = new MySqlConnection(_connectionString);
        await conexao.OpenAsync();
        using var tx = await conexao.BeginTransactionAsync();

        using var cmdAtual = new MySqlCommand(
            "SELECT st_acompanhamento FROM tb_acompanhamentos WHERE id_acompanhamento = @Id AND id_empresa = @IdEmpresa",
            conexao, tx);
        cmdAtual.Parameters.AddWithValue("@Id", idAcompanhamento);
        cmdAtual.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
        var statusAnterior = (await cmdAtual.ExecuteScalarAsync())?.ToString();

        if (statusAnterior is null)
            return false;

        using var cmdUpd = new MySqlCommand(@"
            UPDATE tb_acompanhamentos
            SET st_acompanhamento = @NovoStatus,
                ds_anotacoes = COALESCE(@Obs, ds_anotacoes)
            WHERE id_acompanhamento = @Id AND id_empresa = @IdEmpresa", conexao, tx);
        cmdUpd.Parameters.AddWithValue("@NovoStatus", statusNorm);
        cmdUpd.Parameters.AddWithValue("@Obs", (object?)observacao ?? DBNull.Value);
        cmdUpd.Parameters.AddWithValue("@Id", idAcompanhamento);
        cmdUpd.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
        await cmdUpd.ExecuteNonQueryAsync();

        using var cmdEv = new MySqlCommand(@"
            INSERT INTO tb_acompanhamentos_eventos (id_acompanhamento, id_usuario, st_anterior, st_novo, ds_observacao)
            VALUES (@Id, @IdUsuario, @Anterior, @Novo, @Obs)", conexao, tx);
        cmdEv.Parameters.AddWithValue("@Id", idAcompanhamento);
        cmdEv.Parameters.AddWithValue("@IdUsuario", idUsuario);
        cmdEv.Parameters.AddWithValue("@Anterior", statusAnterior);
        cmdEv.Parameters.AddWithValue("@Novo", statusNorm);
        cmdEv.Parameters.AddWithValue("@Obs", (object?)Truncar(observacao, 500) ?? DBNull.Value);
        await cmdEv.ExecuteNonQueryAsync();

        await tx.CommitAsync();
        return true;
    }

    public async Task<bool> ExcluirAcompanhamentoAsync(long idEmpresa, long idAcompanhamento)
    {
        using var conexao = new MySqlConnection(_connectionString);
        await conexao.OpenAsync();
        using var tx = await conexao.BeginTransactionAsync();

        using var cmdVerifica = new MySqlCommand(
            "SELECT COUNT(*) FROM tb_acompanhamentos WHERE id_acompanhamento = @Id AND id_empresa = @IdEmpresa",
            conexao, tx);
        cmdVerifica.Parameters.AddWithValue("@Id", idAcompanhamento);
        cmdVerifica.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
        var existe = Convert.ToInt32(await cmdVerifica.ExecuteScalarAsync()) > 0;
        if (!existe)
            return false;

        using var cmdEv = new MySqlCommand(
            "DELETE FROM tb_acompanhamentos_eventos WHERE id_acompanhamento = @Id",
            conexao, tx);
        cmdEv.Parameters.AddWithValue("@Id", idAcompanhamento);
        await cmdEv.ExecuteNonQueryAsync();

        using var cmdDel = new MySqlCommand(
            "DELETE FROM tb_acompanhamentos WHERE id_acompanhamento = @Id AND id_empresa = @IdEmpresa",
            conexao, tx);
        cmdDel.Parameters.AddWithValue("@Id", idAcompanhamento);
        cmdDel.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
        await cmdDel.ExecuteNonQueryAsync();

        await tx.CommitAsync();
        return true;
    }

    public async Task GarantirTabelaDocumentosAsync()
    {
        using var conexao = new MySqlConnection(_connectionString);
        await conexao.OpenAsync();
        using var cmd = new MySqlCommand(@"
            CREATE TABLE IF NOT EXISTS tb_documentos_empresa (
                id_documento BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
                id_empresa BIGINT NOT NULL,
                id_usuario_upload BIGINT NULL,
                nm_titulo VARCHAR(200) NOT NULL,
                nm_arquivo VARCHAR(255) NOT NULL,
                ds_extensao VARCHAR(20) NOT NULL DEFAULT 'pdf',
                nr_tamanho_bytes INT NOT NULL DEFAULT 0,
                dt_validade DATE NULL,
                dh_envio DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
                ds_conteudo_base64 LONGTEXT NOT NULL,
                INDEX idx_docs_empresa (id_empresa),
                INDEX idx_docs_validade (id_empresa, dt_validade),
                CONSTRAINT fk_documentos_empresa_empresas FOREIGN KEY (id_empresa) REFERENCES tb_empresas (id_empresa),
                CONSTRAINT fk_documentos_empresa_usuarios FOREIGN KEY (id_usuario_upload) REFERENCES tb_usuarios (id_usuario)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;", conexao);
        await cmd.ExecuteNonQueryAsync();
    }

    public async Task<List<DocumentoEmpresaDto>> ListarDocumentosEmpresaAsync(long idEmpresa)
    {
        using var conexao = new MySqlConnection(_connectionString);
        await conexao.OpenAsync();

        var lista = new List<DocumentoEmpresaDto>();
        using var cmd = new MySqlCommand(@"
            SELECT id_documento, nm_titulo, nm_arquivo, ds_extensao, nr_tamanho_bytes, dh_envio, dt_validade, ds_conteudo_base64
            FROM tb_documentos_empresa
            WHERE id_empresa = @IdEmpresa
            ORDER BY dh_envio DESC, id_documento DESC", conexao);
        cmd.Parameters.AddWithValue("@IdEmpresa", idEmpresa);

        using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            lista.Add(new DocumentoEmpresaDto(
                reader.GetInt64("id_documento").ToString(),
                reader.GetString("nm_titulo"),
                reader.GetString("nm_arquivo"),
                reader.GetString("ds_extensao"),
                reader.GetInt32("nr_tamanho_bytes"),
                reader.GetDateTime("dh_envio"),
                reader.IsDBNull(reader.GetOrdinal("dt_validade")) ? null : reader.GetDateTime("dt_validade"),
                reader.GetString("ds_conteudo_base64")
            ));
        }

        return lista;
    }

    public async Task<DocumentoEmpresaDto> SalvarDocumentoEmpresaAsync(
        long idEmpresa, long idUsuario, string titulo, string nomeArquivo, string extensao, int tamanhoBytes, DateTime? dataValidade, string conteudoBase64)
    {
        using var conexao = new MySqlConnection(_connectionString);
        await conexao.OpenAsync();

        var agora = DateTime.UtcNow;
        using var cmd = new MySqlCommand(@"
            INSERT INTO tb_documentos_empresa
                (id_empresa, id_usuario_upload, nm_titulo, nm_arquivo, ds_extensao, nr_tamanho_bytes, dt_validade, dh_envio, ds_conteudo_base64)
            VALUES
                (@IdEmpresa, @IdUsuario, @Titulo, @Arquivo, @Extensao, @Tamanho, @Validade, @Envio, @Base64);
            SELECT LAST_INSERT_ID();", conexao);

        cmd.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
        cmd.Parameters.AddWithValue("@IdUsuario", idUsuario > 0 ? idUsuario : DBNull.Value);
        cmd.Parameters.AddWithValue("@Titulo", Truncar(titulo, 200) ?? "Documento");
        cmd.Parameters.AddWithValue("@Arquivo", Truncar(nomeArquivo, 255) ?? "arquivo.pdf");
        cmd.Parameters.AddWithValue("@Extensao", Truncar(extensao, 20) ?? "pdf");
        cmd.Parameters.AddWithValue("@Tamanho", Math.Max(0, tamanhoBytes));
        cmd.Parameters.AddWithValue("@Validade", (object?)dataValidade?.Date ?? DBNull.Value);
        cmd.Parameters.AddWithValue("@Envio", agora);
        cmd.Parameters.AddWithValue("@Base64", conteudoBase64 ?? string.Empty);

        var novoId = Convert.ToInt64(await cmd.ExecuteScalarAsync());
        return new DocumentoEmpresaDto(
            novoId.ToString(),
            titulo,
            nomeArquivo,
            extensao,
            tamanhoBytes,
            agora,
            dataValidade,
            conteudoBase64 ?? string.Empty);
    }

    public async Task<bool> ExcluirDocumentoEmpresaAsync(long idEmpresa, long idDocumento)
    {
        using var conexao = new MySqlConnection(_connectionString);
        await conexao.OpenAsync();

        using var cmd = new MySqlCommand(
            "DELETE FROM tb_documentos_empresa WHERE id_documento = @Id AND id_empresa = @IdEmpresa",
            conexao);
        cmd.Parameters.AddWithValue("@Id", idDocumento);
        cmd.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
        return await cmd.ExecuteNonQueryAsync() > 0;
    }

    public async Task<PerfilLicitacoesDto?> ObterPerfilEmpresaAsync(long idEmpresa)
    {
        using var conexao = new MySqlConnection(_connectionString);
        await conexao.OpenAsync();

        var ufs = new List<string>();
        using (var cmdUfs = new MySqlCommand(
            "SELECT sg_uf FROM tb_empresas_regioes WHERE id_empresa = @IdEmpresa ORDER BY sg_uf", conexao))
        {
            cmdUfs.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
            using var r = await cmdUfs.ExecuteReaderAsync();
            while (await r.ReadAsync())
                ufs.Add(r.GetString("sg_uf"));
        }

        string palavras = "Tecnologia da Informação, Software, Cloud";
        string faixa = "ACIMA_100K";
        var modalidades = new List<string> { "Pregão", "Dispensa" };
        string? palavrasNegativas = null;
        List<string>? esferas = null;
        List<string>? cnaes = null;
        string? porte = null;
        decimal? vlMin = null;
        decimal? vlMax = null;
        bool atuacaoNacional = ufs.Count >= 27;
        bool beneficioMeEpp = true;
        bool temFiltroSalvo = false;

        using (var cmdFiltro = new MySqlCommand(@"
            SELECT ds_palavras_chave, vl_minimo, vl_maximo
            FROM tb_filtros_alertas
            WHERE id_empresa = @IdEmpresa AND nm_filtro = 'PERFIL_PRINCIPAL'
            ORDER BY id_filtro_alerta DESC LIMIT 1", conexao))
        {
            cmdFiltro.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
            using var r = await cmdFiltro.ExecuteReaderAsync();
            if (await r.ReadAsync())
            {
                temFiltroSalvo = true;
                var raw = r.IsDBNull(0) ? "" : r.GetString(0);
                var partesMeta = raw.Split("||META:", 2);
                var baseSemMeta = partesMeta[0];

                var partesMods = baseSemMeta.Split("||MODS:", 2);
                palavras = partesMods[0];
                if (partesMods.Length > 1 && !string.IsNullOrWhiteSpace(partesMods[1]))
                {
                    modalidades = partesMods[1]
                        .Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
                        .ToList();
                }

                if (partesMeta.Length > 1 && !string.IsNullOrWhiteSpace(partesMeta[1]))
                {
                    try
                    {
                        using var docMeta = JsonDocument.Parse(partesMeta[1]);
                        var root = docMeta.RootElement;
                        if (root.TryGetProperty("neg", out var pNeg))
                            palavrasNegativas = pNeg.GetString();
                        if (root.TryGetProperty("porte", out var pPorte))
                            porte = pPorte.GetString();
                        if (root.TryGetProperty("nac", out var pNac) && pNac.ValueKind is JsonValueKind.True or JsonValueKind.False)
                            atuacaoNacional = pNac.GetBoolean();
                        if (root.TryGetProperty("meEpp", out var pMe) && pMe.ValueKind is JsonValueKind.True or JsonValueKind.False)
                            beneficioMeEpp = pMe.GetBoolean();
                        if (root.TryGetProperty("esf", out var pEsf) && pEsf.ValueKind == JsonValueKind.Array)
                            esferas = pEsf.EnumerateArray().Select(x => x.GetString() ?? "").Where(x => x.Length > 0).ToList();
                        if (root.TryGetProperty("cnaes", out var pCnaes) && pCnaes.ValueKind == JsonValueKind.Array)
                            cnaes = pCnaes.EnumerateArray().Select(x => x.GetString() ?? "").Where(x => x.Length > 0).ToList();
                    }
                    catch
                    {
                        // Caso truncado ou legado, ignora metadados estendidos com segurança
                    }
                }

                vlMin = r.IsDBNull(1) ? null : r.GetDecimal(1);
                vlMax = r.IsDBNull(2) ? null : r.GetDecimal(2);
                faixa = (vlMin, vlMax) switch
                {
                    (>= 500000m, _) => "ACIMA_500K",
                    (>= 100000m, _) => "ACIMA_100K",
                    (_, <= 100000m) when vlMax.HasValue => "ATE_100K",
                    _ => "QUALQUER"
                };
            }
        }

        if (!temFiltroSalvo && ufs.Count == 0)
            return null;

        return new PerfilLicitacoesDto(
            ufs.Count > 0 ? ufs : ["SP"],
            palavras,
            faixa,
            modalidades,
            palavrasNegativas,
            esferas,
            cnaes,
            porte,
            vlMin,
            vlMax,
            atuacaoNacional,
            beneficioMeEpp);
    }

    public async Task SalvarPerfilEmpresaAsync(long idEmpresa, PerfilLicitacoesDto dto)
    {
        using var conexao = new MySqlConnection(_connectionString);
        await conexao.OpenAsync();
        using var tx = await conexao.BeginTransactionAsync();

        using (var cmdLimpar = new MySqlCommand(
            "DELETE FROM tb_empresas_regioes WHERE id_empresa = @IdEmpresa", conexao, tx))
        {
            cmdLimpar.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
            await cmdLimpar.ExecuteNonQueryAsync();
        }

        var ufsAlvo = dto.AtuacaoNacional
            ? UfsValidas.ToList()
            : (dto.Ufs ?? []).Select(NormalizarUf).Where(u => u is not null).Select(u => u!).Distinct().ToList();

        foreach (var uf in ufsAlvo)
        {
            using var cmdInsUf = new MySqlCommand(
                "INSERT INTO tb_empresas_regioes (id_empresa, sg_uf) VALUES (@IdEmpresa, @Uf)", conexao, tx);
            cmdInsUf.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
            cmdInsUf.Parameters.AddWithValue("@Uf", uf);
            await cmdInsUf.ExecuteNonQueryAsync();
        }

        (decimal? vlMin, decimal? vlMax) = (dto.ValorMinimo.HasValue || dto.ValorMaximo.HasValue)
            ? (dto.ValorMinimo, dto.ValorMaximo)
            : dto.FaixaValor switch
            {
                "ATE_100K" => ((decimal?)null, (decimal?)100000m),
                "ACIMA_100K" => ((decimal?)100000m, (decimal?)null),
                "ACIMA_500K" => ((decimal?)500000m, (decimal?)null),
                _ => ((decimal?)null, (decimal?)null)
            };

        var mods = string.Join(",", dto.Modalidades ?? []);
        var meta = JsonSerializer.Serialize(new
        {
            neg = dto.PalavrasNegativas ?? "",
            esf = dto.Esferas ?? [],
            cnaes = dto.Cnaes ?? [],
            porte = dto.Porte ?? "EPP",
            nac = dto.AtuacaoNacional,
            meEpp = dto.BeneficioMeEpp
        });
        var palavrasSerializadas = Truncar($"{dto.PalavrasChave ?? ""}||MODS:{mods}||META:{meta}", 500);

        using (var cmdDelFiltro = new MySqlCommand(
            "DELETE FROM tb_filtros_alertas WHERE id_empresa = @IdEmpresa AND nm_filtro = 'PERFIL_PRINCIPAL'", conexao, tx))
        {
            cmdDelFiltro.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
            await cmdDelFiltro.ExecuteNonQueryAsync();
        }

        using (var cmdInsFiltro = new MySqlCommand(@"
            INSERT INTO tb_filtros_alertas
                (id_empresa, nm_filtro, fl_usar_perfil_empresa, ds_palavras_chave, vl_minimo, vl_maximo, tp_frequencia, fl_ativo)
            VALUES
                (@IdEmpresa, 'PERFIL_PRINCIPAL', 1, @Palavras, @VlMin, @VlMax, 'DIARIA', 1)", conexao, tx))
        {
            cmdInsFiltro.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
            cmdInsFiltro.Parameters.AddWithValue("@Palavras", (object?)palavrasSerializadas ?? DBNull.Value);
            cmdInsFiltro.Parameters.AddWithValue("@VlMin", (object?)vlMin ?? DBNull.Value);
            cmdInsFiltro.Parameters.AddWithValue("@VlMax", (object?)vlMax ?? DBNull.Value);
            await cmdInsFiltro.ExecuteNonQueryAsync();
        }

        await tx.CommitAsync();
    }

    public async Task<AlertasConfigDto?> ObterAlertasEmpresaAsync(long idEmpresa)
    {
        using var conexao = new MySqlConnection(_connectionString);
        await conexao.OpenAsync();

        using var cmd = new MySqlCommand(@"
            SELECT ds_palavras_chave, tp_frequencia, fl_ativo
            FROM tb_filtros_alertas
            WHERE id_empresa = @IdEmpresa AND nm_filtro = 'ALERTAS_SISTEMA'
            ORDER BY id_filtro_alerta DESC LIMIT 1", conexao);
        cmd.Parameters.AddWithValue("@IdEmpresa", idEmpresa);

        using var r = await cmd.ExecuteReaderAsync();
        if (!await r.ReadAsync())
            return null;

        var jsonRaw = r.IsDBNull(0) ? null : r.GetString(0);
        if (!string.IsNullOrWhiteSpace(jsonRaw))
        {
            try
            {
                return JsonSerializer.Deserialize<AlertasConfigDto>(
                    jsonRaw,
                    new JsonSerializerOptions { PropertyNameCaseInsensitive = true });
            }
            catch { }
        }

        var ativo = r.GetBoolean("fl_ativo");
        var semanal = r.GetString("tp_frequencia") == "SEMANAL";
        return new AlertasConfigDto(ativo, ativo, ativo, semanal, true, true);
    }

    public async Task SalvarAlertasEmpresaAsync(long idEmpresa, AlertasConfigDto dto)
    {
        using var conexao = new MySqlConnection(_connectionString);
        await conexao.OpenAsync();
        using var tx = await conexao.BeginTransactionAsync();

        using (var cmdDel = new MySqlCommand(
            "DELETE FROM tb_filtros_alertas WHERE id_empresa = @IdEmpresa AND nm_filtro = 'ALERTAS_SISTEMA'", conexao, tx))
        {
            cmdDel.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
            await cmdDel.ExecuteNonQueryAsync();
        }

        var jsonFlags = Truncar(JsonSerializer.Serialize(dto), 500);
        var freq = dto.ResumoSemanal ? "SEMANAL" : "DIARIA";
        var ativo = dto.CertidoesVencendo || dto.NovosEditaisPncp || dto.PrazosFunil || dto.ResumoSemanal;

        using (var cmdIns = new MySqlCommand(@"
            INSERT INTO tb_filtros_alertas
                (id_empresa, nm_filtro, fl_usar_perfil_empresa, ds_palavras_chave, tp_frequencia, fl_ativo)
            VALUES
                (@IdEmpresa, 'ALERTAS_SISTEMA', 1, @JsonFlags, @Freq, @Ativo)", conexao, tx))
        {
            cmdIns.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
            cmdIns.Parameters.AddWithValue("@JsonFlags", (object?)jsonFlags ?? DBNull.Value);
            cmdIns.Parameters.AddWithValue("@Freq", freq);
            cmdIns.Parameters.AddWithValue("@Ativo", ativo ? 1 : 0);
            await cmdIns.ExecuteNonQueryAsync();
        }

        await tx.CommitAsync();
    }

    private static async Task<List<ItemLicitacaoDetalheDto>> LerItensBancoAsync(
        MySqlConnection conexao, long idLicitacao, CancellationToken ct)
    {
        var lista = new List<ItemLicitacaoDetalheDto>();
        using var cmd = new MySqlCommand(@"
            SELECT nr_item, ds_item, qt_item, nm_unidade, vl_unitario_estimado, ds_tratamento_diferenciado
            FROM tb_licitacoes_itens
            WHERE id_licitacao = @Id
            ORDER BY nr_item ASC", conexao);
        cmd.Parameters.AddWithValue("@Id", idLicitacao);

        using var reader = await cmd.ExecuteReaderAsync(ct);
        while (await reader.ReadAsync(ct))
        {
            lista.Add(new ItemLicitacaoDetalheDto(
                reader.GetInt32("nr_item"),
                reader.GetString("ds_item"),
                reader.IsDBNull(reader.GetOrdinal("qt_item")) ? 0m : reader.GetDecimal("qt_item"),
                reader.IsDBNull(reader.GetOrdinal("nm_unidade")) ? "UN" : reader.GetString("nm_unidade"),
                reader.IsDBNull(reader.GetOrdinal("vl_unitario_estimado")) ? 0m : reader.GetDecimal("vl_unitario_estimado"),
                reader.IsDBNull(reader.GetOrdinal("ds_tratamento_diferenciado")) ? null : reader.GetString("ds_tratamento_diferenciado")
            ));
        }

        return lista;
    }

    private static async Task SalvarItensLicitacaoAsync(
        MySqlConnection conexao, long idLicitacao, List<ItemLicitacaoPncpDto> itens, CancellationToken ct)
    {
        foreach (var item in itens.Where(i => i.NumeroItem > 0 && !string.IsNullOrWhiteSpace(i.Descricao)))
        {
            using var cmd = new MySqlCommand(@"
                INSERT INTO tb_licitacoes_itens
                    (id_licitacao, nr_item, ds_item, qt_item, nm_unidade, vl_unitario_estimado, ds_tratamento_diferenciado)
                VALUES
                    (@IdLicitacao, @NrItem, @DsItem, @QtItem, @NmUnidade, @VlUnitario, @Beneficio)
                ON DUPLICATE KEY UPDATE
                    ds_item = VALUES(ds_item),
                    qt_item = VALUES(qt_item),
                    vl_unitario_estimado = VALUES(vl_unitario_estimado);", conexao);

            cmd.Parameters.AddWithValue("@IdLicitacao", idLicitacao);
            cmd.Parameters.AddWithValue("@NrItem", item.NumeroItem);
            cmd.Parameters.AddWithValue("@DsItem", item.Descricao!.Trim());
            cmd.Parameters.AddWithValue("@QtItem", (object?)item.Quantidade ?? DBNull.Value);
            cmd.Parameters.AddWithValue("@NmUnidade", (object?)Truncar(item.UnidadeMedida, 30) ?? DBNull.Value);
            cmd.Parameters.AddWithValue("@VlUnitario", (object?)item.ValorUnitarioEstimado ?? DBNull.Value);
            cmd.Parameters.AddWithValue("@Beneficio", (object?)Truncar(item.TipoBeneficioNome, 60) ?? DBNull.Value);
            await cmd.ExecuteNonQueryAsync(ct);
        }
    }

    private static LicitacaoResumoDto LerLicitacaoResumo(MySqlDataReader reader)
    {
        var nrControle = reader.GetString("nr_controle_pncp");
        var linkOrigem = reader.IsDBNull(reader.GetOrdinal("ds_link_origem"))
            ? null
            : reader.GetString("ds_link_origem");

        if (string.IsNullOrWhiteSpace(linkOrigem))
        {
            var partes = nrControle.Split('/');
            var tracos = partes[0].Split('-');
            if (partes.Length == 2 && tracos.Length >= 3)
                linkOrigem = $"https://pncp.gov.br/app/editais/{tracos[0]}/{partes[1]}/{int.Parse(tracos[2])}";
        }

        return new LicitacaoResumoDto(
            reader.GetInt64("id_licitacao"),
            nrControle,
            reader.IsDBNull(reader.GetOrdinal("nr_edital")) ? "S/N" : reader.GetString("nr_edital"),
            reader.GetString("nm_modalidade"),
            reader.GetString("st_situacao"),
            reader.GetString("nm_razao_social"),
            reader.GetString("nr_cnpj"),
            reader.GetString("ds_objeto"),
            reader.IsDBNull(reader.GetOrdinal("vl_estimado")) ? 0m : reader.GetDecimal("vl_estimado"),
            reader.IsDBNull(reader.GetOrdinal("sg_uf")) ? "" : reader.GetString("sg_uf"),
            reader.IsDBNull(reader.GetOrdinal("nm_municipio")) ? "" : reader.GetString("nm_municipio"),
            reader.IsDBNull(reader.GetOrdinal("dh_fim_propostas")) ? null : reader.GetDateTime("dh_fim_propostas"),
            linkOrigem
        );
    }

    private static async Task<long> GarantirOrgaoAsync(
        MySqlConnection conexao, string cnpj, string razaoSocial, string? esferaId, CancellationToken cancellationToken)
    {
        const string sqlUpsert = @"
            INSERT INTO tb_orgaos (nr_cnpj, nm_razao_social, tp_esfera)
            VALUES (@NrCnpj, @NmRazaoSocial, @TpEsfera)
            ON DUPLICATE KEY UPDATE
                nm_razao_social = VALUES(nm_razao_social),
                tp_esfera = COALESCE(VALUES(tp_esfera), tp_esfera);";

        using (var comandoUpsert = new MySqlCommand(sqlUpsert, conexao))
        {
            comandoUpsert.Parameters.AddWithValue("@NrCnpj", cnpj);
            comandoUpsert.Parameters.AddWithValue("@NmRazaoSocial", razaoSocial);
            comandoUpsert.Parameters.AddWithValue("@TpEsfera", (object?)ConverterEsfera(esferaId) ?? DBNull.Value);
            await comandoUpsert.ExecuteNonQueryAsync(cancellationToken);
        }

        using var comandoId = new MySqlCommand("SELECT id_orgao FROM tb_orgaos WHERE nr_cnpj = @NrCnpj", conexao);
        comandoId.Parameters.AddWithValue("@NrCnpj", cnpj);
        return Convert.ToInt64(await comandoId.ExecuteScalarAsync(cancellationToken));
    }

    private static string? Truncar(string? valor, int max)
        => string.IsNullOrWhiteSpace(valor) ? null : (valor.Trim().Length <= max ? valor.Trim() : valor.Trim()[..max]);

    private static string SomenteAlfanumericos(string? texto)
        => texto is null ? string.Empty : new string(texto.Where(char.IsLetterOrDigit).ToArray());

    private static string? NormalizarUf(string? uf)
    {
        if (string.IsNullOrWhiteSpace(uf)) return null;
        var normalizada = uf.Trim().ToUpperInvariant();
        return UfsValidas.Contains(normalizada) ? normalizada : null;
    }

    private static string? ConverterEsfera(string? esferaId) => esferaId?.Trim().ToUpperInvariant() switch
    {
        "F" => "FEDERAL",
        "E" => "ESTADUAL",
        "M" => "MUNICIPAL",
        "D" => "DISTRITAL",
        null or "" => null,
        _ => "OUTRA"
    };
}

public record ResultadoGravacao(int Gravados, int Descartados);
public record PontoGraficoDto(string Label, int Quantidade);
public record DashboardCompletoDto(
    int LicitacoesAtivas,
    decimal DisputasGanhas,
    string Alerta,
    List<PontoGraficoDto> VolumePorUf,
    List<LicitacaoResumoDto> UltimasOportunidades);
public record LicitacaoResumoDto(
    long Id,
    string NumeroControlePncp,
    string NumeroEdital,
    string Modalidade,
    string Situacao,
    string Orgao,
    string CnpjOrgao,
    string Objeto,
    decimal ValorEstimado,
    string Uf,
    string Municipio,
    DateTime? DataEncerramentoProposta,
    string? LinkOrigem);
public record ResultadoBuscaLicitacoesDto(
    int Total,
    int Pagina,
    int TamanhoPagina,
    List<LicitacaoResumoDto> Itens);
public record ItemLicitacaoDetalheDto(
    int NumeroItem,
    string Descricao,
    decimal Quantidade,
    string Unidade,
    decimal ValorUnitarioEstimado,
    string? BeneficioMeEpp);
public record LicitacaoDetalheDto(
    LicitacaoResumoDto Edital,
    List<ItemLicitacaoDetalheDto> Itens);
public record AcompanhamentoItemDto(
    long IdAcompanhamento,
    long IdLicitacao,
    string Status,
    string? Anotacoes,
    string NumeroControlePncp,
    string NumeroEdital,
    string Modalidade,
    string Orgao,
    string Objeto,
    decimal ValorEstimado,
    string Uf,
    DateTime? DataEncerramentoProposta);

public record DocumentoEmpresaDto(
    string Id,
    string Titulo,
    string NomeArquivo,
    string Extensao,
    int TamanhoBytes,
    DateTime DataEnvio,
    DateTime? DataValidade,
    string ConteudoBase64);

public record PerfilLicitacoesDto(
    List<string> Ufs,
    string PalavrasChave,
    string FaixaValor,
    List<string> Modalidades,
    string? PalavrasNegativas = null,
    List<string>? Esferas = null,
    List<string>? Cnaes = null,
    string? Porte = null,
    decimal? ValorMinimo = null,
    decimal? ValorMaximo = null,
    bool AtuacaoNacional = false,
    bool BeneficioMeEpp = true);

public record AlertasConfigDto(
    bool CertidoesVencendo,
    bool NovosEditaisPncp,
    bool PrazosFunil,
    bool ResumoSemanal,
    bool CanalEmail,
    bool CanalPainel);