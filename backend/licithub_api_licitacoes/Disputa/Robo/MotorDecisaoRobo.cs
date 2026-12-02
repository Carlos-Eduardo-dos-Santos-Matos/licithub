using System.Globalization;

namespace licithub_api_empresas.Disputa.Robo;

/// <summary>
/// Motor determinístico e auditável de Pesos e Contrapesos do Robô Automático de Lances.
/// Opera estritamente sobre os dados públicos da sala + a configuração privada da própria empresa.
/// </summary>
public static class MotorDecisaoRobo
{
    public static ResultadoAvaliacaoMotor Avaliar(
        EstadoSalaDisputaDto sala,
        RoboConfiguracaoInterna cfg,
        DateTime agoraUtc)
    {
        // =====================================================================
        // CAMADA 1 — CONTRAPESOS RÍGIDOS (GUARDRAILS DE SEGURANÇA)
        // =====================================================================
        if (cfg.KillSwitchAcionado)
        {
            return new ResultadoAvaliacaoMotor(
                AcaoMotorRobo.AguardarSilencioso, null, 0, "KILL_SWITCH",
                "Parada de emergência (Kill Switch) ativa.");
        }

        if (!cfg.Ativo || sala.StatusSala is not ("ABERTA" or "EM_PRORROGACAO"))
        {
            return new ResultadoAvaliacaoMotor(
                AcaoMotorRobo.AguardarSilencioso, null, 0,
                sala.StatusSala == "ENCERRADA" ? "SALA_ENCERRADA" : "PAUSADO",
                "Robô pausado ou sessão encerrada.");
        }

        if (sala.MinhaPosicao == 1)
        {
            return new ResultadoAvaliacaoMotor(
                AcaoMotorRobo.AguardarSilencioso, null, 100, "LIDERANDO",
                $"Empresa já lidera em 1º lugar ({FormatarMoeda(sala.MenorLanceAtual)}). Aguardando concorrentes.");
        }

        if (cfg.LancesEnviados >= cfg.MaxLancesSessao)
        {
            return new ResultadoAvaliacaoMotor(
                AcaoMotorRobo.BloquearLimiteLances, null, 0, "LIMITE_LANCES",
                $"Trava de segurança: limite máximo de {cfg.MaxLancesSessao} lances automáticos atingido nesta sessão.");
        }

        if (cfg.UltimoLanceRoboUtc.HasValue &&
            (agoraUtc - cfg.UltimoLanceRoboUtc.Value).TotalSeconds < Math.Max(2, cfg.CooldownSegundos))
        {
            return new ResultadoAvaliacaoMotor(
                AcaoMotorRobo.AguardarSilencioso, null, 0, "COOLDOWN",
                $"Respeitando intervalo de segurança (cooldown de {cfg.CooldownSegundos}s).");
        }

        // Calcula o valor candidato respeitando obrigatoriamente o intervalo mínimo do edital (IN SEGES 73/2022)
        var degrauEfetivo = CalcularDegrauEfetivo(sala, cfg);
        var valorCandidato = Math.Round(sala.MenorLanceAtual - degrauEfetivo, 2);

        // Garante também redução mínima sobre o próprio último lance (Art. 21 IN 73/2022)
        if (sala.MeuUltimoLance.HasValue)
        {
            var tetoProprio = Math.Round(sala.MeuUltimoLance.Value - sala.IntervaloMinimo, 2);
            if (valorCandidato > tetoProprio)
                valorCandidato = tetoProprio;
        }

        // Se o degrau personalizado ficaria abaixo do piso, tenta cobrir usando exatamente o intervalo mínimo do edital
        if (valorCandidato < cfg.ValorPisoMinimo)
        {
            var tentativaMinima = Math.Round(sala.MenorLanceAtual - sala.IntervaloMinimo, 2);
            if (tentativaMinima >= cfg.ValorPisoMinimo &&
                (!sala.MeuUltimoLance.HasValue || tentativaMinima <= sala.MeuUltimoLance.Value - sala.IntervaloMinimo))
            {
                valorCandidato = tentativaMinima;
            }
        }

        // TRAVA 4 — STOP-LOSS (PISO MÍNIMO INEGOCIÁVEL)
        if (valorCandidato < cfg.ValorPisoMinimo || valorCandidato <= 0m)
        {
            return new ResultadoAvaliacaoMotor(
                AcaoMotorRobo.BloquearPisoMinimo,
                valorCandidato,
                0,
                "BLOQUEADO_PISO",
                $"STOP-LOSS acionado: menor lance atual ({FormatarMoeda(sala.MenorLanceAtual)}) exigiria lance de {FormatarMoeda(valorCandidato)}, abaixo do piso mínimo inegociável de {FormatarMoeda(cfg.ValorPisoMinimo)}. Robô pausado automaticamente.");
        }

        // TRAVA 5 — CIRCUIT BREAKER DE QUEDA BRUSCA ANÔMALA (contra lance inexequível / erro de digitação)
        var baseComparacao = sala.MeuUltimoLance ?? sala.ValorReferencia;
        var quedaExigidaPct = sala.ValorReferencia > 0m
            ? Math.Max(0m, Math.Round(((baseComparacao - valorCandidato) / sala.ValorReferencia) * 100m, 2))
            : 0m;

        if (cfg.LimiteQuedaUnicaPercentual > 0m && quedaExigidaPct > cfg.LimiteQuedaUnicaPercentual)
        {
            return new ResultadoAvaliacaoMotor(
                AcaoMotorRobo.BloquearQuedaBrusca,
                valorCandidato,
                30,
                "BLOQUEADO_QUEDA_BRUSCA",
                $"Trava de queda brusca: cobrir o líder exigiria corte único de {quedaExigidaPct.ToString("0.##", CultureInfo.InvariantCulture)}% (acima do limite de {cfg.LimiteQuedaUnicaPercentual.ToString("0.##", CultureInfo.InvariantCulture)}%). Aguardando aprovação humana.");
        }

        // =====================================================================
        // CAMADA 2 — PESOS DE ESTRATÉGIA (TEMPO 40% • MARGEM 35% • DISTÂNCIA 25%)
        // =====================================================================
        var emProrrogacaoOuCritico = sala.StatusSala == "EM_PRORROGACAO" ||
                                     sala.SegundosRestantes <= sala.JanelaProrrogacaoSegundos;

        var pesoTempo = CalcularPesoTempo(sala);
        var pesoMargem = CalcularPesoMargem(sala.ValorReferencia, valorCandidato, cfg.ValorPisoMinimo);
        var pesoDistancia = CalcularPesoDistancia(sala.ValorReferencia, baseComparacao, sala.MenorLanceAtual);

        var scorePonderado = (int)Math.Round(
            (0.40 * pesoTempo) + (0.35 * pesoMargem) + (0.25 * pesoDistancia));
        scorePonderado = Math.Clamp(scorePonderado, 1, 100);

        var estrategia = (cfg.Estrategia ?? "EQUILIBRADA").Trim().ToUpperInvariant();
        if (estrategia == "CONSERVADORA" && !emProrrogacaoOuCritico && sala.SegundosRestantes > 30)
        {
            return new ResultadoAvaliacaoMotor(
                AcaoMotorRobo.AguardarSilencioso,
                valorCandidato,
                scorePonderado,
                "AGUARDANDO_SNIPER",
                $"Estratégia Conservadora (Sniper): aguardando últimos 30s ou prorrogação (restam {sala.SegundosRestantes}s).");
        }

        if (estrategia == "EQUILIBRADA" && !emProrrogacaoOuCritico && scorePonderado < 55)
        {
            return new ResultadoAvaliacaoMotor(
                AcaoMotorRobo.AguardarSilencioso,
                valorCandidato,
                scorePonderado,
                "AVALIANDO_PESOS",
                $"Score ponderado em {scorePonderado}/100 (limiar 55): aguardando melhor janela de tempo/margem.");
        }

        // =====================================================================
        // CAMADA 3 — MODO DE EXECUÇÃO (AUTOMATICO vs. ASSISTIDO)
        // =====================================================================
        var resumoPesos = $"Score {scorePonderado}/100 [Tempo:{pesoTempo}, Margem:{pesoMargem}, Dist:{pesoDistancia}]";
        var modo = (cfg.ModoExecucao ?? "AUTOMATICO").Trim().ToUpperInvariant();

        if (modo == "ASSISTIDO")
        {
            return new ResultadoAvaliacaoMotor(
                AcaoMotorRobo.ProporSugestaoAssistida,
                valorCandidato,
                scorePonderado,
                "AGUARDANDO_APROVACAO",
                $"Modo Assistido ({estrategia} • {resumoPesos}): sugere cobrir {FormatarMoeda(sala.MenorLanceAtual)} com {FormatarMoeda(valorCandidato)} (piso seguro: {FormatarMoeda(cfg.ValorPisoMinimo)}).");
        }

        return new ResultadoAvaliacaoMotor(
            AcaoMotorRobo.EnviarLanceAutomatico,
            valorCandidato,
            scorePonderado,
            "DISPARANDO_LANCE",
            $"Estratégia {estrategia} ({resumoPesos}): cobrindo {FormatarMoeda(sala.MenorLanceAtual)} com {FormatarMoeda(valorCandidato)} respeitando piso de {FormatarMoeda(cfg.ValorPisoMinimo)}.");
    }

    private static decimal CalcularDegrauEfetivo(EstadoSalaDisputaDto sala, RoboConfiguracaoInterna cfg)
    {
        var tipo = (cfg.TipoDegrau ?? "INTERVALO_EDITAL").Trim().ToUpperInvariant();
        var degrau = tipo switch
        {
            "FIXO" when cfg.ValorDegrau > 0m => cfg.ValorDegrau,
            "PERCENTUAL" when cfg.ValorDegrau > 0m => Math.Round(sala.MenorLanceAtual * (cfg.ValorDegrau / 100m), 2),
            _ => sala.IntervaloMinimo
        };
        return Math.Max(sala.IntervaloMinimo, degrau);
    }

    private static int CalcularPesoTempo(EstadoSalaDisputaDto sala)
    {
        if (sala.StatusSala == "EM_PRORROGACAO" || sala.SegundosRestantes <= sala.JanelaProrrogacaoSegundos)
            return 100;
        if (sala.SegundosRestantes <= 45)
            return 85;
        if (sala.SegundosRestantes <= 90)
            return 68;
        return 45;
    }

    private static int CalcularPesoMargem(decimal vlRef, decimal vlCandidato, decimal vlPiso)
    {
        var faixaTotal = Math.Max(1m, vlRef - vlPiso);
        var folgaRestante = Math.Max(0m, vlCandidato - vlPiso);
        var pct = (double)(folgaRestante / faixaTotal) * 100.0;
        return Math.Clamp((int)Math.Round(pct), 10, 100);
    }

    private static int CalcularPesoDistancia(decimal vlRef, decimal meuLance, decimal menorLance)
    {
        if (vlRef <= 0m) return 60;
        var diffPct = (double)Math.Max(0m, meuLance - menorLance) / (double)vlRef * 100.0;
        // Pequena distância do líder = alta oportunidade de retomar 1º lugar com pouco sacrifício
        var score = 95.0 - (diffPct * 8.0);
        return Math.Clamp((int)Math.Round(score), 20, 100);
    }

    private static string FormatarMoeda(decimal v) =>
        v.ToString("C2", new CultureInfo("pt-BR"));
}
