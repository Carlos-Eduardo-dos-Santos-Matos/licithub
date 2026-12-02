using System.Globalization;
using MySqlConnector;

namespace licithub_api_empresas.Disputa.Robo;

public sealed class RoboRepository
{
    private readonly string _connectionString;
    private readonly IPortalDisputaConnector _connector;
    private readonly DisputaEventBus _eventBus;

    public RoboRepository(
        IConfiguration configuration,
        IPortalDisputaConnector connector,
        DisputaEventBus eventBus)
    {
        _connectionString = configuration.GetConnectionString("DefaultConnection")
            ?? throw new InvalidOperationException("ConnectionStrings:DefaultConnection não configurada.");
        _connector = connector;
        _eventBus = eventBus;
    }

    public async Task GarantirTabelasRoboAsync()
    {
        await using var conn = new MySqlConnection(_connectionString);
        await conn.OpenAsync();

        await using var cmd = new MySqlCommand(@"
            CREATE TABLE IF NOT EXISTS tb_robo_configuracoes (
              id_robo_config BIGINT NOT NULL AUTO_INCREMENT,
              id_sala BIGINT NOT NULL,
              id_empresa BIGINT NOT NULL,
              id_usuario_configurador BIGINT NULL,
              fl_ativo TINYINT(1) NOT NULL DEFAULT 0,
              fl_kill_switch TINYINT(1) NOT NULL DEFAULT 0,
              tp_modo_execucao VARCHAR(20) NOT NULL DEFAULT 'AUTOMATICO',
              tp_estrategia VARCHAR(20) NOT NULL DEFAULT 'EQUILIBRADA',
              vl_piso_minimo DECIMAL(15,2) NOT NULL,
              tp_degrau VARCHAR(25) NOT NULL DEFAULT 'INTERVALO_EDITAL',
              vl_degrau DECIMAL(15,2) NOT NULL DEFAULT 0.00,
              nr_cooldown_s INT NOT NULL DEFAULT 4,
              pc_limite_queda_unica DECIMAL(6,2) NOT NULL DEFAULT 5.00,
              nr_max_lances INT NOT NULL DEFAULT 30,
              qt_lances_enviados INT NOT NULL DEFAULT 0,
              vl_lance_sugerido_pendente DECIMAL(15,2) NULL,
              ds_motivo_sugestao VARCHAR(350) NULL,
              st_ultimo_status VARCHAR(40) NOT NULL DEFAULT 'PAUSADO',
              nr_ultimo_score INT NOT NULL DEFAULT 0,
              dh_ultimo_lance_robo DATETIME NULL,
              dh_ultima_avaliacao DATETIME NULL,
              dh_atualizacao DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
              PRIMARY KEY (id_robo_config),
              UNIQUE KEY uq_robo_sala_empresa (id_sala, id_empresa),
              KEY ix_robo_ativo_sala (fl_ativo, fl_kill_switch, id_sala)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

            CREATE TABLE IF NOT EXISTS tb_robo_auditoria (
              id_robo_auditoria BIGINT NOT NULL AUTO_INCREMENT,
              id_sala BIGINT NOT NULL,
              id_empresa BIGINT NOT NULL,
              tp_decisao VARCHAR(40) NOT NULL,
              vl_menor_lance_sala DECIMAL(15,2) NOT NULL,
              vl_lance_calculado DECIMAL(15,2) NULL,
              vl_piso_configurado DECIMAL(15,2) NOT NULL,
              nr_score_ponderado INT NOT NULL DEFAULT 0,
              ds_justificativa VARCHAR(400) NOT NULL,
              dh_ocorrencia DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
              PRIMARY KEY (id_robo_auditoria),
              KEY ix_robo_auditoria_sala_emp (id_sala, id_empresa, id_robo_auditoria DESC)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;", conn);

        await cmd.ExecuteNonQueryAsync();
    }

    public async Task<EstadoRoboEmpresaDto> ObterEstadoRoboAsync(
        long idSala,
        long idEmpresa,
        CancellationToken ct = default)
    {
        await using var conn = new MySqlConnection(_connectionString);
        await conn.OpenAsync(ct);

        var auditoria = await ListarAuditoriaInternaAsync(conn, idSala, idEmpresa, ct);

        await using var cmd = new MySqlCommand(@"
            SELECT fl_ativo, fl_kill_switch, tp_modo_execucao, tp_estrategia, vl_piso_minimo,
                   tp_degrau, vl_degrau, nr_cooldown_s, pc_limite_queda_unica, nr_max_lances,
                   qt_lances_enviados, vl_lance_sugerido_pendente, ds_motivo_sugestao,
                   st_ultimo_status, nr_ultimo_score, dh_ultima_avaliacao
            FROM tb_robo_configuracoes
            WHERE id_sala = @IdSala AND id_empresa = @IdEmpresa
            LIMIT 1;", conn);
        cmd.Parameters.AddWithValue("@IdSala", idSala);
        cmd.Parameters.AddWithValue("@IdEmpresa", idEmpresa);

        await using var r = await cmd.ExecuteReaderAsync(ct);
        if (!await r.ReadAsync(ct))
        {
            var sala = await _connector.ObterEstadoSalaAsync(idSala, idEmpresa, ct);
            var pisoSugerido = sala is not null ? Math.Round(sala.ValorReferencia * 0.85m, 2) : 0m;
            return new EstadoRoboEmpresaDto(
                idSala, false, false, false, "AUTOMATICO", "EQUILIBRADA",
                pisoSugerido, "INTERVALO_EDITAL", 0m, 4, 5.0m, 30, 0,
                null, null, "NAO_CONFIGURADO", 0, null, auditoria);
        }

        return new EstadoRoboEmpresaDto(
            idSala,
            true,
            r.GetBoolean("fl_ativo"),
            r.GetBoolean("fl_kill_switch"),
            r.GetString("tp_modo_execucao"),
            r.GetString("tp_estrategia"),
            r.GetDecimal("vl_piso_minimo"),
            r.GetString("tp_degrau"),
            r.GetDecimal("vl_degrau"),
            r.GetInt32("nr_cooldown_s"),
            r.GetDecimal("pc_limite_queda_unica"),
            r.GetInt32("nr_max_lances"),
            r.GetInt32("qt_lances_enviados"),
            r.IsDBNull(r.GetOrdinal("vl_lance_sugerido_pendente")) ? null : r.GetDecimal("vl_lance_sugerido_pendente"),
            r.IsDBNull(r.GetOrdinal("ds_motivo_sugestao")) ? null : r.GetString("ds_motivo_sugestao"),
            r.GetString("st_ultimo_status"),
            r.GetInt32("nr_ultimo_score"),
            r.IsDBNull(r.GetOrdinal("dh_ultima_avaliacao")) ? null : r.GetDateTime("dh_ultima_avaliacao"),
            auditoria);
    }

    public async Task<EstadoRoboEmpresaDto> SalvarConfiguracaoAsync(
        long idSala,
        long idEmpresa,
        long idUsuario,
        ConfigurarRoboRequest req,
        CancellationToken ct = default)
    {
        if (req.ValorPisoMinimo <= 0m)
            throw new ArgumentException("Informe um valor de Piso Mínimo (Stop-Loss) maior que zero.");

        var modo = req.ModoExecucao?.Trim().ToUpperInvariant() == "ASSISTIDO" ? "ASSISTIDO" : "AUTOMATICO";
        var estrategia = req.Estrategia?.Trim().ToUpperInvariant() switch
        {
            "AGRESSIVA" => "AGRESSIVA",
            "CONSERVADORA" => "CONSERVADORA",
            _ => "EQUILIBRADA"
        };
        var tipoDegrau = req.TipoDegrau?.Trim().ToUpperInvariant() switch
        {
            "FIXO" => "FIXO",
            "PERCENTUAL" => "PERCENTUAL",
            _ => "INTERVALO_EDITAL"
        };

        var cooldown = Math.Clamp(req.CooldownSegundos, 2, 60);
        var limiteQueda = Math.Clamp(req.LimiteQuedaUnicaPercentual, 0.5m, 50m);
        var maxLances = Math.Clamp(req.MaxLancesSessao, 1, 200);
        var statusInicial = req.Ativo ? "ATIVO_MONITORANDO" : "PAUSADO";

        var sala = await _connector.ObterEstadoSalaAsync(idSala, idEmpresa, ct);
        var menorAtual = sala?.MenorLanceAtual ?? req.ValorPisoMinimo;

        await using var conn = new MySqlConnection(_connectionString);
        await conn.OpenAsync(ct);

        await using (var cmd = new MySqlCommand(@"
            INSERT INTO tb_robo_configuracoes
                (id_sala, id_empresa, id_usuario_configurador, fl_ativo, fl_kill_switch,
                 tp_modo_execucao, tp_estrategia, vl_piso_minimo, tp_degrau, vl_degrau,
                 nr_cooldown_s, pc_limite_queda_unica, nr_max_lances, st_ultimo_status,
                 vl_lance_sugerido_pendente, ds_motivo_sugestao)
            VALUES
                (@IdSala, @IdEmpresa, @IdUsuario, @Ativo, 0,
                 @Modo, @Estrategia, @Piso, @TpDegrau, @VlDegrau,
                 @Cooldown, @LimQueda, @MaxLances, @Status, NULL, NULL)
            ON DUPLICATE KEY UPDATE
                id_usuario_configurador = VALUES(id_usuario_configurador),
                fl_ativo = VALUES(fl_ativo),
                fl_kill_switch = IF(VALUES(fl_ativo) = 1, 0, fl_kill_switch),
                tp_modo_execucao = VALUES(tp_modo_execucao),
                tp_estrategia = VALUES(tp_estrategia),
                vl_piso_minimo = VALUES(vl_piso_minimo),
                tp_degrau = VALUES(tp_degrau),
                vl_degrau = VALUES(vl_degrau),
                nr_cooldown_s = VALUES(nr_cooldown_s),
                pc_limite_queda_unica = VALUES(pc_limite_queda_unica),
                nr_max_lances = VALUES(nr_max_lances),
                st_ultimo_status = VALUES(st_ultimo_status),
                vl_lance_sugerido_pendente = NULL,
                ds_motivo_sugestao = NULL;", conn))
        {
            cmd.Parameters.AddWithValue("@IdSala", idSala);
            cmd.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
            cmd.Parameters.AddWithValue("@IdUsuario", idUsuario);
            cmd.Parameters.AddWithValue("@Ativo", req.Ativo ? 1 : 0);
            cmd.Parameters.AddWithValue("@Modo", modo);
            cmd.Parameters.AddWithValue("@Estrategia", estrategia);
            cmd.Parameters.AddWithValue("@Piso", Math.Round(req.ValorPisoMinimo, 2));
            cmd.Parameters.AddWithValue("@TpDegrau", tipoDegrau);
            cmd.Parameters.AddWithValue("@VlDegrau", Math.Max(0m, Math.Round(req.ValorDegrau, 2)));
            cmd.Parameters.AddWithValue("@Cooldown", cooldown);
            cmd.Parameters.AddWithValue("@LimQueda", limiteQueda);
            cmd.Parameters.AddWithValue("@MaxLances", maxLances);
            cmd.Parameters.AddWithValue("@Status", statusInicial);
            await cmd.ExecuteNonQueryAsync(ct);
        }

        var detalhe = req.Ativo
            ? $"Robô ATIVADO ({modo} • {estrategia}) com Stop-Loss em {FormatarMoeda(req.ValorPisoMinimo)} e trava de queda brusca em {limiteQueda.ToString("0.##", CultureInfo.InvariantCulture)}%."
            : $"Robô PAUSADO pelo operador (Stop-Loss configurado: {FormatarMoeda(req.ValorPisoMinimo)}).";

        await InserirAuditoriaAsync(conn, idSala, idEmpresa, "CONFIGURACAO_ATUALIZADA", menorAtual, null, req.ValorPisoMinimo, 0, detalhe, ct);

        return await ObterEstadoRoboAsync(idSala, idEmpresa, ct);
    }

    public async Task<EstadoRoboEmpresaDto> AcionarKillSwitchAsync(
        long idSala,
        long idEmpresa,
        CancellationToken ct = default)
    {
        var sala = await _connector.ObterEstadoSalaAsync(idSala, idEmpresa, ct);
        var menorAtual = sala?.MenorLanceAtual ?? 0m;

        await using var conn = new MySqlConnection(_connectionString);
        await conn.OpenAsync(ct);

        decimal pisoAtual = 0m;
        await using (var cmdGet = new MySqlCommand(
            "SELECT vl_piso_minimo FROM tb_robo_configuracoes WHERE id_sala = @IdSala AND id_empresa = @IdEmpresa LIMIT 1;", conn))
        {
            cmdGet.Parameters.AddWithValue("@IdSala", idSala);
            cmdGet.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
            var obj = await cmdGet.ExecuteScalarAsync(ct);
            if (obj is not null && obj != DBNull.Value)
                pisoAtual = Convert.ToDecimal(obj);
        }

        await using (var cmd = new MySqlCommand(@"
            UPDATE tb_robo_configuracoes
            SET fl_ativo = 0,
                fl_kill_switch = 1,
                st_ultimo_status = 'KILL_SWITCH',
                vl_lance_sugerido_pendente = NULL,
                ds_motivo_sugestao = NULL
            WHERE id_sala = @IdSala AND id_empresa = @IdEmpresa;", conn))
        {
            cmd.Parameters.AddWithValue("@IdSala", idSala);
            cmd.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
            await cmd.ExecuteNonQueryAsync(ct);
        }

        await InserirAuditoriaAsync(
            conn, idSala, idEmpresa, "KILL_SWITCH_ACIONADO", menorAtual, null, pisoAtual, 0,
            "PARADA DE EMERGÊNCIA (Kill Switch) acionada pelo usuário: robô desligado imediatamente e sugestões pendentes canceladas.",
            ct);

        return await ObterEstadoRoboAsync(idSala, idEmpresa, ct);
    }

    public async Task<(ResultadoLanceDto Resultado, EstadoRoboEmpresaDto EstadoRobo)> AprovarSugestaoAssistidaAsync(
        long idSala,
        long idEmpresa,
        long idUsuario,
        CancellationToken ct = default)
    {
        await using var conn = new MySqlConnection(_connectionString);
        await conn.OpenAsync(ct);

        decimal? valorPendente = null;
        decimal piso = 0m;
        await using (var cmd = new MySqlCommand(@"
            SELECT vl_lance_sugerido_pendente, vl_piso_minimo
            FROM tb_robo_configuracoes
            WHERE id_sala = @IdSala AND id_empresa = @IdEmpresa
            LIMIT 1;", conn))
        {
            cmd.Parameters.AddWithValue("@IdSala", idSala);
            cmd.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
            await using var r = await cmd.ExecuteReaderAsync(ct);
            if (await r.ReadAsync(ct))
            {
                valorPendente = r.IsDBNull(0) ? null : r.GetDecimal(0);
                piso = r.GetDecimal(1);
            }
        }

        if (!valorPendente.HasValue || valorPendente.Value <= 0m)
        {
            var estSem = await ObterEstadoRoboAsync(idSala, idEmpresa, ct);
            return (new ResultadoLanceDto(false, "Não há sugestão pendente do robô para aprovar.", false, null), estSem);
        }

        var resultado = await _connector.EnviarLanceAsync(
            new ComandoEnviarLance(idSala, idEmpresa, idUsuario, valorPendente.Value, "ROBO_CLIENTE"), ct);

        await using (var cmdUpd = new MySqlCommand(@"
            UPDATE tb_robo_configuracoes
            SET vl_lance_sugerido_pendente = NULL,
                ds_motivo_sugestao = NULL,
                qt_lances_enviados = qt_lances_enviados + @Inc,
                dh_ultimo_lance_robo = IF(@Inc = 1, UTC_TIMESTAMP(), dh_ultimo_lance_robo),
                st_ultimo_status = @St
            WHERE id_sala = @IdSala AND id_empresa = @IdEmpresa;", conn))
        {
            cmdUpd.Parameters.AddWithValue("@Inc", resultado.Aceito ? 1 : 0);
            cmdUpd.Parameters.AddWithValue("@St", resultado.Aceito ? "LANCE_APROVADO" : "ERRO_ENVIO");
            cmdUpd.Parameters.AddWithValue("@IdSala", idSala);
            cmdUpd.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
            await cmdUpd.ExecuteNonQueryAsync(ct);
        }

        await InserirAuditoriaAsync(
            conn, idSala, idEmpresa,
            resultado.Aceito ? "LANCE_ENVIADO" : "ERRO_ENVIO",
            resultado.SalaAtualizada?.MenorLanceAtual ?? valorPendente.Value,
            valorPendente.Value,
            piso,
            100,
            resultado.Aceito
                ? $"Sugestão do Robô APROVADA pelo operador e enviada ({FormatarMoeda(valorPendente.Value)})."
                : $"Falha ao enviar sugestão aprovada: {resultado.Mensagem}",
            ct);

        var estadoAtualizado = await ObterEstadoRoboAsync(idSala, idEmpresa, ct);
        return (resultado, estadoAtualizado);
    }

    public async Task ProcessarCicloRobosAtivosAsync(CancellationToken ct)
    {
        await using var conn = new MySqlConnection(_connectionString);
        await conn.OpenAsync(ct);

        var ativos = new List<RoboConfiguracaoInterna>();
        await using (var cmd = new MySqlCommand(@"
            SELECT r.id_robo_config, r.id_sala, r.id_empresa, COALESCE(r.id_usuario_configurador, 0) AS id_usr,
                   r.fl_ativo, r.fl_kill_switch, r.tp_modo_execucao, r.tp_estrategia, r.vl_piso_minimo,
                   r.tp_degrau, r.vl_degrau, r.nr_cooldown_s, r.pc_limite_queda_unica, r.nr_max_lances,
                   r.qt_lances_enviados, r.vl_lance_sugerido_pendente, r.st_ultimo_status, r.dh_ultimo_lance_robo
            FROM tb_robo_configuracoes r
            INNER JOIN tb_disputas_salas s ON s.id_sala = r.id_sala
            WHERE r.fl_ativo = 1
              AND r.fl_kill_switch = 0
              AND s.st_sala IN ('ABERTA', 'EM_PRORROGACAO')
              AND s.dh_fim_previsto > UTC_TIMESTAMP();", conn))
        {
            await using var r = await cmd.ExecuteReaderAsync(ct);
            while (await r.ReadAsync(ct))
            {
                ativos.Add(new RoboConfiguracaoInterna(
                    r.GetInt64("id_robo_config"),
                    r.GetInt64("id_sala"),
                    r.GetInt64("id_empresa"),
                    r.GetInt64("id_usr"),
                    r.GetBoolean("fl_ativo"),
                    r.GetBoolean("fl_kill_switch"),
                    r.GetString("tp_modo_execucao"),
                    r.GetString("tp_estrategia"),
                    r.GetDecimal("vl_piso_minimo"),
                    r.GetString("tp_degrau"),
                    r.GetDecimal("vl_degrau"),
                    r.GetInt32("nr_cooldown_s"),
                    r.GetDecimal("pc_limite_queda_unica"),
                    r.GetInt32("nr_max_lances"),
                    r.GetInt32("qt_lances_enviados"),
                    r.IsDBNull(r.GetOrdinal("vl_lance_sugerido_pendente")) ? null : r.GetDecimal("vl_lance_sugerido_pendente"),
                    r.GetString("st_ultimo_status"),
                    r.IsDBNull(r.GetOrdinal("dh_ultimo_lance_robo")) ? null : r.GetDateTime("dh_ultimo_lance_robo")));
            }
        }

        var agora = DateTime.UtcNow;

        // Avalia cada empresa em isolamento absoluto (anti-conluio)
        foreach (var cfg in ativos)
        {
            var sala = await _connector.ObterEstadoSalaAsync(cfg.IdSala, cfg.IdEmpresa, ct);
            if (sala is null) continue;

            var decisao = MotorDecisaoRobo.Avaliar(sala, cfg, agora);

            switch (decisao.Acao)
            {
                case AcaoMotorRobo.AguardarSilencioso:
                    await AtualizarStatusAvaliacaoAsync(conn, cfg.IdRoboConfig, decisao.StatusResumo, decisao.ScorePonderado, ct);
                    break;

                case AcaoMotorRobo.EnviarLanceAutomatico when decisao.ValorLanceCalculado.HasValue:
                    var envio = await _connector.EnviarLanceAsync(
                        new ComandoEnviarLance(
                            cfg.IdSala, cfg.IdEmpresa, cfg.IdUsuarioConfigurador,
                            decisao.ValorLanceCalculado.Value, "ROBO_CLIENTE"),
                        ct);

                    await using (var cmdUpd = new MySqlCommand(@"
                        UPDATE tb_robo_configuracoes
                        SET qt_lances_enviados = qt_lances_enviados + @Inc,
                            dh_ultimo_lance_robo = IF(@Inc = 1, UTC_TIMESTAMP(), dh_ultimo_lance_robo),
                            st_ultimo_status = @St,
                            nr_ultimo_score = @Score,
                            dh_ultima_avaliacao = UTC_TIMESTAMP(),
                            vl_lance_sugerido_pendente = NULL,
                            ds_motivo_sugestao = NULL
                        WHERE id_robo_config = @IdCfg;", conn))
                    {
                        cmdUpd.Parameters.AddWithValue("@Inc", envio.Aceito ? 1 : 0);
                        cmdUpd.Parameters.AddWithValue("@St", envio.Aceito ? "LANCE_ENVIADO" : "ERRO_ENVIO");
                        cmdUpd.Parameters.AddWithValue("@Score", decisao.ScorePonderado);
                        cmdUpd.Parameters.AddWithValue("@IdCfg", cfg.IdRoboConfig);
                        await cmdUpd.ExecuteNonQueryAsync(ct);
                    }

                    await InserirAuditoriaAsync(
                        conn, cfg.IdSala, cfg.IdEmpresa,
                        envio.Aceito ? "LANCE_ENVIADO" : "ERRO_ENVIO",
                        sala.MenorLanceAtual, decisao.ValorLanceCalculado, cfg.ValorPisoMinimo, decisao.ScorePonderado,
                        envio.Aceito ? decisao.Justificativa : $"{decisao.Justificativa} | Rejeitado pela sala: {envio.Mensagem}",
                        ct);
                    break;

                case AcaoMotorRobo.ProporSugestaoAssistida when decisao.ValorLanceCalculado.HasValue:
                case AcaoMotorRobo.BloquearQuedaBrusca when decisao.ValorLanceCalculado.HasValue:
                    if (cfg.LanceSugeridoPendente != decisao.ValorLanceCalculado)
                    {
                        await using var cmdSug = new MySqlCommand(@"
                            UPDATE tb_robo_configuracoes
                            SET vl_lance_sugerido_pendente = @Sug,
                                ds_motivo_sugestao = @Motivo,
                                st_ultimo_status = @St,
                                nr_ultimo_score = @Score,
                                dh_ultima_avaliacao = UTC_TIMESTAMP()
                            WHERE id_robo_config = @IdCfg;", conn);
                        cmdSug.Parameters.AddWithValue("@Sug", decisao.ValorLanceCalculado.Value);
                        cmdSug.Parameters.AddWithValue("@Motivo", Truncar(decisao.Justificativa, 350));
                        cmdSug.Parameters.AddWithValue("@St", decisao.StatusResumo);
                        cmdSug.Parameters.AddWithValue("@Score", decisao.ScorePonderado);
                        cmdSug.Parameters.AddWithValue("@IdCfg", cfg.IdRoboConfig);
                        await cmdSug.ExecuteNonQueryAsync(ct);

                        var tipoAud = decisao.Acao == AcaoMotorRobo.BloquearQuedaBrusca
                            ? "BLOQUEADO_QUEDA_BRUSCA"
                            : "SUGESTAO_ASSISTIDA";

                        await InserirAuditoriaAsync(
                            conn, cfg.IdSala, cfg.IdEmpresa, tipoAud,
                            sala.MenorLanceAtual, decisao.ValorLanceCalculado, cfg.ValorPisoMinimo, decisao.ScorePonderado,
                            decisao.Justificativa, ct);

                        _eventBus.Publicar(cfg.IdSala, "ROBO_ATUALIZADO");
                    }
                    break;

                case AcaoMotorRobo.BloquearPisoMinimo:
                case AcaoMotorRobo.BloquearLimiteLances:
                    var tpBloq = decisao.Acao == AcaoMotorRobo.BloquearPisoMinimo
                        ? "BLOQUEADO_PISO_MINIMO"
                        : "BLOQUEADO_LIMITE_LANCES";

                    await using (var cmdPausa = new MySqlCommand(@"
                        UPDATE tb_robo_configuracoes
                        SET fl_ativo = 0,
                            st_ultimo_status = @St,
                            nr_ultimo_score = 0,
                            dh_ultima_avaliacao = UTC_TIMESTAMP()
                        WHERE id_robo_config = @IdCfg;", conn))
                    {
                        cmdPausa.Parameters.AddWithValue("@St", decisao.StatusResumo);
                        cmdPausa.Parameters.AddWithValue("@IdCfg", cfg.IdRoboConfig);
                        await cmdPausa.ExecuteNonQueryAsync(ct);
                    }

                    await InserirAuditoriaAsync(
                        conn, cfg.IdSala, cfg.IdEmpresa, tpBloq,
                        sala.MenorLanceAtual, decisao.ValorLanceCalculado, cfg.ValorPisoMinimo, 0,
                        decisao.Justificativa, ct);

                    _eventBus.Publicar(cfg.IdSala, "ROBO_ATUALIZADO");
                    break;
            }
        }
    }

    private static async Task AtualizarStatusAvaliacaoAsync(
        MySqlConnection conn, long idCfg, string status, int score, CancellationToken ct)
    {
        await using var cmd = new MySqlCommand(@"
            UPDATE tb_robo_configuracoes
            SET st_ultimo_status = @St,
                nr_ultimo_score = @Score,
                dh_ultima_avaliacao = UTC_TIMESTAMP()
            WHERE id_robo_config = @IdCfg;", conn);
        cmd.Parameters.AddWithValue("@St", status);
        cmd.Parameters.AddWithValue("@Score", score);
        cmd.Parameters.AddWithValue("@IdCfg", idCfg);
        await cmd.ExecuteNonQueryAsync(ct);
    }

    private static async Task InserirAuditoriaAsync(
        MySqlConnection conn,
        long idSala,
        long idEmpresa,
        string decisao,
        decimal menorSala,
        decimal? lanceCalc,
        decimal piso,
        int score,
        string justificativa,
        CancellationToken ct)
    {
        await using var cmd = new MySqlCommand(@"
            INSERT INTO tb_robo_auditoria
                (id_sala, id_empresa, tp_decisao, vl_menor_lance_sala, vl_lance_calculado,
                 vl_piso_configurado, nr_score_ponderado, ds_justificativa)
            VALUES
                (@IdSala, @IdEmp, @Dec, @Menor, @Calc, @Piso, @Score, @Just);", conn);
        cmd.Parameters.AddWithValue("@IdSala", idSala);
        cmd.Parameters.AddWithValue("@IdEmp", idEmpresa);
        cmd.Parameters.AddWithValue("@Dec", decisao);
        cmd.Parameters.AddWithValue("@Menor", menorSala);
        cmd.Parameters.AddWithValue("@Calc", (object?)lanceCalc ?? DBNull.Value);
        cmd.Parameters.AddWithValue("@Piso", piso);
        cmd.Parameters.AddWithValue("@Score", score);
        cmd.Parameters.AddWithValue("@Just", Truncar(justificativa, 400));
        await cmd.ExecuteNonQueryAsync(ct);
    }

    private static async Task<List<EventoAuditoriaRoboDto>> ListarAuditoriaInternaAsync(
        MySqlConnection conn, long idSala, long idEmpresa, CancellationToken ct)
    {
        var lista = new List<EventoAuditoriaRoboDto>();
        await using var cmd = new MySqlCommand(@"
            SELECT id_robo_auditoria, tp_decisao, vl_menor_lance_sala, vl_lance_calculado,
                   vl_piso_configurado, nr_score_ponderado, ds_justificativa, dh_ocorrencia
            FROM tb_robo_auditoria
            WHERE id_sala = @IdSala AND id_empresa = @IdEmpresa
            ORDER BY id_robo_auditoria DESC
            LIMIT 30;", conn);
        cmd.Parameters.AddWithValue("@IdSala", idSala);
        cmd.Parameters.AddWithValue("@IdEmpresa", idEmpresa);

        await using var r = await cmd.ExecuteReaderAsync(ct);
        while (await r.ReadAsync(ct))
        {
            lista.Add(new EventoAuditoriaRoboDto(
                r.GetInt64("id_robo_auditoria"),
                r.GetString("tp_decisao"),
                r.GetDecimal("vl_menor_lance_sala"),
                r.IsDBNull(r.GetOrdinal("vl_lance_calculado")) ? null : r.GetDecimal("vl_lance_calculado"),
                r.GetDecimal("vl_piso_configurado"),
                r.GetInt32("nr_score_ponderado"),
                r.GetString("ds_justificativa"),
                r.GetDateTime("dh_ocorrencia")));
        }
        return lista;
    }

    private static string Truncar(string s, int max) =>
        s.Length <= max ? s : s[..max];

    private static string FormatarMoeda(decimal v) =>
        v.ToString("C2", new CultureInfo("pt-BR"));
}
