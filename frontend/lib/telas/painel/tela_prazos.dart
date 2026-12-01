import 'package:flutter/material.dart';
import '../../configuracoes/tema_app.dart';
import '../../servicos/api_servico.dart';

class TelaPrazos extends StatefulWidget {
  final VoidCallback? onIrParaDocumentos;
  final VoidCallback? onIrParaFunil;

  const TelaPrazos({
    super.key,
    this.onIrParaDocumentos,
    this.onIrParaFunil,
  });

  @override
  State<TelaPrazos> createState() => _TelaPrazosState();
}

class _EventoPrazo {
  final String titulo;
  final String subtitulo;
  final String tipo; // 'EDITAL' ou 'CERTIDAO'
  final DateTime data;

  const _EventoPrazo({
    required this.titulo,
    required this.subtitulo,
    required this.tipo,
    required this.data,
  });

  int get diasRestantes {
    final hoje = DateTime.now();
    final base = DateTime(hoje.year, hoje.month, hoje.day);
    final alvo = DateTime(data.year, data.month, data.day);
    return alvo.difference(base).inDays;
  }
}

class _TelaPrazosState extends State<TelaPrazos> {
  bool _carregando = true;
  String _filtro = 'TODOS';
  List<_EventoPrazo> _eventos = [];

  @override
  void initState() {
    super.initState();
    _carregarPrazos();
  }

  Future<void> _carregarPrazos() async {
    setState(() => _carregando = true);
    final eventos = <_EventoPrazo>[];

    try {
      final funil = await listarAcompanhamentosFunil();
      for (final item in funil) {
        final rawData = item['dataEncerramentoProposta'] ??
            item['dataEncerramento'] ??
            item['prazo'];
        final dt = rawData != null ? DateTime.tryParse('$rawData') : null;
        if (dt != null) {
          eventos.add(
            _EventoPrazo(
              titulo: (item['orgao'] ?? item['titulo'] ?? 'Licitação no Funil')
                  .toString(),
              subtitulo:
                  'Encerramento de proposta • Etapa: ${(item['status'] ?? 'INTERESSE')}',
              tipo: 'EDITAL',
              data: dt,
            ),
          );
        }
      }
    } catch (_) {}

    try {
      final docs = await listarDocumentosEmpresa();
      for (final doc in docs) {
        if (doc.dataValidade != null) {
          eventos.add(
            _EventoPrazo(
              titulo: doc.titulo,
              subtitulo: 'Validade de certidão • ${doc.nomeArquivo}',
              tipo: 'CERTIDAO',
              data: doc.dataValidade!,
            ),
          );
        }
      }
    } catch (_) {}

    eventos.sort((a, b) => a.data.compareTo(b.data));

    if (!mounted) return;
    setState(() {
      _eventos = eventos;
      _carregando = false;
    });
  }

  String _formatarData(DateTime d) {
    final dia = d.day.toString().padLeft(2, '0');
    final mes = d.month.toString().padLeft(2, '0');
    return '$dia/$mes/${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final c = CoresPainel.of(context);
    final isCompact = MediaQuery.of(context).size.width < 760;

    final urgentes = _eventos.where((e) => e.diasRestantes <= 15).length;
    final editais = _eventos.where((e) => e.tipo == 'EDITAL').length;
    final certidoes = _eventos.where((e) => e.tipo == 'CERTIDAO').length;

    final filtrados = _eventos.where((e) {
      if (_filtro == 'EDITAL') return e.tipo == 'EDITAL';
      if (_filtro == 'CERTIDAO') return e.tipo == 'CERTIDAO';
      if (_filtro == 'URGENTES') return e.diasRestantes <= 15;
      return true;
    }).toList();

    return Padding(
      padding: EdgeInsets.all(isCompact ? 20.0 : 40.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 12,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Prazos e Agenda',
                    style: TextStyle(
                      fontFamily: TemaApp.fonteSerifada,
                      fontFamilyFallback: TemaApp.fallbackSerifada,
                      fontSize: isCompact ? 22 : 26,
                      fontWeight: FontWeight.bold,
                      color: c.texto,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Cronograma unificado de encerramento de propostas e vencimento de certidões.',
                    style: TextStyle(color: c.textoSecundario, fontSize: 13.5),
                  ),
                ],
              ),
              ElevatedButton.icon(
                onPressed: _carregarPrazos,
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: const Text('Atualizar Agenda'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF004CA3),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Wrap(
            spacing: 14,
            runSpacing: 12,
            children: [
              _miniResumo(
                c,
                'Urgentes (≤ 15 dias)',
                '$urgentes',
                Icons.warning_amber_rounded,
                urgentes > 0 ? c.alertaIcone : c.sucesso,
              ),
              _miniResumo(
                c,
                'Editais no Funil',
                '$editais',
                Icons.gavel_rounded,
                c.destaque,
              ),
              _miniResumo(
                c,
                'Certidões com Validade',
                '$certidoes',
                Icons.description_outlined,
                c.sucesso,
              ),
            ],
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              FilterChip(
                label: Text('Todos (${_eventos.length})'),
                selected: _filtro == 'TODOS',
                onSelected: (_) => setState(() => _filtro = 'TODOS'),
              ),
              FilterChip(
                label: Text('Urgentes ($urgentes)'),
                selected: _filtro == 'URGENTES',
                onSelected: (_) => setState(() => _filtro = 'URGENTES'),
              ),
              FilterChip(
                label: Text('Editais ($editais)'),
                selected: _filtro == 'EDITAL',
                onSelected: (_) => setState(() => _filtro = 'EDITAL'),
              ),
              FilterChip(
                label: Text('Certidões ($certidoes)'),
                selected: _filtro == 'CERTIDAO',
                onSelected: (_) => setState(() => _filtro = 'CERTIDAO'),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Expanded(
            child: _carregando
                ? const Center(child: CircularProgressIndicator())
                : filtrados.isEmpty
                    ? Center(
                        child: Container(
                          padding: const EdgeInsets.all(32),
                          constraints: const BoxConstraints(maxWidth: 460),
                          decoration: BoxDecoration(
                            color: c.superficie,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: c.borda),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.event_available_outlined,
                                size: 42,
                                color: c.destaque,
                              ),
                              const SizedBox(height: 14),
                              Text(
                                'Nenhum prazo pendente nesta visão.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: c.texto,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Adicione editais ao Funil ou cadastre certidões com data de validade para monitorar prazos automaticamente.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: c.textoSecundario,
                                  height: 1.45,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Wrap(
                                spacing: 10,
                                runSpacing: 8,
                                alignment: WrapAlignment.center,
                                children: [
                                  if (widget.onIrParaFunil != null)
                                    OutlinedButton.icon(
                                      onPressed: widget.onIrParaFunil,
                                      icon: const Icon(
                                        Icons.filter_alt_outlined,
                                        size: 16,
                                      ),
                                      label: const Text('Ir para Funil'),
                                    ),
                                  if (widget.onIrParaDocumentos != null)
                                    ElevatedButton.icon(
                                      onPressed: widget.onIrParaDocumentos,
                                      icon: const Icon(
                                        Icons.description_outlined,
                                        size: 16,
                                      ),
                                      label: const Text('Cadastrar Certidão'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFF004CA3),
                                        foregroundColor: Colors.white,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: filtrados.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final ev = filtrados[index];
                          final dias = ev.diasRestantes;
                          final corBadge = dias < 0
                              ? const Color(0xFFEF4444)
                              : dias <= 15
                                  ? c.alertaIcone
                                  : c.sucesso;
                          final labelDias = dias < 0
                              ? 'Vencido há ${-dias}d'
                              : dias == 0
                                  ? 'Vence hoje'
                                  : 'Em $dias dias';

                          return Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: c.superficie,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: c.borda),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(11),
                                  decoration: BoxDecoration(
                                    color: c.destaqueFundo,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    ev.tipo == 'EDITAL'
                                        ? Icons.gavel_rounded
                                        : Icons.description_outlined,
                                    color: c.destaque,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        ev.titulo,
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: c.texto,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        ev.subtitulo,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: c.textoSecundario,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      _formatarData(ev.data),
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: c.texto,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: corBadge.withValues(alpha: 0.14),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        labelDias,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: corBadge,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _miniResumo(
    CoresPainel c,
    String titulo,
    String valor,
    IconData icone,
    Color cor,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: c.superficie,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.borda),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icone, size: 20, color: cor),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                style: TextStyle(fontSize: 12, color: c.textoSecundario),
              ),
              Text(
                valor,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: c.texto,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
