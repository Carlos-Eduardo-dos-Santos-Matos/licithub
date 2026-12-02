import 'dart:async';
import 'package:flutter/material.dart';
import '../../../configuracoes/tema_app.dart';
import '../../../modelos/disputa_modelos.dart';
import '../../../servicos/disputa_sandbox_servico.dart';
import '../../../servicos/formatadores.dart';
import 'painel_robo_disputa.dart';

/// Interface em tempo real da Sala de Disputa (Sandbox Lei nº 14.133/2021 e IN SEGES 73/2022).
class TelaSalaDisputa extends StatefulWidget {
  final EstadoSalaDisputa estadoInicial;
  final VoidCallback onVoltarLobby;
  final VoidCallback? onIrParaFunil;

  const TelaSalaDisputa({
    super.key,
    required this.estadoInicial,
    required this.onVoltarLobby,
    this.onIrParaFunil,
  });

  @override
  State<TelaSalaDisputa> createState() => _TelaSalaDisputaState();
}

class _TelaSalaDisputaState extends State<TelaSalaDisputa> {
  late EstadoSalaDisputa _sala;
  StreamSubscription<EstadoSalaDisputa>? _subEventos;
  Timer? _timerRelogioLocal;
  final TextEditingController _valorLanceCtrl = TextEditingController();

  bool _enviandoLance = false;
  bool _encerrando = false;
  String? _feedbackMensagem;
  bool _feedbackErro = false;

  @override
  void initState() {
    super.initState();
    _sala = widget.estadoInicial;
    _valorLanceCtrl.text =
        _sala.proximoLanceCoberturaSugerido.toStringAsFixed(2);
    _iniciarTempoReal();
  }

  void _iniciarTempoReal() {
    _subEventos = DisputaSandboxServico.assinarSalaEmTempoReal(_sala.idSala)
        .listen((novoEstado) {
      if (!mounted) return;
      final mudouMenor = novoEstado.menorLanceAtual != _sala.menorLanceAtual;
      setState(() {
        _sala = novoEstado;
        if (mudouMenor) {
          _valorLanceCtrl.text =
              novoEstado.proximoLanceCoberturaSugerido.toStringAsFixed(2);
        }
      });
    });

    // Interpolação visual de 1s para contagem regressiva fluida
    _timerRelogioLocal = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!mounted || !_sala.estaAtiva) return;
      final rest = _sala.dataFimPrevistoUtc
          .difference(DateTime.now().toUtc())
          .inSeconds;
      if (rest <= 0) {
        final atualizado =
            await DisputaSandboxServico.obterEstadoSala(_sala.idSala);
        if (atualizado != null && mounted) {
          setState(() => _sala = atualizado);
        }
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _subEventos?.cancel();
    _timerRelogioLocal?.cancel();
    _valorLanceCtrl.dispose();
    super.dispose();
  }

  int get _segundosExibidos {
    if (!_sala.estaAtiva) return 0;
    final diff =
        _sala.dataFimPrevistoUtc.difference(DateTime.now().toUtc()).inSeconds;
    return diff < 0 ? 0 : diff;
  }

  String _formatarCronometro(int totalSegundos) {
    final min = (totalSegundos ~/ 60).toString().padLeft(2, '0');
    final seg = (totalSegundos % 60).toString().padLeft(2, '0');
    return '$min:$seg';
  }

  Future<void> _dispararLance(double valor) async {
    setState(() {
      _enviandoLance = true;
      _feedbackMensagem = null;
    });

    try {
      final res = await DisputaSandboxServico.enviarLance(
        idSala: _sala.idSala,
        valorLance: valor,
      );
      if (!mounted) return;
      setState(() {
        _feedbackMensagem = res.mensagem;
        _feedbackErro = !res.aceito;
        if (res.salaAtualizada != null) {
          _sala = res.salaAtualizada!;
          _valorLanceCtrl.text =
              _sala.proximoLanceCoberturaSugerido.toStringAsFixed(2);
        }
      });
    } finally {
      if (mounted) setState(() => _enviandoLance = false);
    }
  }

  Future<void> _enviarLanceCampoLivre() async {
    final limpo = _valorLanceCtrl.text
        .replaceAll('R\$', '')
        .replaceAll(' ', '')
        .replaceAll('.', '')
        .replaceAll(',', '.');
    final parsed = double.tryParse(limpo) ??
        double.tryParse(_valorLanceCtrl.text.replaceAll(',', '.'));

    if (parsed == null || parsed <= 0) {
      setState(() {
        _feedbackErro = true;
        _feedbackMensagem = 'Digite um valor numérico válido para o lance.';
      });
      return;
    }
    await _dispararLance(parsed);
  }

  Future<void> _encerrarTreinoAgora() async {
    setState(() => _encerrando = true);
    try {
      final est = await DisputaSandboxServico.encerrarSalaManual(_sala.idSala);
      if (est != null && mounted) {
        setState(() {
          _sala = est;
          _feedbackErro = false;
          _feedbackMensagem =
              'Sessão encerrada e status sincronizado automaticamente no Funil!';
        });
      }
    } finally {
      if (mounted) setState(() => _encerrando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = CoresPainel.of(context);
    final largura = MediaQuery.of(context).size.width;
    final empilharColunas = largura < 980;
    final seg = _segundosExibidos;
    final emZonaCritica =
        _sala.estaAtiva && seg <= _sala.janelaProrrogacaoSegundos;

    return SingleChildScrollView(
      padding: EdgeInsets.all(largura < 680 ? 18 : 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildBarraSuperior(c, seg, emZonaCritica),
          const SizedBox(height: 18),
          if (_sala.estaEncerrada) ...[
            _buildBannerAtaFinal(c),
            const SizedBox(height: 18),
          ],
          _buildCardsKpi(c),
          const SizedBox(height: 22),
          if (empilharColunas) ...[
            _buildPainelEnvioLance(c),
            const SizedBox(height: 20),
            _buildPainelRankingEPregoeiro(c),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 5, child: _buildPainelEnvioLance(c)),
                const SizedBox(width: 22),
                Expanded(flex: 7, child: _buildPainelRankingEPregoeiro(c)),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildBarraSuperior(CoresPainel c, int seg, bool emZonaCritica) {
    final corRelogio = _sala.estaEncerrada
        ? const Color(0xFF475569)
        : _sala.statusSala == 'EM_PRORROGACAO'
            ? const Color(0xFFDC2626)
            : emZonaCritica
                ? const Color(0xFFD97706)
                : const Color(0xFF059669);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: c.superficie,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.borda),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 14,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton.icon(
                      onPressed: widget.onVoltarLobby,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      icon: const Icon(Icons.arrow_back_rounded, size: 17),
                      label: const Text('Voltar às Salas'),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF004CA3).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'SANDBOX • LEI 14.133/2021',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF004CA3),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: corRelogio.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _sala.statusSala == 'EM_PRORROGACAO'
                            ? 'EM PRORROGAÇÃO AUTOMÁTICA (${_sala.quantidadeProrrogacoes}x)'
                            : _sala.estaEncerrada
                                ? 'SESSÃO ENCERRADA'
                                : 'ETAPA ABERTA DE LANCES',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: corRelogio,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${_sala.modalidade} — ${_sala.orgao} (${_sala.uf})',
                  style: TextStyle(
                    fontFamily: TemaApp.fonteSerifada,
                    fontFamilyFallback: TemaApp.fallbackSerifada,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: c.texto,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _sala.objeto,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: c.textoSecundario),
                ),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: corRelogio.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: corRelogio.withValues(alpha: 0.4)),
                ),
                child: Column(
                  children: [
                    Text(
                      _sala.estaEncerrada ? 'ENCERRADO' : 'TEMPO RESTANTE',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: corRelogio,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _formatarCronometro(seg),
                      key: const Key('cronometro_sala_disputa'),
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: corRelogio,
                      ),
                    ),
                  ],
                ),
              ),
              if (_sala.estaAtiva) ...[
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  key: const Key('botao_encerrar_disputa_sandbox'),
                  onPressed: _encerrando ? null : _encerrarTreinoAgora,
                  icon: const Icon(
                    Icons.stop_circle_outlined,
                    size: 17,
                    color: Color(0xFFDC2626),
                  ),
                  label: const Text(
                    'Encerrar agora',
                    style: TextStyle(color: Color(0xFFDC2626)),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBannerAtaFinal(CoresPainel c) {
    final venci = _sala.estouEmPrimeiro;
    final vencedor = _sala.ranking.isNotEmpty ? _sala.ranking.first : null;
    final cor = venci ? const Color(0xFF059669) : const Color(0xFFD97706);

    return Container(
      key: const Key('banner_ata_final_sandbox'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cor.withValues(alpha: 0.45)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 12,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      venci
                          ? Icons.emoji_events_rounded
                          : Icons.assignment_turned_in_outlined,
                      color: cor,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        venci
                            ? 'Parabéns! Sua empresa venceu em 1º Lugar — Card movido automaticamente para GANHA no Funil!'
                            : 'Sessão encerrada (${_sala.minhaPosicao ?? "-"}º Lugar) — Card atualizado automaticamente para PERDIDA no Funil.',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: c.texto,
                        ),
                      ),
                    ),
                  ],
                ),
                if (vencedor != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Ata Oficial da Simulação: Vencedor homologado ${vencedor.identificacaoExibida} com proposta final de ${formatarMoeda(vencedor.ultimoLance)} (economia de ${_sala.economiaPercentual.toStringAsFixed(2)}% sobre o estimado).',
                    style: TextStyle(fontSize: 13, color: c.textoSecundario),
                  ),
                ],
              ],
            ),
          ),
          if (widget.onIrParaFunil != null)
            ElevatedButton.icon(
              onPressed: widget.onIrParaFunil,
              icon: const Icon(Icons.filter_alt_rounded, size: 17),
              label: const Text('Conferir no Funil'),
              style: ElevatedButton.styleFrom(
                backgroundColor: cor,
                foregroundColor: Colors.white,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCardsKpi(CoresPainel c) {
    final posStr = _sala.minhaPosicao != null
        ? '${_sala.minhaPosicao}º Lugar'
        : 'Observador';
    final corPos = _sala.estouEmPrimeiro
        ? const Color(0xFF059669)
        : const Color(0xFFD97706);

    return Wrap(
      spacing: 14,
      runSpacing: 14,
      children: [
        _kpiCard(
          c,
          titulo: 'Valor Estimado (PNCP)',
          valor: formatarMoeda(_sala.valorReferencia),
          subtitulo: 'Intervalo mín.: ${formatarMoeda(_sala.intervaloMinimo)}',
          icone: Icons.request_quote_outlined,
          corIcone: c.destaque,
        ),
        _kpiCard(
          c,
          titulo: 'Menor Lance Atual',
          valor: formatarMoeda(_sala.menorLanceAtual),
          subtitulo:
              'Economia de ${_sala.economiaPercentual.toStringAsFixed(2)}%',
          icone: Icons.trending_down_rounded,
          corIcone: const Color(0xFF059669),
        ),
        _kpiCard(
          c,
          titulo: 'Sua Colocação',
          valor: posStr,
          subtitulo: _sala.statusFunilSincronizado != null
              ? 'Funil automático: ${_sala.statusFunilSincronizado}'
              : 'Em tempo real',
          icone: Icons.leaderboard_rounded,
          corIcone: corPos,
        ),
        _kpiCard(
          c,
          titulo: 'Seu Último Lance',
          valor: _sala.meuUltimoLance != null
              ? formatarMoeda(_sala.meuUltimoLance!)
              : '—',
          subtitulo: _sala.estouEmPrimeiro
              ? 'Você lidera o pregão!'
              : 'Cobertura sugerida: ${formatarMoeda(_sala.proximoLanceCoberturaSugerido)}',
          icone: Icons.gavel_rounded,
          corIcone: const Color(0xFF004CA3),
        ),
      ],
    );
  }

  Widget _kpiCard(
    CoresPainel c, {
    required String titulo,
    required String valor,
    required String subtitulo,
    required IconData icone,
    required Color corIcone,
  }) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 215, maxWidth: 290),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: c.superficie,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.borda),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icone, size: 18, color: corIcone),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    titulo,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: c.textoSecundario,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              valor,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: c.texto,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitulo,
              style: TextStyle(fontSize: 11.5, color: c.textoSutil),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPainelEnvioLance(CoresPainel c) {
    final sugerido = _sala.proximoLanceCoberturaSugerido;
    final podeDarLance = _sala.estaAtiva && !_enviandoLance;

    return Material(
      color: c.superficie,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: c.borda),
      ),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.bolt_rounded, color: c.destaque, size: 21),
                const SizedBox(width: 8),
                Text(
                  'Console de Envio de Lances',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: c.texto,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Envie propostas manuais respeitando o intervalo mínimo de ${formatarMoeda(_sala.intervaloMinimo)} (Art. 21 da IN SEGES 73/2022).',
              style: TextStyle(fontSize: 12.5, color: c.textoSecundario),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              key: const Key('botao_cobrir_menor_lance'),
              onPressed: podeDarLance ? () => _dispararLance(sugerido) : null,
              icon: const Icon(Icons.gavel_rounded, size: 18),
              label: Text(
                'Cobrir Menor Lance (${formatarMoeda(sugerido)})',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF059669),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final pct in [0.5, 1.0, 2.0])
                  ActionChip(
                    label: Text('-$pct% sobre líder'),
                    onPressed: podeDarLance
                        ? () {
                            final calculado = ((_sala.menorLanceAtual *
                                            (1 - pct / 100)) *
                                        100)
                                    .roundToDouble() /
                                100;
                            final seguro = calculado <= sugerido
                                ? calculado
                                : sugerido;
                            _dispararLance(seguro);
                          }
                        : null,
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('campo_valor_lance_manual'),
                    controller: _valorLanceCtrl,
                    enabled: podeDarLance,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Valor específico do lance (R\$)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  key: const Key('botao_enviar_lance_manual'),
                  onPressed: podeDarLance ? _enviarLanceCampoLivre : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF004CA3),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                  ),
                  child: const Text('Enviar Lance'),
                ),
              ],
            ),
            if (_feedbackMensagem != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _feedbackErro
                      ? const Color(0xFFFEF2F2)
                      : const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _feedbackErro
                        ? const Color(0xFFFECACA)
                        : const Color(0xFFA7F3D0),
                  ),
                ),
                child: Text(
                  _feedbackMensagem!,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: _feedbackErro
                        ? const Color(0xFFB91C1C)
                        : const Color(0xFF065F46),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 22),
            Divider(color: c.borda),
            const SizedBox(height: 16),
            PainelRoboDisputa(
              sala: _sala,
              onSalaModificadaPeloRobo: () async {
                final atualizado = await DisputaSandboxServico.obterEstadoSala(
                  _sala.idSala,
                  executarTickBotsLocais: false,
                );
                if (atualizado != null && mounted) {
                  setState(() {
                    _sala = atualizado;
                    _valorLanceCtrl.text = atualizado
                        .proximoLanceCoberturaSugerido
                        .toStringAsFixed(2);
                  });
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPainelRankingEPregoeiro(CoresPainel c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Classificação em Tempo Real
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: c.superficie,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: c.borda),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _sala.estaEncerrada
                        ? 'Classificação Final Homologada (Razões Sociais Reveladas)'
                        : 'Classificação em Tempo Real (Licitantes Anonimizados)',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: c.texto,
                    ),
                  ),
                  Text(
                    '${_sala.ranking.length} participantes',
                    style: TextStyle(fontSize: 12, color: c.textoSutil),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ..._sala.ranking.map((p) {
                final destaqueMeu = p.ehMinhaEmpresa;
                final ehLider = p.posicao == 1;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: destaqueMeu
                        ? const Color(0xFF004CA3).withValues(alpha: 0.08)
                        : c.superficieElevada,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: destaqueMeu
                          ? const Color(0xFF004CA3).withValues(alpha: 0.4)
                          : c.borda,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: ehLider
                              ? const Color(0xFF059669)
                              : const Color(0xFF64748B),
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '${p.posicao}º',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.identificacaoExibida,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: destaqueMeu
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: c.texto,
                              ),
                            ),
                            Text(
                              'Porte ${p.porte} • Desconto: ${p.descontoPercentual.toStringAsFixed(2)}%',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: c.textoSecundario,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        formatarMoeda(p.ultimoLance),
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: ehLider ? const Color(0xFF059669) : c.texto,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // 2. Mensagens do Pregoeiro Eletrônico + Histórico de Lances
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: c.superficie,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: c.borda),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Mensagens Oficiais do Pregoeiro Eletrônico',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: c.texto,
                ),
              ),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 180),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _sala.mensagensPregoeiro.length,
                  separatorBuilder: (_, _) => Divider(height: 12, color: c.borda),
                  itemBuilder: (_, idx) {
                    final m = _sala.mensagensPregoeiro[idx];
                    final dt = m.horarioUtc.toLocal();
                    final hhmmss =
                        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}:${dt.second.toString().padLeft(2, '0')}';
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hhmmss,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: c.destaque,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            m.mensagem,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: c.texto,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
