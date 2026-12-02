import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../configuracoes/tema_app.dart';
import '../../modelos/edital.dart';
import '../../servicos/api_servico.dart';

typedef DetalhesEditalPage = TelaDetalhesEdital;

class TelaDetalhesEdital extends StatefulWidget {
  final Edital edital;
  final VoidCallback onBack;
  final ValueChanged<Edital>? onSimularDisputa;

  const TelaDetalhesEdital({
    super.key,
    required this.edital,
    required this.onBack,
    this.onSimularDisputa,
  });

  @override
  State<TelaDetalhesEdital> createState() => _TelaDetalhesEditalState();
}

class _TelaDetalhesEditalState extends State<TelaDetalhesEdital> {
  late Future<Edital> _detalheFuture;
  bool _salvandoFunil = false;

  @override
  void initState() {
    super.initState();
    _detalheFuture = buscarDetalhesEdital(widget.edital);
  }

  Future<void> _adicionarAoFunil(Edital edital) async {
    setState(() => _salvandoFunil = true);
    try {
      await adicionarEditalAoFunil(edital.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Licitação adicionada ao Funil de Disputa com sucesso!'),
          backgroundColor: Color(0xFF059669),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } finally {
      if (mounted) setState(() => _salvandoFunil = false);
    }
  }

  Future<void> _copiarLinkOrigem(String? link) async {
    if (link == null || link.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: link));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Link oficial do PNCP copiado: $link'),
        backgroundColor: const Color(0xFF004CA3),
      ),
    );
  }

  String _explicarModalidade(String titulo) {
    final lower = titulo.toLowerCase();
    if (lower.contains('dispensa')) {
      return 'Contratação direta simplificada (Lei 14.133/2021), mais ágil e comum para ME/EPP.';
    }
    if (lower.contains('pregão') || lower.contains('pregao')) {
      return 'Disputa eletrônica por menor preço com etapa de lances em tempo real.';
    }
    if (lower.contains('concorrência') || lower.contains('concorrencia')) {
      return 'Licitação ampla voltada a serviços complexos, obras ou contratos de maior porte.';
    }
    return 'Processo regido pela Nova Lei de Licitações (Lei 14.133/2021).';
  }

  String _analisarPorteValor(double valor) {
    if (valor <= 0) {
      return 'Valor estimado sigiloso ou não divulgado — confira o termo de referência no portal do PNCP.';
    }
    if (valor <= 80000) {
      return 'Porte acessível (até R\$ 80 mil) — alta aderência para Microempresas (ME) e EPPs.';
    }
    if (valor <= 500000) {
      return 'Contrato de porte intermediário — verifique atestados técnicos e certidões antes de enviar proposta.';
    }
    return 'Contrato de grande porte (acima de R\$ 500 mil) — recomenda-se análise prévia de garantias e balanço patrimonial.';
  }

  String _formatarPrazo(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return 'Não informado pelo PNCP (consulte o edital oficial)';
    }
    final dt = DateTime.tryParse(raw.trim());
    if (dt == null) return raw.trim();
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d/$m/${dt.year}';
  }

  Widget _buildResumoInteligente(CoresPainel c, Edital edital) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: c.destaqueFundo,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.destaque.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_rounded, size: 19, color: c.destaque),
              const SizedBox(width: 8),
              Text(
                'Resumo Inteligente (Sem Juridiquês)',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: c.texto,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _itemResumo(
            c,
            Icons.gavel_rounded,
            'Como funciona esta disputa',
            _explicarModalidade(edital.titulo),
          ),
          const SizedBox(height: 10),
          _itemResumo(
            c,
            Icons.payments_outlined,
            'Leitura do valor estimado',
            _analisarPorteValor(edital.valorEstimado),
          ),
          const SizedBox(height: 10),
          _itemResumo(
            c,
            Icons.event_outlined,
            'Encerramento de propostas',
            _formatarPrazo(edital.dataEncerramento),
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: c.destaque.withValues(alpha: 0.2)),
          const SizedBox(height: 12),
          Text(
            'Checklist rápido de preparação:',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: c.texto,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _badgeChecklist(c, 'CND Federal, FGTS e Trabalhista'),
              _badgeChecklist(c, 'Contrato Social e CNPJ ativos'),
              _badgeChecklist(
                c,
                edital.itens.isNotEmpty
                    ? 'Cotar ${edital.itens.length} item(ns) licitado(s)'
                    : 'Revisar termo de referência',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _itemResumo(
    CoresPainel c,
    IconData icone,
    String titulo,
    String texto,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icone, size: 16, color: c.destaque),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: TextStyle(
                fontFamily: TemaApp.fonteSemSerifa,
                fontSize: 13.5,
                color: c.textoSecundario,
                height: 1.45,
              ),
              children: [
                TextSpan(
                  text: '$titulo: ',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: c.texto,
                  ),
                ),
                TextSpan(text: texto),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _badgeChecklist(CoresPainel c, String texto) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: c.superficie,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.borda),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle_outline_rounded, size: 14, color: c.sucesso),
          const SizedBox(width: 6),
          Text(
            texto,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: c.texto,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = CoresPainel.of(context);

    return FutureBuilder<Edital>(
      future: _detalheFuture,
      initialData: widget.edital,
      builder: (context, snapshot) {
        final edital = snapshot.data ?? widget.edital;
        final carregandoItens =
            snapshot.connectionState == ConnectionState.waiting;

        return Padding(
          padding: const EdgeInsets.all(40.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton(
                    icon: Icon(Icons.arrow_back, color: c.texto),
                    onPressed: widget.onBack,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Detalhes do Edital',
                    style: TextStyle(
                      fontFamily: TemaApp.fonteSerifada,
                      fontFamilyFallback: TemaApp.fallbackSerifada,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: c.texto,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 2,
                      child: Container(
                        padding: const EdgeInsets.all(32),
                        decoration: BoxDecoration(
                          color: c.superficie,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: c.borda),
                        ),
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${edital.titulo} — ${edital.orgao}',
                                style: TextStyle(
                                  fontFamily: TemaApp.fonteSerifada,
                                  fontFamilyFallback: TemaApp.fallbackSerifada,
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: c.texto,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Controle PNCP: ${edital.numeroControlePncp} • Situação: ${edital.situacao}',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: c.textoSutil,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                edital.objeto,
                                style: TextStyle(
                                  fontSize: 15,
                                  color: c.textoSecundario,
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                'Valor estimado: ${edital.valor}',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: c.sucesso,
                                ),
                              ),
                              const SizedBox(height: 22),
                              _buildResumoInteligente(c, edital),
                              const SizedBox(height: 20),
                              if (edital.linkOrigem != null &&
                                  edital.linkOrigem!.isNotEmpty)
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      _copiarLinkOrigem(edital.linkOrigem),
                                  icon: Icon(
                                    Icons.open_in_new,
                                    color: c.destaque,
                                  ),
                                  label: Text(
                                    'Copiar Link Oficial no Portal PNCP',
                                    style: TextStyle(color: c.destaque),
                                  ),
                                ),
                              const SizedBox(height: 28),
                              Text(
                                'Itens Licitados (PNCP)',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: c.texto,
                                ),
                              ),
                              const SizedBox(height: 14),
                              if (carregandoItens)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 16),
                                  child: CircularProgressIndicator(),
                                )
                              else if (edital.itens.isEmpty)
                                Text(
                                  'Nenhum item detalhado retornado pelo PNCP para esta compra.',
                                  style: TextStyle(color: c.textoSecundario),
                                )
                              else
                                ...edital.itens
                                    .map((item) => _buildBullet(c, item)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 28),
                    Expanded(
                      flex: 1,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Dados da Contratação',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: c.texto,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: c.escuro
                                  ? const Color(0xFF064E3B)
                                      .withValues(alpha: 0.24)
                                  : const Color(0xFFF0FDF4),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: c.escuro
                                    ? const Color(0xFF10B981)
                                        .withValues(alpha: 0.35)
                                    : const Color(0xFFBBF7D0),
                              ),
                            ),
                            child: Column(
                              children: [
                                _buildLinhaDado(
                                  c,
                                  'CNPJ Órgão',
                                  edital.cnpjOrgao,
                                ),
                                Divider(height: 20, color: c.borda),
                                _buildLinhaDado(
                                  c,
                                  'Localidade',
                                  '${edital.municipio} / ${edital.uf}',
                                ),
                                Divider(height: 20, color: c.borda),
                                _buildLinhaDado(
                                  c,
                                  'Total de Itens',
                                  '${edital.itens.length}',
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: _salvandoFunil
                                  ? null
                                  : () => _adicionarAoFunil(edital),
                              icon: const Icon(Icons.add, color: Colors.white),
                              label: Text(
                                _salvandoFunil
                                    ? 'Salvando...'
                                    : 'Adicionar ao Funil',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF059669),
                                elevation: 0,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 18),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                          ),
                          if (widget.onSimularDisputa != null) ...[
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                key: const Key('botao_simular_disputa_detalhes'),
                                onPressed: () =>
                                    widget.onSimularDisputa!(edital),
                                icon: const Icon(
                                  Icons.gavel_rounded,
                                  color: Colors.white,
                                ),
                                label: const Text(
                                  'Simular Pregão (Sandbox)',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF004CA3),
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 18,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBullet(CoresPainel c, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6, right: 10),
            child: CircleAvatar(radius: 3, backgroundColor: c.destaque),
          ),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: c.textoSecundario, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLinhaDado(CoresPainel c, String label, String valor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(color: c.textoSecundario, fontSize: 13),
        ),
        Flexible(
          child: Text(
            valor.isEmpty ? '-' : valor,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: c.texto,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }
}
