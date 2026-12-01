import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../configuracoes/tema_app.dart';
import '../../modelos/edital.dart';
import '../../servicos/api_servico.dart';

typedef DetalhesEditalPage = TelaDetalhesEdital;

class TelaDetalhesEdital extends StatefulWidget {
  final Edital edital;
  final VoidCallback onBack;

  const TelaDetalhesEdital({
    super.key,
    required this.edital,
    required this.onBack,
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
