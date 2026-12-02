import 'package:flutter/material.dart';
import '../../../configuracoes/tema_app.dart';
import '../../../modelos/disputa_modelos.dart';
import '../../../modelos/robo_lances_modelos.dart';
import '../../../servicos/formatadores.dart';
import '../../../servicos/robo_lances_servico.dart';

/// Painel interativo do Robô Automático de Lances acoplado à `TelaSalaDisputa`.
/// Exibe Stop-Loss, barra de margem restante, pesos de estratégia, modo Assistido/Automático,
/// botão de emergência KILL SWITCH e trilha de auditoria de decisões em tempo real.
class PainelRoboDisputa extends StatefulWidget {
  final EstadoSalaDisputa sala;
  final VoidCallback onSalaModificadaPeloRobo;

  const PainelRoboDisputa({
    super.key,
    required this.sala,
    required this.onSalaModificadaPeloRobo,
  });

  @override
  State<PainelRoboDisputa> createState() => _PainelRoboDisputaState();
}

class _PainelRoboDisputaState extends State<PainelRoboDisputa> {
  EstadoRoboEmpresa? _robo;
  bool _carregando = true;
  bool _salvando = false;
  bool _aprovando = false;
  String? _erro;

  final _pisoCtrl = TextEditingController();
  final _degrauCtrl = TextEditingController(text: '0');
  final _cooldownCtrl = TextEditingController(text: '4');
  final _limiteQuedaCtrl = TextEditingController(text: '5');

  String _modoExecucao = 'AUTOMATICO';
  String _estrategia = 'EQUILIBRADA';
  String _tipoDegrau = 'INTERVALO_EDITAL';
  bool _camposInicializados = false;

  @override
  void initState() {
    super.initState();
    _sincronizarEstadoRobo();
  }

  @override
  void didUpdateWidget(covariant PainelRoboDisputa oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sala.menorLanceAtual != widget.sala.menorLanceAtual ||
        oldWidget.sala.statusSala != widget.sala.statusSala ||
        oldWidget.sala.ultimosLances.length !=
            widget.sala.ultimosLances.length) {
      _sincronizarEstadoRobo();
    }
  }

  @override
  void dispose() {
    _pisoCtrl.dispose();
    _degrauCtrl.dispose();
    _cooldownCtrl.dispose();
    _limiteQuedaCtrl.dispose();
    super.dispose();
  }

  Future<void> _sincronizarEstadoRobo() async {
    final estado = await RoboLancesServico.obterEstadoRobo(
      widget.sala.idSala,
      salaAtual: widget.sala,
    );
    if (!mounted) return;
    final lancesAntes = _robo?.lancesEnviados ?? 0;
    setState(() {
      _robo = estado;
      _carregando = false;
      if (!_camposInicializados) {
        _camposInicializados = true;
        _pisoCtrl.text = estado.valorPisoMinimo.toStringAsFixed(2);
        _degrauCtrl.text = estado.valorDegrau.toStringAsFixed(2);
        _cooldownCtrl.text = '${estado.cooldownSegundos}';
        _limiteQuedaCtrl.text =
            estado.limiteQuedaUnicaPercentual.toStringAsFixed(1);
        _modoExecucao = estado.modoExecucao;
        _estrategia = estado.estrategia;
        _tipoDegrau = estado.tipoDegrau;
      }
    });
    if (estado.lancesEnviados > lancesAntes) {
      widget.onSalaModificadaPeloRobo();
    }
  }

  double _lerDecimal(String raw, double padrao) {
    final limpo = raw
        .replaceAll('R\$', '')
        .replaceAll(' ', '')
        .replaceAll('.', '')
        .replaceAll(',', '.');
    return double.tryParse(limpo) ??
        double.tryParse(raw.replaceAll(',', '.')) ??
        padrao;
  }

  Future<void> _salvarConfiguracao({required bool ativar}) async {
    final piso = _lerDecimal(_pisoCtrl.text, 0);
    if (piso <= 0) {
      setState(
        () => _erro = 'Defina um valor válido para o Piso Mínimo (Stop-Loss).',
      );
      return;
    }

    setState(() {
      _salvando = true;
      _erro = null;
    });

    try {
      final novoEstado = await RoboLancesServico.salvarConfiguracao(
        idSala: widget.sala.idSala,
        salaAtual: widget.sala,
        payload: ConfigurarRoboPayload(
          ativo: ativar,
          modoExecucao: _modoExecucao,
          estrategia: _estrategia,
          valorPisoMinimo: piso,
          tipoDegrau: _tipoDegrau,
          valorDegrau: _lerDecimal(_degrauCtrl.text, 0),
          cooldownSegundos: int.tryParse(_cooldownCtrl.text.trim()) ?? 4,
          limiteQuedaUnicaPercentual: _lerDecimal(_limiteQuedaCtrl.text, 5.0),
        ),
      );
      if (!mounted) return;
      setState(() => _robo = novoEstado);
      widget.onSalaModificadaPeloRobo();
    } catch (e) {
      if (!mounted) return;
      setState(() => _erro = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Future<void> _acionarKillSwitch() async {
    setState(() {
      _salvando = true;
      _erro = null;
    });
    try {
      final est = await RoboLancesServico.acionarKillSwitch(
        widget.sala.idSala,
        salaAtual: widget.sala,
      );
      if (!mounted) return;
      setState(() => _robo = est);
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Future<void> _aprovarSugestao() async {
    setState(() {
      _aprovando = true;
      _erro = null;
    });
    try {
      final res =
          await RoboLancesServico.aprovarSugestaoAssistida(widget.sala.idSala);
      if (!mounted) return;
      setState(() {
        _robo = res.estadoRobo;
        if (!res.resultado.aceito) _erro = res.resultado.mensagem;
      });
      widget.onSalaModificadaPeloRobo();
    } finally {
      if (mounted) setState(() => _aprovando = false);
    }
  }

  (String texto, Color cor) _badgeStatus(EstadoRoboEmpresa r) {
    if (r.killSwitchAcionado) {
      return ('KILL SWITCH ATIVO', const Color(0xFFDC2626));
    }
    if (r.ultimoStatus == 'BLOQUEADO_PISO') {
      return ('STOP-LOSS ACIONADO', const Color(0xFFD97706));
    }
    if (r.lanceSugeridoPendente != null) {
      return ('AGUARDANDO APROVAÇÃO', const Color(0xFF2563EB));
    }
    if (r.ativo) {
      return ('ROBÔ ATIVO (${r.modoExecucao})', const Color(0xFF059669));
    }
    return ('ROBÔ PAUSADO', const Color(0xFF64748B));
  }

  @override
  Widget build(BuildContext context) {
    final c = CoresPainel.of(context);
    final r = _robo;

    if (_carregando || r == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final (rotuloStatus, corStatus) = _badgeStatus(r);
    final pisoAtual = _lerDecimal(_pisoCtrl.text, r.valorPisoMinimo);
    final faixaTotal =
        (widget.sala.valorReferencia - pisoAtual).clamp(1.0, double.infinity);
    final margemRestante =
        (widget.sala.menorLanceAtual - pisoAtual).clamp(0.0, faixaTotal);
    final progressoMargem = (margemRestante / faixaTotal).clamp(0.0, 1.0);
    final corMargem = progressoMargem > 0.35
        ? const Color(0xFF059669)
        : progressoMargem > 0.12
            ? const Color(0xFFD97706)
            : const Color(0xFFDC2626);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Cabeçalho do Robô + Botão Vermelho KILL SWITCH
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.smart_toy_rounded, color: corStatus, size: 22),
                const SizedBox(width: 8),
                Text(
                  'Robô Automático de Lances',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: c.texto,
                  ),
                ),
              ],
            ),
            Container(
              key: const Key('badge_status_robo'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: corStatus.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                rotuloStatus,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: corStatus,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Barra Visual de Margem até o Piso Mínimo (Stop-Loss)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: c.superficieElevada,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: c.borda),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Folga até o Piso (Stop-Loss)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: c.texto,
                    ),
                  ),
                  Text(
                    '${formatarMoeda(margemRestante)} restantes',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: corMargem,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: progressoMargem,
                  minHeight: 7,
                  backgroundColor: c.borda,
                  valueColor: AlwaysStoppedAnimation<Color>(corMargem),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                'Score ponderado atual: ${r.ultimoScorePonderado}/100 • Lances do robô: ${r.lancesEnviados}/${r.maxLancesSessao}',
                style: TextStyle(fontSize: 11.2, color: c.textoSutil),
              ),
            ],
          ),
        ),

        // Banner de Aprovação Humana (Modo Assistido ou Queda Brusca)
        if (r.lanceSugeridoPendente != null && widget.sala.estaAtiva) ...[
          const SizedBox(height: 12),
          Container(
            key: const Key('banner_sugestao_robo_assistido'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF2563EB).withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: const Color(0xFF2563EB).withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sugestão do Robô Aguardando Aprovação: ${formatarMoeda(r.lanceSugeridoPendente!)}',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: c.texto,
                  ),
                ),
                if (r.motivoSugestaoPendente != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    r.motivoSugestaoPendente!,
                    style: TextStyle(fontSize: 12, color: c.textoSecundario),
                  ),
                ],
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  key: const Key('botao_aprovar_sugestao_robo'),
                  onPressed: _aprovando ? null : _aprovarSugestao,
                  icon: const Icon(Icons.check_circle_outline_rounded, size: 17),
                  label: Text(
                    _aprovando
                        ? 'Enviando...'
                        : 'Aprovar e Enviar ${formatarMoeda(r.lanceSugeridoPendente!)}',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 14),

        // Controles de Pesos e Contrapesos
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                key: const Key('dropdown_modo_robo'),
                isExpanded: true,
                initialValue: _modoExecucao,
                decoration: const InputDecoration(
                  labelText: 'Modo de Execução',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'AUTOMATICO',
                    child: Text('Automático (envia sozinho)'),
                  ),
                  DropdownMenuItem(
                    value: 'ASSISTIDO',
                    child: Text('Assistido (1-clique humano)'),
                  ),
                ],
                onChanged: widget.sala.estaAtiva
                    ? (v) {
                        if (v != null) setState(() => _modoExecucao = v);
                      }
                    : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DropdownButtonFormField<String>(
                key: const Key('dropdown_estrategia_robo'),
                isExpanded: true,
                initialValue: _estrategia,
                decoration: const InputDecoration(
                  labelText: 'Estratégia (Pesos)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'EQUILIBRADA',
                    child: Text('Equilibrada (Pesos 40/35/25)'),
                  ),
                  DropdownMenuItem(
                    value: 'AGRESSIVA',
                    child: Text('Agressiva (Cobre imediato)'),
                  ),
                  DropdownMenuItem(
                    value: 'CONSERVADORA',
                    child: Text('Conservadora (Sniper 30s)'),
                  ),
                ],
                onChanged: widget.sala.estaAtiva
                    ? (v) {
                        if (v != null) setState(() => _estrategia = v);
                      }
                    : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        Row(
          children: [
            Expanded(
              flex: 2,
              child: TextField(
                key: const Key('campo_piso_minimo_robo'),
                controller: _pisoCtrl,
                enabled: widget.sala.estaAtiva,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Piso Mínimo — Stop-Loss (R\$) *',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _cooldownCtrl,
                enabled: widget.sala.estaAtiva,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Cooldown (s)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _limiteQuedaCtrl,
                enabled: widget.sala.estaAtiva,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Trava Queda (%)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        Row(
          children: [
            Expanded(
              flex: 2,
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _tipoDegrau,
                decoration: const InputDecoration(
                  labelText: 'Degrau de Redução',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'INTERVALO_EDITAL',
                    child: Text('Intervalo mínimo do edital'),
                  ),
                  DropdownMenuItem(
                    value: 'FIXO',
                    child: Text('Valor fixo personalizado (R\$)'),
                  ),
                  DropdownMenuItem(
                    value: 'PERCENTUAL',
                    child: Text('Percentual sobre o líder (%)'),
                  ),
                ],
                onChanged: widget.sala.estaAtiva
                    ? (v) {
                        if (v != null) setState(() => _tipoDegrau = v);
                      }
                    : null,
              ),
            ),
            if (_tipoDegrau != 'INTERVALO_EDITAL') ...[
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _degrauCtrl,
                  enabled: widget.sala.estaAtiva,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: _tipoDegrau == 'FIXO' ? 'R\$' : '%',
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ],
        ),

        if (_erro != null) ...[
          const SizedBox(height: 10),
          Text(
            _erro!,
            style: const TextStyle(
              color: Color(0xFFDC2626),
              fontSize: 12.2,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],

        const SizedBox(height: 14),

        // Botões principais: Ativar/Pausar + Botão Vermelho KILL SWITCH
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            ElevatedButton.icon(
              key: const Key('botao_ativar_pausar_robo'),
              onPressed: (!widget.sala.estaAtiva || _salvando)
                  ? null
                  : () => _salvarConfiguracao(ativar: !r.ativo),
              icon: Icon(
                r.ativo
                    ? Icons.pause_circle_outline_rounded
                    : Icons.play_circle_outline_rounded,
                size: 18,
              ),
              label: Text(
                r.ativo ? 'Pausar Robô' : 'Ativar Robô de Lances',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: r.ativo
                    ? const Color(0xFFD97706)
                    : const Color(0xFF004CA3),
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
              ),
            ),
            ElevatedButton.icon(
              key: const Key('botao_kill_switch_robo'),
              onPressed: (!widget.sala.estaAtiva || _salvando)
                  ? null
                  : _acionarKillSwitch,
              icon: const Icon(Icons.emergency_outlined, size: 18),
              label: const Text(
                'KILL SWITCH',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              ),
            ),
          ],
        ),

        // Feed de Auditoria de Decisões do Robô
        if (r.auditoria.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            'Auditoria de Decisões do Robô (${r.auditoria.length})',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: c.texto,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            constraints: const BoxConstraints(maxHeight: 165),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: c.superficieElevada,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: c.borda),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: r.auditoria.length,
              separatorBuilder: (_, _) => Divider(height: 10, color: c.borda),
              itemBuilder: (_, idx) {
                final ev = r.auditoria[idx];
                final dt = ev.horarioUtc.toLocal();
                final hora =
                    '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}:${dt.second.toString().padLeft(2, '0')}';
                final corEv = ev.decisao.contains('BLOQUEADO') ||
                        ev.decisao.contains('KILL')
                    ? const Color(0xFFDC2626)
                    : ev.decisao == 'LANCE_ENVIADO'
                        ? const Color(0xFF059669)
                        : const Color(0xFF004CA3);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$hora • ${ev.decisao}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: corEv,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      ev.justificativa,
                      style: TextStyle(
                        fontSize: 12,
                        color: c.textoSecundario,
                        height: 1.35,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}
