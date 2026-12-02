import 'package:flutter/material.dart';
import '../../configuracoes/tema_app.dart';
import '../../modelos/edital.dart';
import '../../servicos/api_servico.dart';

typedef BuscarEditaisPage = TelaBuscarEditais;

class TelaBuscarEditais extends StatefulWidget {
  final ValueChanged<Edital> onAnalisar;
  final String? ufInicial;
  final String? termoInicial;
  final int filtroNonce;

  const TelaBuscarEditais({
    super.key,
    required this.onAnalisar,
    this.ufInicial,
    this.termoInicial,
    this.filtroNonce = 0,
  });

  @override
  State<TelaBuscarEditais> createState() => _TelaBuscarEditaisState();
}

class _TelaBuscarEditaisState extends State<TelaBuscarEditais> {
  final TextEditingController _buscaController = TextEditingController();
  String? _ufSelecionada;
  String? _modalidadeSelecionada;
  String? _situacaoSelecionada;
  bool _apenasAcima100k = false;
  late Future<List<Edital>> _editaisFuture;

  static const _ufsFixas = {'SP', 'RJ', 'MG'};

  bool get _temFiltrosAtivos =>
      _buscaController.text.trim().isNotEmpty ||
      _ufSelecionada != null ||
      _modalidadeSelecionada != null ||
      _situacaoSelecionada != null ||
      _apenasAcima100k;

  @override
  void initState() {
    super.initState();
    _aplicarFiltrosExternos(carregar: false);
    _carregar();
  }

  @override
  void didUpdateWidget(covariant TelaBuscarEditais oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.filtroNonce != oldWidget.filtroNonce) {
      _aplicarFiltrosExternos(carregar: true);
    }
  }

  void _aplicarFiltrosExternos({required bool carregar}) {
    if (widget.ufInicial != null) {
      _ufSelecionada = widget.ufInicial;
    } else if (widget.termoInicial != null) {
      _ufSelecionada = null;
    }
    if (widget.termoInicial != null) {
      _buscaController.text = widget.termoInicial!;
    } else if (widget.ufInicial != null) {
      _buscaController.clear();
    }
    if (carregar) {
      _carregar();
    }
  }

  void _limparFiltros() {
    _buscaController.clear();
    _ufSelecionada = null;
    _modalidadeSelecionada = null;
    _situacaoSelecionada = null;
    _apenasAcima100k = false;
    _carregar();
  }

  @override
  void dispose() {
    _buscaController.dispose();
    super.dispose();
  }

  void _carregar() {
    setState(() {
      _editaisFuture = buscarLicitacoes(
        termo: _buscaController.text,
        uf: _ufSelecionada,
        valorMinimo: _apenasAcima100k ? 100000 : null,
        modalidade: _modalidadeSelecionada,
        situacao: _situacaoSelecionada,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = CoresPainel.of(context);
    final isCompact = MediaQuery.of(context).size.width < 760;

    return Padding(
      padding: EdgeInsets.all(isCompact ? 20.0 : 40.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: c.superficie,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.borda),
                  ),
                  child: TextField(
                    controller: _buscaController,
                    onSubmitted: (_) => _carregar(),
                    style: TextStyle(color: c.texto, fontSize: 14.5),
                    decoration: InputDecoration(
                      hintText:
                          'Buscar por objeto, órgão público ou município...',
                      hintStyle: TextStyle(color: c.textoSutil),
                      prefixIcon: Icon(Icons.search, color: c.textoSecundario),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _carregar,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF004CA3),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'Pesquisar',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              FilterChip(
                label: const Text('São Paulo (SP)'),
                selected: _ufSelecionada == 'SP',
                onSelected: (sel) {
                  _ufSelecionada = sel ? 'SP' : null;
                  _carregar();
                },
              ),
              FilterChip(
                label: const Text('Rio de Janeiro (RJ)'),
                selected: _ufSelecionada == 'RJ',
                onSelected: (sel) {
                  _ufSelecionada = sel ? 'RJ' : null;
                  _carregar();
                },
              ),
              FilterChip(
                label: const Text('Minas Gerais (MG)'),
                selected: _ufSelecionada == 'MG',
                onSelected: (sel) {
                  _ufSelecionada = sel ? 'MG' : null;
                  _carregar();
                },
              ),
              if (_ufSelecionada != null && !_ufsFixas.contains(_ufSelecionada))
                FilterChip(
                  label: Text('Estado: $_ufSelecionada'),
                  selected: true,
                  onSelected: (_) {
                    _ufSelecionada = null;
                    _carregar();
                  },
                ),
              FilterChip(
                label: const Text('Acima de R\$ 100k'),
                selected: _apenasAcima100k,
                onSelected: (sel) {
                  _apenasAcima100k = sel;
                  _carregar();
                },
              ),
              FilterChip(
                label: const Text('Pregão eletrônico'),
                selected: _modalidadeSelecionada == 'Pregão',
                onSelected: (sel) {
                  _modalidadeSelecionada = sel ? 'Pregão' : null;
                  _carregar();
                },
              ),
              FilterChip(
                label: const Text('Concorrência'),
                selected: _modalidadeSelecionada == 'Concorrência',
                onSelected: (sel) {
                  _modalidadeSelecionada = sel ? 'Concorrência' : null;
                  _carregar();
                },
              ),
              FilterChip(
                label: const Text('Dispensa'),
                selected: _modalidadeSelecionada == 'Dispensa',
                onSelected: (sel) {
                  _modalidadeSelecionada = sel ? 'Dispensa' : null;
                  _carregar();
                },
              ),
              FilterChip(
                label: const Text('Divulgada no PNCP'),
                selected: _situacaoSelecionada == 'Divulgada no PNCP',
                onSelected: (sel) {
                  _situacaoSelecionada = sel ? 'Divulgada no PNCP' : null;
                  _carregar();
                },
              ),
              if (_temFiltrosAtivos)
                ActionChip(
                  backgroundColor: c.escuro
                      ? const Color(0xFFDC2626).withValues(alpha: 0.16)
                      : const Color(0xFFFEF2F2),
                  side: BorderSide(
                    color: c.escuro
                        ? const Color(0xFFEF4444).withValues(alpha: 0.45)
                        : const Color(0xFFFCA5A5),
                  ),
                  avatar: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: c.escuro
                        ? const Color(0xFFFCA5A5)
                        : const Color(0xFFDC2626),
                  ),
                  label: Text(
                    'Limpar filtros',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: c.escuro
                          ? const Color(0xFFFCA5A5)
                          : const Color(0xFFB91C1C),
                    ),
                  ),
                  onPressed: _limparFiltros,
                ),
            ],
          ),
          const SizedBox(height: 24),
          Expanded(
            child: FutureBuilder<List<Edital>>(
              future: _editaisFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Erro ao consultar licitações: ${snapshot.error}',
                      style: TextStyle(color: c.textoSecundario),
                    ),
                  );
                }

                final lista = snapshot.data ?? [];
                if (lista.isEmpty) {
                  return Center(
                    child: Text(
                      'Nenhuma licitação encontrada para os filtros aplicados.',
                      style: TextStyle(fontSize: 16, color: c.textoSecundario),
                    ),
                  );
                }

                return ListView.separated(
                  itemCount: lista.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 16),
                  itemBuilder: (context, index) =>
                      _buildCardEdital(c, lista[index]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardEdital(CoresPainel c, Edital edital) {
    final local =
        [edital.municipio, edital.uf].where((s) => s.isNotEmpty).join(' - ');
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: c.superficie,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.borda),
        boxShadow: [
          BoxShadow(
            color: c.sombra,
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.destaqueFundo,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(Icons.account_balance, color: c.destaque, size: 26),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${edital.orgao} — ${edital.titulo}',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: c.texto,
                  ),
                ),
                if (local.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    '$local • PNCP: ${edital.numeroControlePncp}',
                    style: TextStyle(fontSize: 12.5, color: c.textoSutil),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  edital.objeto,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    color: c.textoSecundario,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Valor Estimado:',
                  style: TextStyle(fontSize: 12.5, color: c.textoSutil),
                ),
                Text(
                  edital.valor,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: c.sucesso,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          ElevatedButton(
            onPressed: () => widget.onAnalisar(edital),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF004CA3),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text(
              'Analisar Edital',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
