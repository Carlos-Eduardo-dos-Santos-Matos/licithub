import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  double? _valorMinimo;
  double? _valorMaximo;
  bool _apenasAbertas = false;
  String _ordenarPor = 'recentes';
  late Future<ResultadoBuscaEditais> _editaisFuture;

  static const _ufsFixas = {'SP', 'RJ', 'MG'};

  static const List<({String sigla, String nome})> _todasUfs = [
    (sigla: 'AC', nome: 'Acre'),
    (sigla: 'AL', nome: 'Alagoas'),
    (sigla: 'AP', nome: 'Amapá'),
    (sigla: 'AM', nome: 'Amazonas'),
    (sigla: 'BA', nome: 'Bahia'),
    (sigla: 'CE', nome: 'Ceará'),
    (sigla: 'DF', nome: 'Distrito Federal'),
    (sigla: 'ES', nome: 'Espírito Santo'),
    (sigla: 'GO', nome: 'Goiás'),
    (sigla: 'MA', nome: 'Maranhão'),
    (sigla: 'MT', nome: 'Mato Grosso'),
    (sigla: 'MS', nome: 'Mato Grosso do Sul'),
    (sigla: 'MG', nome: 'Minas Gerais'),
    (sigla: 'PA', nome: 'Pará'),
    (sigla: 'PB', nome: 'Paraíba'),
    (sigla: 'PR', nome: 'Paraná'),
    (sigla: 'PE', nome: 'Pernambuco'),
    (sigla: 'PI', nome: 'Piauí'),
    (sigla: 'RJ', nome: 'Rio de Janeiro'),
    (sigla: 'RN', nome: 'Rio Grande do Norte'),
    (sigla: 'RS', nome: 'Rio Grande do Sul'),
    (sigla: 'RO', nome: 'Rondônia'),
    (sigla: 'RR', nome: 'Roraima'),
    (sigla: 'SC', nome: 'Santa Catarina'),
    (sigla: 'SP', nome: 'São Paulo'),
    (sigla: 'SE', nome: 'Sergipe'),
    (sigla: 'TO', nome: 'Tocantins'),
  ];

  static const List<({String id, String label})> _opcoesOrdenacao = [
    (id: 'recentes', label: 'Mais recentes'),
    (id: 'prazo_proximo', label: 'Prazo mais próximo'),
    (id: 'maior_valor', label: 'Maior valor'),
    (id: 'menor_valor', label: 'Menor valor'),
  ];

  static const List<({String label, double? min, double? max})> _faixasValor = [
    (label: 'Qualquer valor', min: null, max: null),
    (label: 'Até R\$ 80 mil — ME/EPP', min: null, max: 80000),
    (label: 'R\$ 80 mil a R\$ 500 mil', min: 80000, max: 500000),
    (label: 'Acima de R\$ 500 mil', min: 500000, max: null),
  ];

  bool get _temFaixaValorAvancada =>
      (_valorMinimo != null || _valorMaximo != null) &&
      !(_apenasAcima100k && _valorMinimo == 100000 && _valorMaximo == null);

  int get _qtdFiltrosAvancadosAtivos {
    int count = 0;
    if (_ufSelecionada != null && !_ufsFixas.contains(_ufSelecionada)) {
      count++;
    }
    if (_temFaixaValorAvancada) {
      count++;
    }
    if (_apenasAbertas) {
      count++;
    }
    return count;
  }

  bool get _temFiltrosAtivos =>
      _buscaController.text.trim().isNotEmpty ||
      _ufSelecionada != null ||
      _modalidadeSelecionada != null ||
      _situacaoSelecionada != null ||
      _apenasAcima100k ||
      _valorMinimo != null ||
      _valorMaximo != null ||
      _apenasAbertas;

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
    _valorMinimo = null;
    _valorMaximo = null;
    _apenasAbertas = false;
    _carregar();
  }

  @override
  void dispose() {
    _buscaController.dispose();
    super.dispose();
  }

  void _carregar() {
    final double? valorMinEfetivo =
        _valorMinimo ?? (_apenasAcima100k ? 100000 : null);
    setState(() {
      _editaisFuture = buscarLicitacoesComTotal(
        termo: _buscaController.text,
        uf: _ufSelecionada,
        valorMinimo: valorMinEfetivo,
        valorMaximo: _valorMaximo,
        modalidade: _modalidadeSelecionada,
        situacao: _situacaoSelecionada,
        apenasAbertas: _apenasAbertas,
        ordenarPor: _ordenarPor,
      );
    });
  }

  String _formatarNumeroInput(double? valor) {
    if (valor == null) return '';
    if (valor == valor.roundToDouble()) {
      return valor.toInt().toString();
    }
    return valor.toStringAsFixed(2).replaceAll('.', ',');
  }

  double? _parseValorMonetario(String texto) {
    final limpo = texto.trim();
    if (limpo.isEmpty) return null;
    final normalizado = limpo.contains(',')
        ? limpo.replaceAll('.', '').replaceAll(',', '.')
        : limpo.replaceAll(',', '.');
    final parsed = double.tryParse(normalizado);
    if (parsed == null || parsed <= 0) return null;
    return parsed;
  }

  Future<void> _abrirModalMaisFiltros() async {
    final c = CoresPainel.of(context);
    String? ufTemp = _ufSelecionada;
    double? valorMinTemp = _valorMinimo ?? (_apenasAcima100k ? 100000 : null);
    double? valorMaxTemp = _valorMaximo;
    bool apenasAbertasTemp = _apenasAbertas;

    final minController = TextEditingController(
      text: _formatarNumeroInput(valorMinTemp),
    );
    final maxController = TextEditingController(
      text: _formatarNumeroInput(valorMaxTemp),
    );

    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setModalState) {
              bool faixaSelecionada(double? min, double? max) {
                return valorMinTemp == min && valorMaxTemp == max;
              }

              void selecionarFaixa(double? min, double? max) {
                setModalState(() {
                  valorMinTemp = min;
                  valorMaxTemp = max;
                  minController.text = _formatarNumeroInput(min);
                  maxController.text = _formatarNumeroInput(max);
                });
              }

              void limparNoModal() {
                setModalState(() {
                  ufTemp = null;
                  valorMinTemp = null;
                  valorMaxTemp = null;
                  apenasAbertasTemp = false;
                  minController.clear();
                  maxController.clear();
                });
              }

              return Dialog(
                backgroundColor: c.superficie,
                surfaceTintColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: c.borda),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: c.destaqueFundo,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                Icons.tune_rounded,
                                color: c.destaque,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Mais filtros',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: c.texto,
                                    ),
                                  ),
                                  Text(
                                    'Refine sua busca por estado, faixa de valor e prazo.',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: c.textoSecundario,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () =>
                                  Navigator.of(dialogContext).pop(),
                              icon: Icon(
                                Icons.close_rounded,
                                color: c.textoSecundario,
                              ),
                              tooltip: 'Fechar',
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Divider(height: 1, color: c.borda),
                        const SizedBox(height: 20),

                        // 1. Dropdown de Estado (UF)
                        Text(
                          'Estado (UF)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: c.texto,
                          ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String?>(
                          initialValue: ufTemp,
                          isExpanded: true,
                          dropdownColor: c.superficie,
                          style: TextStyle(
                            color: c.texto,
                            fontSize: 14,
                            fontFamily: TemaApp.fonteSemSerifa,
                          ),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: c.superficieElevada,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: c.borda),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                color: c.destaque,
                                width: 1.4,
                              ),
                            ),
                          ),
                          items: [
                            DropdownMenuItem<String?>(
                              value: null,
                              child: Text(
                                'Todos os estados',
                                style: TextStyle(color: c.texto),
                              ),
                            ),
                            for (final uf in _todasUfs)
                              DropdownMenuItem<String?>(
                                value: uf.sigla,
                                child: Text(
                                  '${uf.sigla} — ${uf.nome}',
                                  style: TextStyle(color: c.texto),
                                ),
                              ),
                          ],
                          onChanged: (valor) {
                            setModalState(() => ufTemp = valor);
                          },
                        ),
                        const SizedBox(height: 20),

                        // 2. Faixa de Valor (opções rápidas + campos opcionais)
                        Text(
                          'Faixa de valor estimado',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: c.texto,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final faixa in _faixasValor)
                              ChoiceChip(
                                label: Text(faixa.label),
                                selected: faixaSelecionada(
                                  faixa.min,
                                  faixa.max,
                                ),
                                onSelected: (_) =>
                                    selecionarFaixa(faixa.min, faixa.max),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _buildCampoValorModal(
                                c: c,
                                label: 'Valor mínimo',
                                controller: minController,
                                onChanged: (v) {
                                  setModalState(() {
                                    valorMinTemp = _parseValorMonetario(v);
                                  });
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildCampoValorModal(
                                c: c,
                                label: 'Valor máximo',
                                controller: maxController,
                                onChanged: (v) {
                                  setModalState(() {
                                    valorMaxTemp = _parseValorMonetario(v);
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        // 3. Switch "Somente propostas abertas"
                        Container(
                          decoration: BoxDecoration(
                            color: c.superficieElevada,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: c.borda),
                          ),
                          child: SwitchListTile(
                            value: apenasAbertasTemp,
                            onChanged: (val) {
                              setModalState(() => apenasAbertasTemp = val);
                            },
                            activeThumbColor: Colors.white,
                            activeTrackColor: const Color(0xFF004CA3),
                            inactiveThumbColor: c.textoSutil,
                            inactiveTrackColor: c.borda,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 2,
                            ),
                            title: Text(
                              'Somente propostas abertas',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: c.texto,
                              ),
                            ),
                            subtitle: Text(
                              'Oculta editais cujo prazo de envio já foi encerrado.',
                              style: TextStyle(
                                fontSize: 12,
                                color: c.textoSecundario,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),

                        // 4. Botões de ação
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            OutlinedButton(
                              onPressed: limparNoModal,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: c.textoSecundario,
                                side: BorderSide(color: c.borda),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(9),
                                ),
                              ),
                              child: const Text(
                                'Limpar filtros',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                            const SizedBox(width: 10),
                            ElevatedButton(
                              onPressed: () {
                                final minFinal = _parseValorMonetario(
                                  minController.text,
                                );
                                final maxFinal = _parseValorMonetario(
                                  maxController.text,
                                );
                                Navigator.of(dialogContext).pop();
                                _ufSelecionada = ufTemp;
                                _valorMinimo = minFinal;
                                _valorMaximo = maxFinal;
                                _apenasAcima100k =
                                    minFinal == 100000 && maxFinal == null;
                                _apenasAbertas = apenasAbertasTemp;
                                _carregar();
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF004CA3),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(9),
                                ),
                              ),
                              child: const Text(
                                'Aplicar filtros',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      );
    } finally {
      minController.dispose();
      maxController.dispose();
    }
  }

  Widget _buildCampoValorModal({
    required CoresPainel c,
    required String label,
    required TextEditingController controller,
    required ValueChanged<String> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: c.textoSecundario,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          onChanged: onChanged,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
          ],
          style: TextStyle(color: c.texto, fontSize: 13.5),
          decoration: InputDecoration(
            prefixText: 'R\$ ',
            prefixStyle: TextStyle(color: c.textoSutil, fontSize: 13.5),
            hintText: '0,00',
            hintStyle: TextStyle(color: c.textoSutil),
            filled: true,
            fillColor: c.superficieElevada,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: c.borda),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: c.destaque, width: 1.4),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBotaoMaisFiltros(CoresPainel c) {
    final qtdAtivos = _qtdFiltrosAvancadosAtivos;
    final temAtivos = qtdAtivos > 0;

    return ActionChip(
      backgroundColor: temAtivos ? c.destaqueFundo : c.superficie,
      side: BorderSide(
        color: temAtivos ? const Color(0xFF004CA3) : c.borda,
        width: temAtivos ? 1.2 : 1.0,
      ),
      avatar: Icon(
        Icons.tune_rounded,
        size: 16,
        color: temAtivos ? c.destaque : c.textoSecundario,
      ),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Mais filtros',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: temAtivos ? c.destaque : c.texto,
            ),
          ),
          if (temAtivos) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: const Color(0xFF004CA3),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$qtdAtivos',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ],
      ),
      onPressed: _abrirModalMaisFiltros,
    );
  }

  Widget _buildBarraResultadosEOrdenacao(
    CoresPainel c, {
    required int? totalEncontrado,
    required bool carregando,
  }) {
    final String textoContagem;
    if (carregando) {
      textoContagem = 'Buscando editais...';
    } else if (totalEncontrado == null) {
      textoContagem = 'Resultados';
    } else if (totalEncontrado == 1) {
      textoContagem = '1 edital encontrado';
    } else {
      textoContagem = '$totalEncontrado editais encontrados';
    }

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 10,
      children: [
        Text(
          textoContagem,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: c.textoSecundario,
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Ordenar por:',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: c.textoSecundario,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: c.superficie,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: c.borda),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _ordenarPor,
                  isDense: true,
                  dropdownColor: c.superficie,
                  icon: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: c.textoSecundario,
                  ),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: c.texto,
                    fontFamily: TemaApp.fonteSemSerifa,
                  ),
                  items: [
                    for (final opt in _opcoesOrdenacao)
                      DropdownMenuItem<String>(
                        value: opt.id,
                        child: Text(opt.label),
                      ),
                  ],
                  onChanged: (novo) {
                    if (novo == null || novo == _ordenarPor) return;
                    _ordenarPor = novo;
                    _carregar();
                  },
                ),
              ),
            ),
          ],
        ),
      ],
    );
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
                  if (sel) {
                    _valorMinimo = 100000;
                    _valorMaximo = null;
                  } else if (_valorMinimo == 100000 && _valorMaximo == null) {
                    _valorMinimo = null;
                  }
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
              _buildBotaoMaisFiltros(c),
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
          const SizedBox(height: 18),
          Expanded(
            child: FutureBuilder<ResultadoBuscaEditais>(
              future: _editaisFuture,
              builder: (context, snapshot) {
                final carregando =
                    snapshot.connectionState == ConnectionState.waiting;
                final resultado = snapshot.data;
                final lista = resultado?.itens ?? const <Edital>[];

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildBarraResultadosEOrdenacao(
                      c,
                      totalEncontrado: resultado?.total,
                      carregando: carregando,
                    ),
                    const SizedBox(height: 14),
                    Expanded(
                      child: Builder(
                        builder: (_) {
                          if (carregando) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }

                          if (snapshot.hasError) {
                            return Center(
                              child: Text(
                                'Erro ao consultar licitações: ${snapshot.error}',
                                style: TextStyle(color: c.textoSecundario),
                              ),
                            );
                          }

                          if (lista.isEmpty) {
                            return Center(
                              child: Text(
                                'Nenhuma licitação encontrada para os filtros aplicados.',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: c.textoSecundario,
                                ),
                              ),
                            );
                          }

                          return ListView.separated(
                            itemCount: lista.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 16),
                            itemBuilder: (context, index) =>
                                _buildCardEdital(c, lista[index]),
                          );
                        },
                      ),
                    ),
                  ],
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
