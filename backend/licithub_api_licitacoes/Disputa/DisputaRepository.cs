using System.Globalization;
using licithub_api_empresas.Services;
using MySqlConnector;

namespace licithub_api_empresas.Disputa;

public sealed class DisputaRepository
{
    private static readonly (string RazaoSocial, string Porte, string Perfil)[] CatalogoBotsMercado =
    [
        ("Alfa Suprimentos e Soluções Governamentais LTDA", "EPP", "COMPETITIVO"),
        ("TechSul Engenharia e Sistemas Públicos EPP", "EPP", "CONSERVADOR"),
        ("Vanguarda Comercial Licitante ME", "ME", "AGRESSIVO"),
        ("BrasilCorp Suprimentos Corporativos LTDA", "MEDIO", "COMPETITIVO")
    ];

    private readonly string _connectionString;
    private readonly DisputaEventBus _eventBus;

    public DisputaRepository(IConfiguration configuration, DisputaEventBus eventBus)
    {
        _connectionString = configuration.GetConnectionString("DefaultConnection")
            ?? throw new InvalidOperationException("ConnectionStrings:DefaultConnection não configurada.");
        _eventBus = eventBus;
    }

    public async Task GarantirTabelasSandboxAsync()
    {
        await using var conn = new MySqlConnection(_connectionString);
        await conn.OpenAsync();

        await using var cmd = new MySqlCommand(@"
            CREATE TABLE IF NOT EXISTS tb_disputas_salas (
              id_sala BIGINT NOT NULL AUTO_INCREMENT,
              id_licitacao BIGINT NOT NULL,
              id_empresa_criadora BIGINT NOT NULL,
              tp_modo_tempo VARCHAR(20) NOT NULL DEFAULT 'DEMO_90S',
              st_sala VARCHAR(25) NOT NULL DEFAULT 'ABERTA',
              vl_referencia DECIMAL(15,2) NOT NULL,
              vl_intervalo_minimo DECIMAL(15,2) NOT NULL,
              nr_janela_prorrogacao_s INT NOT NULL DEFAULT 20,
              nr_duracao_prorrogacao_s INT NOT NULL DEFAULT 20,
              nr_prorrogacoes INT NOT NULL DEFAULT 0,
              fl_funil_sincronizado TINYINT(1) NOT NULL DEFAULT 0,
              dh_abertura DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
              dh_fim_previsto DATETIME NOT NULL,
              dh_encerramento DATETIME NULL,
              PRIMARY KEY (id_sala),
              KEY ix_disputas_salas_licitacao_status (id_licitacao, st_sala),
              KEY ix_disputas_salas_status_fim (st_sala, dh_fim_previsto)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

            CREATE TABLE IF NOT EXISTS tb_disputas_participantes (
              id_participante BIGINT NOT NULL AUTO_INCREMENT,
              id_sala BIGINT NOT NULL,
              id_empresa BIGINT NULL,
              id_usuario_operador BIGINT NULL,
              cd_apelido_anonimo VARCHAR(30) NOT NULL,
              nm_razao_social VARCHAR(200) NOT NULL,
              tp_porte VARCHAR(15) NOT NULL DEFAULT 'EPP',
              tp_perfil_bot VARCHAR(20) NOT NULL DEFAULT 'HUMANO',
              vl_proposta_inicial DECIMAL(15,2) NOT NULL,
              vl_ultimo_lance DECIMAL(15,2) NOT NULL,
              vl_piso_oculto_bot DECIMAL(15,2) NULL,
              dh_ultimo_lance DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
              dh_proximo_turno_bot DATETIME NULL,
              PRIMARY KEY (id_participante),
              UNIQUE KEY uq_disputas_participante_empresa (id_sala, id_empresa),
              KEY ix_disputas_participantes_sala_valor (id_sala, vl_ultimo_lance, dh_ultimo_lance)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

            CREATE TABLE IF NOT EXISTS tb_disputas_lances (
              id_lance BIGINT NOT NULL AUTO_INCREMENT,
              id_sala BIGINT NOT NULL,
              id_participante BIGINT NOT NULL,
              vl_lance DECIMAL(15,2) NOT NULL,
              tp_origem VARCHAR(25) NOT NULL,
              fl_acionou_prorrogacao TINYINT(1) NOT NULL DEFAULT 0,
              dh_lance DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
              PRIMARY KEY (id_lance),
              KEY ix_disputas_lances_sala_data (id_sala, dh_lance DESC, id_lance DESC)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

            CREATE TABLE IF NOT EXISTS tb_disputas_mensagens (
              id_mensagem BIGINT NOT NULL AUTO_INCREMENT,
              id_sala BIGINT NOT NULL,
              tp_evento VARCHAR(25) NOT NULL DEFAULT 'SISTEMA',
              nm_autor VARCHAR(60) NOT NULL DEFAULT 'Pregoeiro Eletrônico (Sistema)',
              ds_mensagem VARCHAR(500) NOT NULL,
              dh_mensagem DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
              PRIMARY KEY (id_mensagem),
              KEY ix_disputas_mensagens_sala_data (id_sala, id_mensagem DESC)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;", conn);

        await cmd.ExecuteNonQueryAsync();
    }

    public async Task<List<LicitacaoResumoDto>> ListarLicitacoesVigentesAsync(int limite = 50, CancellationToken ct = default)
    {
        limite = Math.Clamp(limite, 5, 100);
        await using var conn = new MySqlConnection(_connectionString);
        await conn.OpenAsync(ct);

        var vigentes = await ConsultarEditaisAsync(conn, apenasVigentes: true, limite, ct);
        if (vigentes.Count > 0)
            return vigentes;

        // Se o espelho local do PNCP tiver apenas editais com datas expiradas antes de nova sincronização, retorna os mais recentes
        return await ConsultarEditaisAsync(conn, apenasVigentes: false, Math.Min(limite, 30), ct);
    }

    public async Task<List<SalaDisputaResumoDto>> ListarSalasAsync(long idEmpresa, CancellationToken ct = default)
    {
        await using var conn = new MySqlConnection(_connectionString);
        await conn.OpenAsync(ct);

        await FinalizarSalasExpiradasPendentesAsync(conn, ct);

        var lista = new List<SalaDisputaResumoDto>();
        await using var cmd = new MySqlCommand(@"
            SELECT s.id_sala, s.id_licitacao, l.nr_controle_pncp, l.nr_edital, l.nm_modalidade,
                   o.nm_razao_social AS nm_orgao, l.sg_uf, l.ds_objeto,
                   s.tp_modo_tempo, s.st_sala, s.vl_referencia, s.vl_intervalo_minimo,
                   s.dh_abertura, s.dh_fim_previsto,
                   (SELECT MIN(p.vl_ultimo_lance) FROM tb_disputas_participantes p WHERE p.id_sala = s.id_sala) AS vl_menor,
                   (SELECT COUNT(*) FROM tb_disputas_participantes p WHERE p.id_sala = s.id_sala) AS qt_part,
                   pm.vl_ultimo_lance AS vl_meu_lance
            FROM tb_disputas_salas s
            INNER JOIN tb_licitacoes l ON l.id_licitacao = s.id_licitacao
            INNER JOIN tb_orgaos o ON o.id_orgao = l.id_orgao
            LEFT JOIN tb_disputas_participantes pm ON pm.id_sala = s.id_sala AND pm.id_empresa = @IdEmpresa
            WHERE s.st_sala IN ('ABERTA', 'EM_PRORROGACAO') OR pm.id_participante IS NOT NULL
            ORDER BY FIELD(s.st_sala, 'EM_PRORROGACAO', 'ABERTA', 'ENCERRADA', 'CANCELADA'), s.dh_abertura DESC
            LIMIT 30;", conn);
        cmd.Parameters.AddWithValue("@IdEmpresa", idEmpresa);

        var agora = DateTime.UtcNow;
        await using var r = await cmd.ExecuteReaderAsync(ct);
        while (await r.ReadAsync(ct))
        {
            var idSala = r.GetInt64("id_sala");
            var stSala = r.GetString("st_sala");
            var dhFim = r.GetDateTime("dh_fim_previsto");
            var segRestantes = stSala is "ABERTA" or "EM_PRORROGACAO"
                ? Math.Max(0, (int)Math.Ceiling((dhFim - agora).TotalSeconds))
                : 0;

            decimal? meuLance = r.IsDBNull(r.GetOrdinal("vl_meu_lance")) ? null : r.GetDecimal("vl_meu_lance");

            lista.Add(new SalaDisputaResumoDto(
                idSala,
                r.GetInt64("id_licitacao"),
                r.GetString("nr_controle_pncp"),
                r.IsDBNull(r.GetOrdinal("nr_edital")) ? "S/N" : r.GetString("nr_edital"),
                r.GetString("nm_modalidade"),
                r.GetString("nm_orgao"),
                r.IsDBNull(r.GetOrdinal("sg_uf")) ? "BR" : r.GetString("sg_uf"),
                r.GetString("ds_objeto"),
                r.GetString("tp_modo_tempo"),
                stSala,
                r.GetDecimal("vl_referencia"),
                r.IsDBNull(r.GetOrdinal("vl_menor")) ? r.GetDecimal("vl_referencia") : r.GetDecimal("vl_menor"),
                r.GetDecimal("vl_intervalo_minimo"),
                segRestantes,
                r.GetInt32("qt_part"),
                null,
                meuLance,
                r.GetDateTime("dh_abertura")));
        }

        return lista;
    }

    public async Task<EstadoSalaDisputaDto> CriarOuEntrarSalaAsync(
        long idEmpresa,
        long idUsuario,
        CriarSalaSandboxRequest req,
        CancellationToken ct = default)
    {
        await using var conn = new MySqlConnection(_connectionString);
        await conn.OpenAsync(ct);

        await FinalizarSalasExpiradasPendentesAsync(conn, ct);

        await using var tx = await conn.BeginTransactionAsync(ct);

        // 1. Verifica dados do edital e da empresa participante
        decimal vlEstimadoEdital;
        string objetoEdital;
        await using (var cmdEdital = new MySqlCommand(
            "SELECT COALESCE(vl_estimado, 0), ds_objeto FROM tb_licitacoes WHERE id_licitacao = @Id FOR UPDATE;",
            conn, tx))
        {
            cmdEdital.Parameters.AddWithValue("@Id", req.IdLicitacao);
            await using var r = await cmdEdital.ExecuteReaderAsync(ct);
            if (!await r.ReadAsync(ct))
                throw new KeyNotFoundException("Licitação não encontrada na base de editais.");

            vlEstimadoEdital = r.GetDecimal(0);
            objetoEdital = r.GetString(1);
        }

        string razaoEmpresa = "Empresa Licitante";
        string porteEmpresa = "EPP";
        await using (var cmdEmp = new MySqlCommand(
            "SELECT nm_razao_social, tp_porte FROM tb_empresas WHERE id_empresa = @IdEmpresa LIMIT 1;",
            conn, tx))
        {
            cmdEmp.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
            await using var r = await cmdEmp.ExecuteReaderAsync(ct);
            if (await r.ReadAsync(ct))
            {
                razaoEmpresa = r.GetString(0);
                porteEmpresa = r.GetString(1);
            }
        }

        // 2. Verifica se já existe sala ativa para este mesmo edital (suporte multi-cliente na mesma disputa!)
        long? idSalaExistente = null;
        decimal vlRefSala = 0m;
        await using (var cmdSalaAtiva = new MySqlCommand(@"
            SELECT id_sala, vl_referencia
            FROM tb_disputas_salas
            WHERE id_licitacao = @IdLicitacao
              AND st_sala IN ('ABERTA', 'EM_PRORROGACAO')
              AND dh_fim_previsto > UTC_TIMESTAMP()
            ORDER BY id_sala DESC
            LIMIT 1
            FOR UPDATE;", conn, tx))
        {
            cmdSalaAtiva.Parameters.AddWithValue("@IdLicitacao", req.IdLicitacao);
            await using var r = await cmdSalaAtiva.ExecuteReaderAsync(ct);
            if (await r.ReadAsync(ct))
            {
                idSalaExistente = r.GetInt64(0);
                vlRefSala = r.GetDecimal(1);
            }
        }

        var agora = DateTime.UtcNow;
        long idSalaFinal;

        if (idSalaExistente.HasValue)
        {
            idSalaFinal = idSalaExistente.Value;

            // Inscreve esta empresa se ainda não estiver na sala compartilhada
            await using var cmdJaInscrito = new MySqlCommand(
                "SELECT COUNT(*) FROM tb_disputas_participantes WHERE id_sala = @IdSala AND id_empresa = @IdEmpresa;",
                conn, tx);
            cmdJaInscrito.Parameters.AddWithValue("@IdSala", idSalaFinal);
            cmdJaInscrito.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
            var jaInscrito = Convert.ToInt32(await cmdJaInscrito.ExecuteScalarAsync(ct)) > 0;

            if (!jaInscrito)
            {
                await using var cmdQtd = new MySqlCommand(
                    "SELECT COUNT(*) FROM tb_disputas_participantes WHERE id_sala = @IdSala;", conn, tx);
                cmdQtd.Parameters.AddWithValue("@IdSala", idSalaFinal);
                var ordem = Convert.ToInt32(await cmdQtd.ExecuteScalarAsync(ct)) + 1;

                var propostaCliente = ValidarPropostaInicial(req.PropostaInicialCliente, vlRefSala);
                var apelido = $"FORNECEDOR #{ordem:D2}";

                var idPart = await InserirParticipanteAsync(
                    conn, tx, idSalaFinal, idEmpresa, idUsuario, apelido, razaoEmpresa, porteEmpresa,
                    "HUMANO", propostaCliente, null, null, ct);

                await InserirLanceAsync(conn, tx, idSalaFinal, idPart, propostaCliente, "PROPOSTA_INICIAL", false, agora, ct);
                await InserirMensagemAsync(
                    conn, tx, idSalaFinal, "SISTEMA",
                    $"Novo licitante habilitado ({apelido}) ingressou na sessão pública com proposta inicial registrada.",
                    agora, ct);
            }
        }
        else
        {
            var vlRef = vlEstimadoEdital > 0m
                ? vlEstimadoEdital
                : (req.ValorReferenciaBase is > 0m ? req.ValorReferenciaBase.Value : 100000m);

            var intervaloMinimo = Math.Max(10m, Math.Round(vlRef * 0.002m, 2));
            var (modoNorm, duracaoInicialSeg, janelaProrrogSeg, duracaoProrrogSeg) = ConfigurarTemposModo(req.ModoTempo);
            var dhFimPrevisto = agora.AddSeconds(duracaoInicialSeg);

            await using (var cmdNovaSala = new MySqlCommand(@"
                INSERT INTO tb_disputas_salas
                    (id_licitacao, id_empresa_criadora, tp_modo_tempo, st_sala, vl_referencia, vl_intervalo_minimo,
                     nr_janela_prorrogacao_s, nr_duracao_prorrogacao_s, nr_prorrogacoes, fl_funil_sincronizado, dh_abertura, dh_fim_previsto)
                VALUES
                    (@IdLicitacao, @IdEmpresa, @Modo, 'ABERTA', @VlRef, @Intervalo,
                     @JanelaP, @DuracaoP, 0, 0, @Agora, @DhFim);
                SELECT LAST_INSERT_ID();", conn, tx))
            {
                cmdNovaSala.Parameters.AddWithValue("@IdLicitacao", req.IdLicitacao);
                cmdNovaSala.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
                cmdNovaSala.Parameters.AddWithValue("@Modo", modoNorm);
                cmdNovaSala.Parameters.AddWithValue("@VlRef", vlRef);
                cmdNovaSala.Parameters.AddWithValue("@Intervalo", intervaloMinimo);
                cmdNovaSala.Parameters.AddWithValue("@JanelaP", janelaProrrogSeg);
                cmdNovaSala.Parameters.AddWithValue("@DuracaoP", duracaoProrrogSeg);
                cmdNovaSala.Parameters.AddWithValue("@Agora", agora);
                cmdNovaSala.Parameters.AddWithValue("@DhFim", dhFimPrevisto);

                idSalaFinal = Convert.ToInt64(await cmdNovaSala.ExecuteScalarAsync(ct));
            }

            // Participante #01: Empresa Cliente Autenticada
            var propostaCliente = ValidarPropostaInicial(req.PropostaInicialCliente, vlRef);
            var idPartCliente = await InserirParticipanteAsync(
                conn, tx, idSalaFinal, idEmpresa, idUsuario, "FORNECEDOR #01", razaoEmpresa, porteEmpresa,
                "HUMANO", propostaCliente, null, null, ct);

            await InserirLanceAsync(conn, tx, idSalaFinal, idPartCliente, propostaCliente, "PROPOSTA_INICIAL", false, agora, ct);

            // Concorrentes Virtuais de Mercado (2 a 4 bots)
            var qtdBots = Math.Clamp(req.QuantidadeBotsMercado, 2, 4);
            for (var i = 0; i < qtdBots; i++)
            {
                var botDef = CatalogoBotsMercado[i % CatalogoBotsMercado.Length];
                var apelidoBot = $"FORNECEDOR #{i + 2:D2}";

                // Proposta inicial entre 97,5% e 100% do estimado; piso oculto entre 75% e 90%
                var fatorInicial = 1.00m - (Random.Shared.Next(0, 26) / 1000m);
                var propostaBot = Math.Round(vlRef * fatorInicial, 2);

                var fatorPiso = botDef.Perfil switch
                {
                    "AGRESSIVO" => 0.76m + (Random.Shared.Next(0, 80) / 1000m),
                    "COMPETITIVO" => 0.78m + (Random.Shared.Next(0, 90) / 1000m),
                    _ => 0.80m + (Random.Shared.Next(0, 100) / 1000m)
                };
                var pisoBot = Math.Round(vlRef * fatorPiso, 2);
                var proximoTurno = agora.AddSeconds(Random.Shared.Next(3, 8));

                var idPartBot = await InserirParticipanteAsync(
                    conn, tx, idSalaFinal, null, null, apelidoBot, botDef.RazaoSocial, botDef.Porte,
                    botDef.Perfil, propostaBot, pisoBot, proximoTurno, ct);

                await InserirLanceAsync(
                    conn, tx, idSalaFinal, idPartBot, propostaBot, "PROPOSTA_INICIAL", false,
                    agora.AddMilliseconds(i + 1), ct);
            }

            await InserirMensagemAsync(
                conn, tx, idSalaFinal, "ABERTURA",
                $"Sessão pública iniciada (Modo Aberto — Lei nº 14.133/2021 e IN SEGES nº 73/2022). Intervalo mínimo entre lances: {FormatarMoeda(intervaloMinimo)}. Lances nos últimos {janelaProrrogSeg}s acionam prorrogação automática de +{duracaoProrrogSeg}s.",
                agora, ct);
        }

        // 3. Sincroniza automaticamente o card no Funil da empresa como PARTICIPANDO
        await SincronizarFunilAutomaticoAsync(
            conn, tx, idEmpresa, idUsuario, req.IdLicitacao, "PARTICIPANDO",
            $"Ingressou na Sala de Disputa (Sandbox #{idSalaFinal}).", ct);

        await tx.CommitAsync(ct);

        _eventBus.Publicar(idSalaFinal, "SALA_ATUALIZADA");

        return (await ObterEstadoSalaAsync(idSalaFinal, idEmpresa, ct))!;
    }

    public async Task<ResultadoLanceDto> EnviarLanceAtomicoAsync(
        ComandoEnviarLance comando,
        CancellationToken ct = default)
    {
        await using var conn = new MySqlConnection(_connectionString);
        await conn.OpenAsync(ct);
        await using var tx = await conn.BeginTransactionAsync(ct);

        var resultado = await ProcessarLanceNaTransacaoAsync(
            conn, tx, comando.IdSala, comando.IdEmpresa, null, comando.ValorLance, comando.Origem, ct);

        await tx.CommitAsync(ct);

        if (resultado.Aceito)
        {
            _eventBus.Publicar(comando.IdSala, resultado.AcionouProrrogacao ? "PRORROGACAO" : "NOVO_LANCE");
        }

        var estadoAtual = await ObterEstadoSalaAsync(comando.IdSala, comando.IdEmpresa, ct);
        return resultado with { SalaAtualizada = estadoAtual };
    }

    public async Task<bool> EncerrarSalaManualAsync(long idSala, long idEmpresaSolicitante, CancellationToken ct = default)
    {
        await using var conn = new MySqlConnection(_connectionString);
        await conn.OpenAsync(ct);
        await using var tx = await conn.BeginTransactionAsync(ct);

        await using var cmdCheck = new MySqlCommand(@"
            SELECT st_sala
            FROM tb_disputas_salas
            WHERE id_sala = @IdSala AND id_empresa_criadora = @IdEmpresa
            FOR UPDATE;", conn, tx);
        cmdCheck.Parameters.AddWithValue("@IdSala", idSala);
        cmdCheck.Parameters.AddWithValue("@IdEmpresa", idEmpresaSolicitante);
        var statusAtual = (await cmdCheck.ExecuteScalarAsync(ct))?.ToString();

        if (statusAtual is null)
            return false;

        if (statusAtual is "ABERTA" or "EM_PRORROGACAO")
        {
            await EncerrarSalaESincronizarFunilInternoAsync(conn, tx, idSala, encerramentoManual: true, ct);
        }

        await tx.CommitAsync(ct);
        _eventBus.Publicar(idSala, "ENCERRADA");
        return true;
    }

    public async Task<EstadoSalaDisputaDto?> ObterEstadoSalaAsync(
        long idSala,
        long idEmpresaSolicitante,
        CancellationToken ct = default)
    {
        await using var conn = new MySqlConnection(_connectionString);
        await conn.OpenAsync(ct);

        await FinalizarSalasExpiradasPendentesAsync(conn, ct);

        long idLicitacao;
        string nrControle, nrEdital, modalidade, orgao, municipio, uf, objeto, modoTempo, stSala;
        decimal vlRef, intervaloMinimo;
        int janelaProrrog, duracaoProrrog, qtdProrrog;
        DateTime dhAbertura, dhFimPrevisto;
        DateTime? dhEncerramento;

        await using (var cmdSala = new MySqlCommand(@"
            SELECT s.id_licitacao, l.nr_controle_pncp, l.nr_edital, l.nm_modalidade,
                   o.nm_razao_social AS nm_orgao, l.nm_municipio, l.sg_uf, l.ds_objeto,
                   s.tp_modo_tempo, s.st_sala, s.vl_referencia, s.vl_intervalo_minimo,
                   s.nr_janela_prorrogacao_s, s.nr_duracao_prorrogacao_s, s.nr_prorrogacoes,
                   s.dh_abertura, s.dh_fim_previsto, s.dh_encerramento
            FROM tb_disputas_salas s
            INNER JOIN tb_licitacoes l ON l.id_licitacao = s.id_licitacao
            INNER JOIN tb_orgaos o ON o.id_orgao = l.id_orgao
            WHERE s.id_sala = @IdSala
            LIMIT 1;", conn))
        {
            cmdSala.Parameters.AddWithValue("@IdSala", idSala);
            await using var r = await cmdSala.ExecuteReaderAsync(ct);
            if (!await r.ReadAsync(ct))
                return null;

            idLicitacao = r.GetInt64("id_licitacao");
            nrControle = r.GetString("nr_controle_pncp");
            nrEdital = r.IsDBNull(r.GetOrdinal("nr_edital")) ? "S/N" : r.GetString("nr_edital");
            modalidade = r.GetString("nm_modalidade");
            orgao = r.GetString("nm_orgao");
            municipio = r.IsDBNull(r.GetOrdinal("nm_municipio")) ? "" : r.GetString("nm_municipio");
            uf = r.IsDBNull(r.GetOrdinal("sg_uf")) ? "BR" : r.GetString("sg_uf");
            objeto = r.GetString("ds_objeto");
            modoTempo = r.GetString("tp_modo_tempo");
            stSala = r.GetString("st_sala");
            vlRef = r.GetDecimal("vl_referencia");
            intervaloMinimo = r.GetDecimal("vl_intervalo_minimo");
            janelaProrrog = r.GetInt32("nr_janela_prorrogacao_s");
            duracaoProrrog = r.GetInt32("nr_duracao_prorrogacao_s");
            qtdProrrog = r.GetInt32("nr_prorrogacoes");
            dhAbertura = r.GetDateTime("dh_abertura");
            dhFimPrevisto = r.GetDateTime("dh_fim_previsto");
            dhEncerramento = r.IsDBNull(r.GetOrdinal("dh_encerramento")) ? null : r.GetDateTime("dh_encerramento");
        }

        var revelarNomes = stSala == "ENCERRADA";
        var ranking = new List<ParticipanteRankingDto>();
        var mapaApelidosPorPart = new Dictionary<long, (string NomeExibido, bool EhMeu)>();

        await using (var cmdPart = new MySqlCommand(@"
            SELECT id_participante, id_empresa, cd_apelido_anonimo, nm_razao_social,
                   tp_porte, tp_perfil_bot, vl_proposta_inicial, vl_ultimo_lance, dh_ultimo_lance
            FROM tb_disputas_participantes
            WHERE id_sala = @IdSala
            ORDER BY vl_ultimo_lance ASC, dh_ultimo_lance ASC, id_participante ASC;", conn))
        {
            cmdPart.Parameters.AddWithValue("@IdSala", idSala);
            await using var r = await cmdPart.ExecuteReaderAsync(ct);
            var pos = 1;
            while (await r.ReadAsync(ct))
            {
                var idPart = r.GetInt64("id_participante");
                long? idEmpPart = r.IsDBNull(r.GetOrdinal("id_empresa")) ? null : r.GetInt64("id_empresa");
                var apelido = r.GetString("cd_apelido_anonimo");
                var razao = r.GetString("nm_razao_social");
                var porte = r.GetString("tp_porte");
                var ehBot = r.GetString("tp_perfil_bot") != "HUMANO";
                var propInicial = r.GetDecimal("vl_proposta_inicial");
                var ultLance = r.GetDecimal("vl_ultimo_lance");
                var dhUlt = r.GetDateTime("dh_ultimo_lance");

                var ehMeu = idEmpPart.HasValue && idEmpPart.Value == idEmpresaSolicitante;
                var nomeExibido = revelarNomes
                    ? (ehMeu ? $"{razao} (VOCÊ)" : razao)
                    : (ehMeu ? $"{apelido} • VOCÊ" : apelido);

                var descontoPct = vlRef > 0m
                    ? Math.Max(0m, Math.Round(((vlRef - ultLance) / vlRef) * 100m, 2))
                    : 0m;

                mapaApelidosPorPart[idPart] = (nomeExibido, ehMeu);

                ranking.Add(new ParticipanteRankingDto(
                    pos++,
                    idPart,
                    nomeExibido,
                    porte,
                    ehMeu,
                    ehBot,
                    propInicial,
                    ultLance,
                    descontoPct,
                    dhUlt));
            }
        }

        var lances = new List<LanceHistoricoDto>();
        await using (var cmdLances = new MySqlCommand(@"
            SELECT id_lance, id_participante, vl_lance, tp_origem, fl_acionou_prorrogacao, dh_lance
            FROM tb_disputas_lances
            WHERE id_sala = @IdSala
            ORDER BY dh_lance DESC, id_lance DESC
            LIMIT 40;", conn))
        {
            cmdLances.Parameters.AddWithValue("@IdSala", idSala);
            await using var r = await cmdLances.ExecuteReaderAsync(ct);
            while (await r.ReadAsync(ct))
            {
                var idPart = r.GetInt64("id_participante");
                var (nomeExibidoLance, ehMeuLance) = mapaApelidosPorPart.TryGetValue(idPart, out var v)
                    ? v
                    : ("FORNECEDOR", false);
                lances.Add(new LanceHistoricoDto(
                    r.GetInt64("id_lance"),
                    nomeExibidoLance,
                    ehMeuLance,
                    r.GetDecimal("vl_lance"),
                    r.GetString("tp_origem"),
                    r.GetBoolean("fl_acionou_prorrogacao"),
                    r.GetDateTime("dh_lance")));
            }
        }

        var mensagens = new List<MensagemPregoeiroDto>();
        await using (var cmdMsgs = new MySqlCommand(@"
            SELECT id_mensagem, tp_evento, nm_autor, ds_mensagem, dh_mensagem
            FROM tb_disputas_mensagens
            WHERE id_sala = @IdSala
            ORDER BY id_mensagem DESC
            LIMIT 25;", conn))
        {
            cmdMsgs.Parameters.AddWithValue("@IdSala", idSala);
            await using var r = await cmdMsgs.ExecuteReaderAsync(ct);
            while (await r.ReadAsync(ct))
            {
                mensagens.Add(new MensagemPregoeiroDto(
                    r.GetInt64("id_mensagem"),
                    r.GetString("tp_evento"),
                    r.GetString("nm_autor"),
                    r.GetString("ds_mensagem"),
                    r.GetDateTime("dh_mensagem")));
            }
        }

        var menorLance = ranking.Count > 0 ? ranking[0].UltimoLance : vlRef;
        var sugerido = Math.Max(0.01m, menorLance - intervaloMinimo);
        var economiaPct = vlRef > 0m ? Math.Max(0m, Math.Round(((vlRef - menorLance) / vlRef) * 100m, 2)) : 0m;
        var segRestantes = stSala is "ABERTA" or "EM_PRORROGACAO"
            ? Math.Max(0, (int)Math.Ceiling((dhFimPrevisto - DateTime.UtcNow).TotalSeconds))
            : 0;

        var meuItem = ranking.FirstOrDefault(x => x.EhMinhaEmpresa);
        string? statusFunil = meuItem is null
            ? null
            : stSala == "ENCERRADA"
                ? (meuItem.Posicao == 1 ? "GANHOU" : "PERDEU")
                : "PARTICIPANDO";

        return new EstadoSalaDisputaDto(
            idSala,
            idLicitacao,
            nrControle,
            nrEdital,
            modalidade,
            orgao,
            municipio,
            uf,
            objeto,
            modoTempo,
            stSala,
            vlRef,
            intervaloMinimo,
            menorLance,
            sugerido,
            economiaPct,
            segRestantes,
            janelaProrrog,
            duracaoProrrog,
            qtdProrrog,
            meuItem?.Posicao,
            meuItem?.UltimoLance,
            statusFunil,
            dhAbertura,
            dhFimPrevisto,
            dhEncerramento,
            ranking,
            lances,
            mensagens);
    }

    /// <summary>
    /// Executado a cada 1s pelo serviço em background: encerra salas vencidas (sincronizando o Funil)
    /// e processa turnos dos concorrentes virtuais de mercado.
    /// </summary>
    public async Task ProcessarTickBackgroundAsync(CancellationToken ct)
    {
        await using var conn = new MySqlConnection(_connectionString);
        await conn.OpenAsync(ct);

        var salasEncerradas = await FinalizarSalasExpiradasPendentesAsync(conn, ct);
        foreach (var idSalaEnc in salasEncerradas)
        {
            _eventBus.Publicar(idSalaEnc, "ENCERRADA");
        }

        // Busca salas abertas que tenham bots com turno vencido
        var salasAtivas = new List<(long IdSala, decimal Intervalo, DateTime DhFimPrevisto)>();
        await using (var cmdSalas = new MySqlCommand(@"
            SELECT id_sala, vl_intervalo_minimo, dh_fim_previsto
            FROM tb_disputas_salas
            WHERE st_sala IN ('ABERTA', 'EM_PRORROGACAO')
              AND dh_fim_previsto > UTC_TIMESTAMP();", conn))
        {
            await using var r = await cmdSalas.ExecuteReaderAsync(ct);
            while (await r.ReadAsync(ct))
            {
                salasAtivas.Add((r.GetInt64(0), r.GetDecimal(1), r.GetDateTime(2)));
            }
        }

        var agora = DateTime.UtcNow;

        foreach (var sala in salasAtivas)
        {
            await using var tx = await conn.BeginTransactionAsync(ct);

            // Descobre o menor lance atual e quem está em 1º lugar na sala
            long idLider = 0;
            decimal menorLance = 0m;
            await using (var cmdLider = new MySqlCommand(@"
                SELECT id_participante, vl_ultimo_lance
                FROM tb_disputas_participantes
                WHERE id_sala = @IdSala
                ORDER BY vl_ultimo_lance ASC, dh_ultimo_lance ASC, id_participante ASC
                LIMIT 1;", conn, tx))
            {
                cmdLider.Parameters.AddWithValue("@IdSala", sala.IdSala);
                await using var r = await cmdLider.ExecuteReaderAsync(ct);
                if (await r.ReadAsync(ct))
                {
                    idLider = r.GetInt64(0);
                    menorLance = r.GetDecimal(1);
                }
            }

            // Seleciona no máximo 1 bot pronto para agir neste segundo (evita rajadas artificiais simultâneas)
            long? idBotEscolhido = null;
            string perfilBot = "COMPETITIVO";
            decimal pisoBot = 0m;

            await using (var cmdBot = new MySqlCommand(@"
                SELECT id_participante, tp_perfil_bot, COALESCE(vl_piso_oculto_bot, 0)
                FROM tb_disputas_participantes
                WHERE id_sala = @IdSala
                  AND tp_perfil_bot <> 'HUMANO'
                  AND id_participante <> @IdLider
                  AND (dh_proximo_turno_bot IS NULL OR dh_proximo_turno_bot <= @Agora)
                ORDER BY dh_proximo_turno_bot ASC
                LIMIT 1;", conn, tx))
            {
                cmdBot.Parameters.AddWithValue("@IdSala", sala.IdSala);
                cmdBot.Parameters.AddWithValue("@IdLider", idLider);
                cmdBot.Parameters.AddWithValue("@Agora", agora);
                await using var r = await cmdBot.ExecuteReaderAsync(ct);
                if (await r.ReadAsync(ct))
                {
                    idBotEscolhido = r.GetInt64(0);
                    perfilBot = r.GetString(1);
                    pisoBot = r.GetDecimal(2);
                }
            }

            if (!idBotEscolhido.HasValue)
            {
                await tx.CommitAsync(ct);
                continue;
            }

            var segRestantes = (sala.DhFimPrevisto - agora).TotalSeconds;
            bool aguardandoFinal = perfilBot == "CONSERVADOR" && segRestantes > 45;

            var proximoDelaySeg = perfilBot switch
            {
                "AGRESSIVO" => Random.Shared.Next(4, 8),
                "CONSERVADOR" => Random.Shared.Next(5, 10),
                _ => Random.Shared.Next(5, 11)
            };

            ResultadoLanceDto? resultadoBot = null;

            if (!aguardandoFinal)
            {
                var multiplicadorDegrau = perfilBot == "AGRESSIVO" ? Random.Shared.Next(1, 4) : 1;
                var lanceProposto = Math.Round(menorLance - (sala.Intervalo * multiplicadorDegrau), 2);

                if (lanceProposto < pisoBot && (menorLance - sala.Intervalo) >= pisoBot)
                {
                    lanceProposto = Math.Round(menorLance - sala.Intervalo, 2);
                }

                if (lanceProposto >= pisoBot && lanceProposto > 0m)
                {
                    resultadoBot = await ProcessarLanceNaTransacaoAsync(
                        conn, tx, sala.IdSala, null, idBotEscolhido.Value, lanceProposto, "BOT_MERCADO", ct);
                }
                else
                {
                    proximoDelaySeg = 30; // Bot atingiu seu piso máximo; reduz checagens
                }
            }

            await using (var cmdAgenda = new MySqlCommand(
                "UPDATE tb_disputas_participantes SET dh_proximo_turno_bot = @Prox WHERE id_participante = @IdPart;",
                conn, tx))
            {
                cmdAgenda.Parameters.AddWithValue("@Prox", agora.AddSeconds(proximoDelaySeg));
                cmdAgenda.Parameters.AddWithValue("@IdPart", idBotEscolhido.Value);
                await cmdAgenda.ExecuteNonQueryAsync(ct);
            }

            await tx.CommitAsync(ct);

            if (resultadoBot?.Aceito == true)
            {
                _eventBus.Publicar(sala.IdSala, resultadoBot.AcionouProrrogacao ? "PRORROGACAO" : "NOVO_LANCE");
            }
        }
    }

    private async Task<ResultadoLanceDto> ProcessarLanceNaTransacaoAsync(
        MySqlConnection conn,
        MySqlTransaction tx,
        long idSala,
        long? idEmpresa,
        long? idParticipanteDireto,
        decimal valorLance,
        string origem,
        CancellationToken ct)
    {
        valorLance = Math.Round(valorLance, 2);
        if (valorLance <= 0m)
            return new ResultadoLanceDto(false, "O valor do lance deve ser maior que zero.", false, null);

        string stSala;
        decimal intervaloMinimo;
        int janelaProrrog, duracaoProrrog;
        DateTime dhFimPrevisto;

        await using (var cmdSala = new MySqlCommand(@"
            SELECT st_sala, vl_intervalo_minimo, nr_janela_prorrogacao_s, nr_duracao_prorrogacao_s, dh_fim_previsto
            FROM tb_disputas_salas
            WHERE id_sala = @IdSala
            FOR UPDATE;", conn, tx))
        {
            cmdSala.Parameters.AddWithValue("@IdSala", idSala);
            await using var r = await cmdSala.ExecuteReaderAsync(ct);
            if (!await r.ReadAsync(ct))
                return new ResultadoLanceDto(false, "Sala de disputa não encontrada.", false, null);

            stSala = r.GetString(0);
            intervaloMinimo = r.GetDecimal(1);
            janelaProrrog = r.GetInt32(2);
            duracaoProrrog = r.GetInt32(3);
            dhFimPrevisto = r.GetDateTime(4);
        }

        var agora = DateTime.UtcNow;
        if (stSala is not ("ABERTA" or "EM_PRORROGACAO") || dhFimPrevisto <= agora)
        {
            if (stSala is "ABERTA" or "EM_PRORROGACAO")
                await EncerrarSalaESincronizarFunilInternoAsync(conn, tx, idSala, encerramentoManual: false, ct);

            return new ResultadoLanceDto(false, "A etapa competitiva de lances já foi encerrada.", false, null);
        }

        long idPart;
        string apelido;
        decimal meuUltimoLance;
        DateTime dhMeuUltimoLance;

        var sqlPart = idParticipanteDireto.HasValue
            ? "SELECT id_participante, cd_apelido_anonimo, vl_ultimo_lance, dh_ultimo_lance FROM tb_disputas_participantes WHERE id_sala = @IdSala AND id_participante = @IdAlvo LIMIT 1;"
            : "SELECT id_participante, cd_apelido_anonimo, vl_ultimo_lance, dh_ultimo_lance FROM tb_disputas_participantes WHERE id_sala = @IdSala AND id_empresa = @IdAlvo LIMIT 1;";

        await using (var cmdPart = new MySqlCommand(sqlPart, conn, tx))
        {
            cmdPart.Parameters.AddWithValue("@IdSala", idSala);
            cmdPart.Parameters.AddWithValue("@IdAlvo", idParticipanteDireto ?? idEmpresa ?? 0);
            await using var r = await cmdPart.ExecuteReaderAsync(ct);
            if (!await r.ReadAsync(ct))
                return new ResultadoLanceDto(false, "Empresa não habilitada nesta sala de disputa.", false, null);

            idPart = r.GetInt64(0);
            apelido = r.GetString(1);
            meuUltimoLance = r.GetDecimal(2);
            dhMeuUltimoLance = r.GetDateTime(3);
        }

        // Trava anti-metralhadora (1,2s entre lances do mesmo participante)
        if (origem != "BOT_MERCADO" && (agora - dhMeuUltimoLance).TotalSeconds < 1.2)
        {
            return new ResultadoLanceDto(
                false,
                "Aguarde o intervalo mínimo de segurança (1,5s) entre seus próprios lances.",
                false,
                null);
        }

        // Regra IN SEGES 73/2022 Art. 21: o licitante só pode ofertar lance inferior ao último por ele ofertado respeitando o intervalo
        var tetoProprio = Math.Round(meuUltimoLance - intervaloMinimo, 2);
        if (valorLance > tetoProprio)
        {
            return new ResultadoLanceDto(
                false,
                $"Seu lance deve ser igual ou inferior a {FormatarMoeda(tetoProprio)} (redução mínima de {FormatarMoeda(intervaloMinimo)} sobre seu último lance).",
                false,
                null);
        }

        decimal menorLanceSala;
        await using (var cmdMin = new MySqlCommand(
            "SELECT MIN(vl_ultimo_lance) FROM tb_disputas_participantes WHERE id_sala = @IdSala;", conn, tx))
        {
            cmdMin.Parameters.AddWithValue("@IdSala", idSala);
            menorLanceSala = Convert.ToDecimal(await cmdMin.ExecuteScalarAsync(ct));
        }

        var tetoLideranca = Math.Round(menorLanceSala - intervaloMinimo, 2);
        if (valorLance <= menorLanceSala && valorLance > tetoLideranca)
        {
            return new ResultadoLanceDto(
                false,
                $"Para cobrir o 1º colocado ({FormatarMoeda(menorLanceSala)}), o lance máximo permitido é {FormatarMoeda(tetoLideranca)}.",
                false,
                null);
        }

        // Verifica regra de prorrogação automática nos instantes finais (Art. 23 IN 73/2022)
        var segRestantes = (dhFimPrevisto - agora).TotalSeconds;
        var acionouProrrogacao = segRestantes <= janelaProrrog;
        var novoFim = acionouProrrogacao ? agora.AddSeconds(duracaoProrrog) : dhFimPrevisto;

        await using (var cmdUpdPart = new MySqlCommand(@"
            UPDATE tb_disputas_participantes
            SET vl_ultimo_lance = @Valor,
                dh_ultimo_lance = @Agora
            WHERE id_participante = @IdPart;", conn, tx))
        {
            cmdUpdPart.Parameters.AddWithValue("@Valor", valorLance);
            cmdUpdPart.Parameters.AddWithValue("@Agora", agora);
            cmdUpdPart.Parameters.AddWithValue("@IdPart", idPart);
            await cmdUpdPart.ExecuteNonQueryAsync(ct);
        }

        await InserirLanceAsync(conn, tx, idSala, idPart, valorLance, origem, acionouProrrogacao, agora, ct);

        if (acionouProrrogacao)
        {
            await using var cmdProrrog = new MySqlCommand(@"
                UPDATE tb_disputas_salas
                SET st_sala = 'EM_PRORROGACAO',
                    dh_fim_previsto = @NovoFim,
                    nr_prorrogacoes = nr_prorrogacoes + 1
                WHERE id_sala = @IdSala;", conn, tx);
            cmdProrrog.Parameters.AddWithValue("@NovoFim", novoFim);
            cmdProrrog.Parameters.AddWithValue("@IdSala", idSala);
            await cmdProrrog.ExecuteNonQueryAsync(ct);

            await InserirMensagemAsync(
                conn, tx, idSala, "PRORROGACAO",
                $"Prorrogação automática acionada (+{duracaoProrrog}s) após lance de {apelido} no valor de {FormatarMoeda(valorLance)}!",
                agora, ct);
        }
        else if (valorLance < menorLanceSala)
        {
            await InserirMensagemAsync(
                conn, tx, idSala, "NOVO_LIDER",
                $"Novo menor lance registrado por {apelido}: {FormatarMoeda(valorLance)}.",
                agora, ct);
        }

        return new ResultadoLanceDto(
            true,
            acionouProrrogacao
                ? $"Lance de {FormatarMoeda(valorLance)} registrado! Sessão prorrogada automaticamente por +{duracaoProrrog}s."
                : $"Lance de {FormatarMoeda(valorLance)} registrado com sucesso.",
            acionouProrrogacao,
            null);
    }

    private async Task<List<long>> FinalizarSalasExpiradasPendentesAsync(MySqlConnection conn, CancellationToken ct)
    {
        var idsVencidas = new List<long>();
        await using (var cmd = new MySqlCommand(@"
            SELECT id_sala
            FROM tb_disputas_salas
            WHERE st_sala IN ('ABERTA', 'EM_PRORROGACAO')
              AND dh_fim_previsto <= UTC_TIMESTAMP();", conn))
        {
            await using var r = await cmd.ExecuteReaderAsync(ct);
            while (await r.ReadAsync(ct))
                idsVencidas.Add(r.GetInt64(0));
        }

        var encerradas = new List<long>();
        foreach (var idSala in idsVencidas)
        {
            await using var tx = await conn.BeginTransactionAsync(ct);
            await using var cmdLock = new MySqlCommand(
                "SELECT st_sala FROM tb_disputas_salas WHERE id_sala = @IdSala FOR UPDATE;", conn, tx);
            cmdLock.Parameters.AddWithValue("@IdSala", idSala);
            var st = (await cmdLock.ExecuteScalarAsync(ct))?.ToString();

            if (st is "ABERTA" or "EM_PRORROGACAO")
            {
                await EncerrarSalaESincronizarFunilInternoAsync(conn, tx, idSala, encerramentoManual: false, ct);
                encerradas.Add(idSala);
            }
            await tx.CommitAsync(ct);
        }

        return encerradas;
    }

    private static async Task EncerrarSalaESincronizarFunilInternoAsync(
        MySqlConnection conn,
        MySqlTransaction tx,
        long idSala,
        bool encerramentoManual,
        CancellationToken ct)
    {
        var agora = DateTime.UtcNow;

        long idLicitacao = 0;
        decimal vlRef = 0m;
        await using (var cmdInfo = new MySqlCommand(
            "SELECT id_licitacao, vl_referencia FROM tb_disputas_salas WHERE id_sala = @IdSala LIMIT 1;",
            conn, tx))
        {
            cmdInfo.Parameters.AddWithValue("@IdSala", idSala);
            await using var r = await cmdInfo.ExecuteReaderAsync(ct);
            if (await r.ReadAsync(ct))
            {
                idLicitacao = r.GetInt64(0);
                vlRef = r.GetDecimal(1);
            }
        }

        var classificados = new List<(int Posicao, long? IdEmpresa, long? IdUsuario, string RazaoSocial, decimal ValorFinal)>();
        await using (var cmdRank = new MySqlCommand(@"
            SELECT id_empresa, id_usuario_operador, nm_razao_social, vl_ultimo_lance
            FROM tb_disputas_participantes
            WHERE id_sala = @IdSala
            ORDER BY vl_ultimo_lance ASC, dh_ultimo_lance ASC, id_participante ASC;", conn, tx))
        {
            cmdRank.Parameters.AddWithValue("@IdSala", idSala);
            await using var r = await cmdRank.ExecuteReaderAsync(ct);
            var pos = 1;
            while (await r.ReadAsync(ct))
            {
                long? idEmp = r.IsDBNull(0) ? null : r.GetInt64(0);
                long? idUsr = r.IsDBNull(1) ? null : r.GetInt64(1);
                classificados.Add((pos++, idEmp, idUsr, r.GetString(2), r.GetDecimal(3)));
            }
        }

        await using (var cmdEnc = new MySqlCommand(@"
            UPDATE tb_disputas_salas
            SET st_sala = 'ENCERRADA',
                fl_funil_sincronizado = 1,
                dh_encerramento = @Agora
            WHERE id_sala = @IdSala;", conn, tx))
        {
            cmdEnc.Parameters.AddWithValue("@Agora", agora);
            cmdEnc.Parameters.AddWithValue("@IdSala", idSala);
            await cmdEnc.ExecuteNonQueryAsync(ct);
        }

        if (classificados.Count > 0)
        {
            var vencedor = classificados[0];
            var econ = vlRef > 0m ? Math.Max(0m, Math.Round(((vlRef - vencedor.ValorFinal) / vlRef) * 100m, 2)) : 0m;
            var sufixoModo = encerramentoManual ? " (encerramento solicitado pelo operador)" : "";

            await InserirMensagemAsync(
                conn, tx, idSala, "ENCERRAMENTO",
                $"Sessão pública encerrada{sufixoModo}! 1º Colocado: {vencedor.RazaoSocial} pelo valor final de {FormatarMoeda(vencedor.ValorFinal)} (economia de {econ.ToString("0.##", CultureInfo.InvariantCulture)}%). Funil atualizado automaticamente.",
                agora, ct);
        }

        // Atualiza AUTOMATICAMENTE o Funil (`tb_acompanhamentos`) de todas as empresas reais participantes!
        foreach (var item in classificados.Where(c => c.IdEmpresa.HasValue && c.IdEmpresa.Value > 0))
        {
            var novoStatusFunil = item.Posicao == 1 ? "GANHOU" : "PERDEU";
            var obs = item.Posicao == 1
                ? $"Venceu o Pregão Sandbox #{idSala} em 1º lugar por {FormatarMoeda(item.ValorFinal)}."
                : $"Pregão Sandbox #{idSala} encerrado na {item.Posicao}ª colocação ({FormatarMoeda(item.ValorFinal)}).";

            await SincronizarFunilAutomaticoAsync(
                conn, tx, item.IdEmpresa!.Value, item.IdUsuario, idLicitacao, novoStatusFunil, obs, ct);
        }
    }

    private static async Task SincronizarFunilAutomaticoAsync(
        MySqlConnection conn,
        MySqlTransaction tx,
        long idEmpresa,
        long? idUsuarioPreferencial,
        long idLicitacao,
        string novoStatus,
        string observacao,
        CancellationToken ct)
    {
        long? idUsuarioValido = idUsuarioPreferencial;
        if (!idUsuarioValido.HasValue || idUsuarioValido.Value <= 0)
        {
            await using var cmdUsr = new MySqlCommand(
                "SELECT id_usuario FROM tb_empresas_usuarios WHERE id_empresa = @IdEmpresa ORDER BY dh_criacao ASC LIMIT 1;",
                conn, tx);
            cmdUsr.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
            var objUsr = await cmdUsr.ExecuteScalarAsync(ct);
            if (objUsr is not null && objUsr != DBNull.Value)
                idUsuarioValido = Convert.ToInt64(objUsr);
        }

        if (!idUsuarioValido.HasValue || idUsuarioValido.Value <= 0)
            return;

        long? idAcomp = null;
        string? statusAnterior = null;

        await using (var cmdBusca = new MySqlCommand(@"
            SELECT id_acompanhamento, st_acompanhamento
            FROM tb_acompanhamentos
            WHERE id_empresa = @IdEmpresa AND id_licitacao = @IdLicitacao
            LIMIT 1;", conn, tx))
        {
            cmdBusca.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
            cmdBusca.Parameters.AddWithValue("@IdLicitacao", idLicitacao);
            await using var r = await cmdBusca.ExecuteReaderAsync(ct);
            if (await r.ReadAsync(ct))
            {
                idAcomp = r.GetInt64(0);
                statusAnterior = r.GetString(1);
            }
        }

        if (idAcomp.HasValue)
        {
            await using var cmdUpd = new MySqlCommand(@"
                UPDATE tb_acompanhamentos
                SET st_acompanhamento = @NovoStatus,
                    dh_atualizacao = UTC_TIMESTAMP()
                WHERE id_acompanhamento = @IdAcomp;", conn, tx);
            cmdUpd.Parameters.AddWithValue("@NovoStatus", novoStatus);
            cmdUpd.Parameters.AddWithValue("@IdAcomp", idAcomp.Value);
            await cmdUpd.ExecuteNonQueryAsync(ct);
        }
        else
        {
            await using var cmdIns = new MySqlCommand(@"
                INSERT INTO tb_acompanhamentos
                    (id_empresa, id_licitacao, id_usuario_criacao, st_acompanhamento, ds_anotacoes)
                VALUES
                    (@IdEmpresa, @IdLicitacao, @IdUsuario, @NovoStatus, @Obs);
                SELECT LAST_INSERT_ID();", conn, tx);
            cmdIns.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
            cmdIns.Parameters.AddWithValue("@IdLicitacao", idLicitacao);
            cmdIns.Parameters.AddWithValue("@IdUsuario", idUsuarioValido.Value);
            cmdIns.Parameters.AddWithValue("@NovoStatus", novoStatus);
            cmdIns.Parameters.AddWithValue("@Obs", observacao);
            idAcomp = Convert.ToInt64(await cmdIns.ExecuteScalarAsync(ct));
        }

        await using var cmdEv = new MySqlCommand(@"
            INSERT INTO tb_acompanhamentos_eventos
                (id_acompanhamento, id_usuario, st_anterior, st_novo, ds_observacao)
            VALUES
                (@IdAcomp, @IdUsuario, @StAnt, @StNovo, @Obs);", conn, tx);
        cmdEv.Parameters.AddWithValue("@IdAcomp", idAcomp.Value);
        cmdEv.Parameters.AddWithValue("@IdUsuario", idUsuarioValido.Value);
        cmdEv.Parameters.AddWithValue("@StAnt", (object?)statusAnterior ?? DBNull.Value);
        cmdEv.Parameters.AddWithValue("@StNovo", novoStatus);
        cmdEv.Parameters.AddWithValue("@Obs", observacao.Length <= 500 ? observacao : observacao[..500]);
        await cmdEv.ExecuteNonQueryAsync(ct);
    }

    private static async Task<List<LicitacaoResumoDto>> ConsultarEditaisAsync(
        MySqlConnection conn, bool apenasVigentes, int limite, CancellationToken ct)
    {
        var whereVigencia = apenasVigentes
            ? @"WHERE (l.dh_fim_propostas IS NULL OR l.dh_fim_propostas >= UTC_TIMESTAMP())
                  AND l.st_situacao NOT LIKE '%Revogad%'
                  AND l.st_situacao NOT LIKE '%Anulad%'
                  AND l.st_situacao NOT LIKE '%Cancelad%'
                  AND l.st_situacao NOT LIKE '%Encerrad%'"
            : "";

        var lista = new List<LicitacaoResumoDto>();
        await using var cmd = new MySqlCommand($@"
            SELECT l.id_licitacao, l.nr_controle_pncp, l.nr_edital, l.nm_modalidade, l.st_situacao,
                   l.ds_objeto, l.vl_estimado, l.sg_uf, l.nm_municipio, l.dh_fim_propostas, l.ds_link_origem,
                   o.nm_razao_social, o.nr_cnpj
            FROM tb_licitacoes l
            INNER JOIN tb_orgaos o ON o.id_orgao = l.id_orgao
            {whereVigencia}
            ORDER BY l.dh_publicacao IS NULL, l.dh_publicacao DESC, l.id_licitacao DESC
            LIMIT @Limite;", conn);
        cmd.Parameters.AddWithValue("@Limite", limite);

        await using var reader = await cmd.ExecuteReaderAsync(ct);
        while (await reader.ReadAsync(ct))
        {
            lista.Add(new LicitacaoResumoDto(
                reader.GetInt64("id_licitacao"),
                reader.GetString("nr_controle_pncp"),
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
                reader.IsDBNull(reader.GetOrdinal("ds_link_origem")) ? null : reader.GetString("ds_link_origem")));
        }

        return lista;
    }

    private static async Task<long> InserirParticipanteAsync(
        MySqlConnection conn,
        MySqlTransaction tx,
        long idSala,
        long? idEmpresa,
        long? idUsuario,
        string apelido,
        string razaoSocial,
        string porte,
        string perfilBot,
        decimal propostaInicial,
        decimal? pisoBot,
        DateTime? proximoTurnoBot,
        CancellationToken ct)
    {
        await using var cmd = new MySqlCommand(@"
            INSERT INTO tb_disputas_participantes
                (id_sala, id_empresa, id_usuario_operador, cd_apelido_anonimo, nm_razao_social, tp_porte,
                 tp_perfil_bot, vl_proposta_inicial, vl_ultimo_lance, vl_piso_oculto_bot, dh_ultimo_lance, dh_proximo_turno_bot)
            VALUES
                (@IdSala, @IdEmpresa, @IdUsuario, @Apelido, @Razao, @Porte,
                 @PerfilBot, @Proposta, @Proposta, @Piso, UTC_TIMESTAMP(3), @ProxTurno);
            SELECT LAST_INSERT_ID();", conn, tx);

        cmd.Parameters.AddWithValue("@IdSala", idSala);
        cmd.Parameters.AddWithValue("@IdEmpresa", (object?)idEmpresa ?? DBNull.Value);
        cmd.Parameters.AddWithValue("@IdUsuario", (object?)idUsuario ?? DBNull.Value);
        cmd.Parameters.AddWithValue("@Apelido", apelido);
        cmd.Parameters.AddWithValue("@Razao", razaoSocial.Length <= 200 ? razaoSocial : razaoSocial[..200]);
        cmd.Parameters.AddWithValue("@Porte", porte);
        cmd.Parameters.AddWithValue("@PerfilBot", perfilBot);
        cmd.Parameters.AddWithValue("@Proposta", propostaInicial);
        cmd.Parameters.AddWithValue("@Piso", (object?)pisoBot ?? DBNull.Value);
        cmd.Parameters.AddWithValue("@ProxTurno", (object?)proximoTurnoBot ?? DBNull.Value);

        return Convert.ToInt64(await cmd.ExecuteScalarAsync(ct));
    }

    private static async Task InserirLanceAsync(
        MySqlConnection conn,
        MySqlTransaction tx,
        long idSala,
        long idParticipante,
        decimal valor,
        string origem,
        bool prorrogou,
        DateTime dhLance,
        CancellationToken ct)
    {
        await using var cmd = new MySqlCommand(@"
            INSERT INTO tb_disputas_lances
                (id_sala, id_participante, vl_lance, tp_origem, fl_acionou_prorrogacao, dh_lance)
            VALUES
                (@IdSala, @IdPart, @Valor, @Origem, @Prorrogou, @Dh);", conn, tx);
        cmd.Parameters.AddWithValue("@IdSala", idSala);
        cmd.Parameters.AddWithValue("@IdPart", idParticipante);
        cmd.Parameters.AddWithValue("@Valor", valor);
        cmd.Parameters.AddWithValue("@Origem", origem);
        cmd.Parameters.AddWithValue("@Prorrogou", prorrogou ? 1 : 0);
        cmd.Parameters.AddWithValue("@Dh", dhLance);
        await cmd.ExecuteNonQueryAsync(ct);
    }

    private static async Task InserirMensagemAsync(
        MySqlConnection conn,
        MySqlTransaction tx,
        long idSala,
        string tipoEvento,
        string mensagem,
        DateTime dh,
        CancellationToken ct)
    {
        await using var cmd = new MySqlCommand(@"
            INSERT INTO tb_disputas_mensagens (id_sala, tp_evento, ds_mensagem, dh_mensagem)
            VALUES (@IdSala, @Tipo, @Msg, @Dh);", conn, tx);
        cmd.Parameters.AddWithValue("@IdSala", idSala);
        cmd.Parameters.AddWithValue("@Tipo", tipoEvento);
        cmd.Parameters.AddWithValue("@Msg", mensagem.Length <= 500 ? mensagem : mensagem[..500]);
        cmd.Parameters.AddWithValue("@Dh", dh);
        await cmd.ExecuteNonQueryAsync(ct);
    }

    private static decimal ValidarPropostaInicial(decimal? propostaInformada, decimal vlRef)
    {
        if (!propostaInformada.HasValue || propostaInformada.Value <= 0m)
            return vlRef;
        return Math.Round(Math.Min(propostaInformada.Value, vlRef), 2);
    }

    private static (string Modo, int DuracaoInicialSeg, int JanelaProrrogSeg, int DuracaoProrrogSeg) ConfigurarTemposModo(string? modo) =>
        (modo ?? "DEMO_90S").Trim().ToUpperInvariant() switch
        {
            "RAPIDO_45S" => ("RAPIDO_45S", 45, 15, 15),
            "OFICIAL_10M" => ("OFICIAL_10M", 600, 120, 120),
            _ => ("DEMO_90S", 90, 20, 20)
        };

    private static string FormatarMoeda(decimal valor) =>
        valor.ToString("C2", new CultureInfo("pt-BR"));
}
