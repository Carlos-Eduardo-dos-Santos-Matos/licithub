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
  double? _valorMinimo;
  double? _valorMaximo;
  bool _apenasAbertas = false;
  String _ordenarPor = 'recentes';
  late Future<ResultadoBuscaEditais> _editaisFuture;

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

  static const List<({String? valor, String label})> _opcoesModalidade = [
    (valor: null, label: 'Todas as modalidades'),
    (valor: 'Pregão', label: 'Pregão Eletrônico'),
    (valor: 'Concorrência', label: 'Concorrência'),
    (valor: 'Dispensa', label: 'Dispensa'),
    (valor: 'Inexigibilidade', label: 'Inexigibilidade'),
    (valor: 'Diálogo Competitivo', label: 'Diálogo Competitivo'),
    (valor: 'Concurso', label: 'Concurso'),
  ];

  static const List<({String? valor, String label})> _opcoesSituacao = [
    (valor: null, label: 'Todas'),
    (valor: 'Divulgada no PNCP', label: 'Divulgada no PNCP'),
    (valor: 'Suspensa', label: 'Suspensa'),
    (valor: 'Revogada', label: 'Revogada'),
    (valor: 'Anulada', label: 'Anulada'),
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
    (label: 'Acima de R\$ 100 mil', min: 100000, max: null),
    (label: 'Acima de R\$ 500 mil', min: 500000, max: null),
  ];

  int get _qtdFiltrosAtivos {
    int count = 0;
    if (_ufSelecionada != null) count++;
    if (_modalidadeSelecionada != null) count++;
    if (_situacaoSelecionada != null) count++;
    if (_valorMinimo != null || _valorMaximo != null) count++;
    if (_apenasAbertas) count++;
    return count;
  }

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

  @override
  void dispose() {
    _buscaController.dispose();
    super.dispose();
  }

  void _carregar() {
    setState(() {
      _editaisFuture = buscarLicitacoesComTotal(
        termo: _buscaController.text,
        uf: _ufSelecionada,
        valorMinimo: _valorMinimo,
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

  Future<void> _abrirModalFiltros() async {
    final c = CoresPainel.of(context);
    String? ufTemp = _ufSelecionada;
    String? modalidadeTemp = _modalidadeSelecionada;
    String? situacaoTemp = _situacaoSelecionada;
    double? valorMinTemp = _valorMinimo;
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
                  modalidadeTemp = null;
                  situacaoTemp = null;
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
                  constraints: const BoxConstraints(
                    maxWidth: 560,
                    maxHeight: 720,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Cabeçalho do modal
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 20, 16, 16),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: c.destaqueFundo,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                Icons.filter_alt_outlined,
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
                                    'Filtros',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: c.texto,
                                    ),
                                  ),
                                  Text(
                                    'Configure estado, modalidade, situação e faixa de valor.',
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
                      ),
                      Divider(height: 1, color: c.borda),

                      // Corpo rolável com seções organizadas
                      Flexible(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // 1. Estado (UF)
                              _buildTituloSecaoModal(c, 'Estado (UF)'),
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
                              const SizedBox(height: 22),

                              // 2. Modalidade
                              _buildTituloSecaoModal(c, 'Modalidade'),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final opt in _opcoesModalidade)
                                    ChoiceChip(
                                      label: Text(opt.label),
                                      selected: modalidadeTemp == opt.valor,
                                      onSelected: (_) {
                                        setModalState(
                                          () => modalidadeTemp = opt.valor,
                                        );
                                      },
                                    ),
                                ],
                              ),
                              const SizedBox(height: 22),

                              // 3. Situação + Somente propostas abertas
                              _buildTituloSecaoModal(c, 'Situação'),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final opt in _opcoesSituacao)
                                    ChoiceChip(
                                      label: Text(opt.label),
                                      selected: situacaoTemp == opt.valor,
                                      onSelected: (_) {
                                        setModalState(
                                          () => situacaoTemp = opt.valor,
                                        );
                                      },
                                    ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Container(
                                decoration: BoxDecoration(
                                  color: c.superficieElevada,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: c.borda),
                                ),
                                child: SwitchListTile(
                                  value: apenasAbertasTemp,
                                  onChanged: (val) {
                                    setModalState(
                                      () => apenasAbertasTemp = val,
                                    );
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
                                      fontSize: 13.5,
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
                              const SizedBox(height: 22),

                              // 4. Faixa de Valor
                              _buildTituloSecaoModal(c, 'Faixa de Valor'),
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
                                      label: 'Valor Mínimo',
                                      controller: minController,
                                      onChanged: (v) {
                                        setModalState(() {
                                          valorMinTemp =
                                              _parseValorMonetario(v);
                                        });
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _buildCampoValorModal(
                                      c: c,
                                      label: 'Valor Máximo',
                                      controller: maxController,
                                      onChanged: (v) {
                                        setModalState(() {
                                          valorMaxTemp =
                                              _parseValorMonetario(v);
                                        });
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Rodapé do modal
                      Divider(height: 1, color: c.borda),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 14, 24, 18),
                        child: Row(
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
                                _modalidadeSelecionada = modalidadeTemp;
                                _situacaoSelecionada = situacaoTemp;
                                _valorMinimo = minFinal;
                                _valorMaximo = maxFinal;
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
                      ),
                    ],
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

  Widget _buildTituloSecaoModal(CoresPainel c, String titulo) {
    return Text(
      titulo,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: c.texto,
      ),
    );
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

  Widget _buildBotaoFiltros(CoresPainel c) {
    final qtdAtivos = _qtdFiltrosAtivos;
    final temAtivos = qtdAtivos > 0;

    return SizedBox(
      height: 50,
      child: OutlinedButton(
        onPressed: _abrirModalFiltros,
        style: OutlinedButton.styleFrom(
          backgroundColor: temAtivos ? c.destaqueFundo : c.superficie,
          foregroundColor: temAtivos ? c.destaque : c.texto,
          side: BorderSide(
            color: temAtivos ? const Color(0xFF004CA3) : c.borda,
            width: temAtivos ? 1.3 : 1.0,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.filter_alt_outlined,
              size: 18,
              color: temAtivos ? c.destaque : c.textoSecundario,
            ),
            const SizedBox(width: 7),
            Text(
              'Filtros',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: temAtivos ? c.destaque : c.texto,
              ),
            ),
            if (temAtivos) ...[
              const SizedBox(width: 7),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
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
      ),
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
    final largura = MediaQuery.of(context).size.width;
    final isCompact = largura < 760;
    final empilharBusca = largura < 560;

    final campoBusca = Container(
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
          hintText: 'Buscar por objeto, órgão público ou município...',
          hintStyle: TextStyle(color: c.textoSutil),
          prefixIcon: Icon(Icons.search, color: c.textoSecundario),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 15),
        ),
      ),
    );

    final botaoPesquisar = SizedBox(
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
    );

    final botaoFiltros = _buildBotaoFiltros(c);

    return Padding(
      padding: EdgeInsets.all(isCompact ? 20.0 : 40.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (empilharBusca) ...[
            campoBusca,
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: botaoPesquisar),
                const SizedBox(width: 10),
                botaoFiltros,
              ],
            ),
          ] else
            Row(
              children: [
                Expanded(child: campoBusca),
                const SizedBox(width: 10),
                botaoPesquisar,
                const SizedBox(width: 10),
                botaoFiltros,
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
