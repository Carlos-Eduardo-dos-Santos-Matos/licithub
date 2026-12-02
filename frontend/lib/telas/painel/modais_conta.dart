import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../componentes/app_dialog.dart';
import '../../configuracoes/tema_app.dart';
import '../../modelos/perfil_empresa_cofre.dart';
import '../../servicos/api_servico.dart';
import '../../servicos/cofre_servico.dart';
import '../../util/format_edital.dart';

/// Preferências sincronizadas com o MySQL (tb_empresas_regioes e tb_filtros_alertas)
/// com cache/fallback em SharedPreferences isolado por conta.
class PreferenciasConta {
  static const _kPerfilLicitacoes = 'licithub_perfil_licitacoes';
  static const _kAlertasNotificacoes = 'licithub_alertas_notificacoes';

  static String get _kPerfilPorConta {
    final e = SessaoUsuario.emailUsuario.trim().toLowerCase();
    return e.isEmpty ? _kPerfilLicitacoes : '${_kPerfilLicitacoes}_$e';
  }

  static bool get _temSessaoRemota {
    final t = SessaoUsuario.accessToken;
    return t != null &&
        t.isNotEmpty &&
        !t.startsWith('local-') &&
        !t.startsWith('local_');
  }

  static Future<Map<String, dynamic>> carregarPerfilLicitacoes() async {
    final prefs = await SharedPreferences.getInstance();

    if (_temSessaoRemota) {
      try {
        final resp = await http.get(
          Uri.parse('$apiLicitacoesUrl/api/perfil-licitacoes'),
          headers: SessaoUsuario.headersAutenticados,
        );
        if (resp.statusCode == 200 && resp.body.trim().isNotEmpty) {
          final map = jsonDecode(resp.body);
          if (map is Map<String, dynamic>) {
            await prefs.setString(_kPerfilPorConta, jsonEncode(map));
            await prefs.setString(_kPerfilLicitacoes, jsonEncode(map));
            return map;
          }
        }
      } catch (_) {}
    }

    final rawConta = prefs.getString(_kPerfilPorConta);
    if (rawConta != null && rawConta.isNotEmpty) {
      try {
        final map = jsonDecode(rawConta);
        if (map is Map<String, dynamic>) return map;
      } catch (_) {}
    }

    final raw = prefs.getString(_kPerfilLicitacoes);
    if (raw != null && raw.isNotEmpty) {
      try {
        final map = jsonDecode(raw);
        if (map is Map<String, dynamic>) return map;
      } catch (_) {}
    }
    return {
      'ufs': <String>['SP'],
      'palavrasChave': 'Tecnologia da Informação, Software, Cloud',
      'faixaValor': 'ACIMA_100K',
      'valorMinimo': 10000.0,
      'valorMaximo': 800000.0,
      'modalidades': <String>['Pregão', 'Dispensa'],
    };
  }

  static Future<void> salvarPerfilLicitacoes(Map<String, dynamic> dados) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPerfilPorConta, jsonEncode(dados));
    await prefs.setString(_kPerfilLicitacoes, jsonEncode(dados));

    if (_temSessaoRemota) {
      try {
        await http.put(
          Uri.parse('$apiLicitacoesUrl/api/perfil-licitacoes'),
          headers: SessaoUsuario.headersAutenticados,
          body: jsonEncode(dados),
        );
      } catch (_) {}
    }
  }

  static Future<Map<String, dynamic>> carregarAlertas() async {
    final prefs = await SharedPreferences.getInstance();

    if (_temSessaoRemota) {
      try {
        final resp = await http.get(
          Uri.parse('$apiLicitacoesUrl/api/alertas-config'),
          headers: SessaoUsuario.headersAutenticados,
        );
        if (resp.statusCode == 200 && resp.body.trim().isNotEmpty) {
          final map = jsonDecode(resp.body);
          if (map is Map<String, dynamic>) {
            await prefs.setString(_kAlertasNotificacoes, jsonEncode(map));
            return map;
          }
        }
      } catch (_) {}
    }

    final raw = prefs.getString(_kAlertasNotificacoes);
    if (raw != null && raw.isNotEmpty) {
      try {
        final map = jsonDecode(raw);
        if (map is Map<String, dynamic>) return map;
      } catch (_) {}
    }
    return {
      'certidoesVencendo': true,
      'antecedenciaCertidoesDias': 15,
      'novosEditaisPncp': true,
      'prazosFunil': true,
      'resumoSemanal': false,
      'canalEmail': true,
      'canalPainel': true,
    };
  }

  static Future<void> salvarAlertas(Map<String, dynamic> dados) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kAlertasNotificacoes, jsonEncode(dados));

    if (_temSessaoRemota) {
      try {
        await http.put(
          Uri.parse('$apiLicitacoesUrl/api/alertas-config'),
          headers: SessaoUsuario.headersAutenticados,
          body: jsonEncode(dados),
        );
      } catch (_) {}
    }
  }
}

/// Modal 1: Perfil de Licitações (UFs em Autocomplete múltiplo, palavras-chave em chips,
/// modalidades e faixa de valor com CurrencyField mín/máx).
class DialogPerfilLicitacoes extends StatefulWidget {
  final void Function({String? uf, String? termo})? onAplicarNaBusca;
  final VoidCallback? onVerRecomendacoes;

  const DialogPerfilLicitacoes({
    super.key,
    this.onAplicarNaBusca,
    this.onVerRecomendacoes,
  });

  @override
  State<DialogPerfilLicitacoes> createState() => _DialogPerfilLicitacoesState();
}

class _DialogPerfilLicitacoesState extends State<DialogPerfilLicitacoes> {
  static const List<String> _modalidadesDisponiveis = [
    'Pregão',
    'Concorrência',
    'Dispensa',
    'Inexigibilidade',
    'Credenciamento',
  ];

  static const List<String> _sugestoesPalavras = [
    'Tecnologia da Informação',
    'Software',
    'Cloud',
    'Suporte Técnico',
    'Equipamentos de Informática',
    'Infraestrutura',
    'Mobiliário',
    'Saúde e Hospitalar',
    'Obras e Engenharia',
    'Limpeza e Conservação',
    'Segurança Patrimonial',
    'Energia Solar',
  ];

  final TextEditingController _valorMinCtrl = TextEditingController();
  final TextEditingController _valorMaxCtrl = TextEditingController();
  TextEditingController? _ufInputCtrl;
  TextEditingController? _palavraInputCtrl;

  Set<String> _ufsSelecionadas = {'SP'};
  List<String> _palavrasChips = [];
  Set<String> _modalidadesSelecionadas = {'Pregão', 'Dispensa'};
  bool _carregando = true;
  String? _erroValor;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _valorMinCtrl.dispose();
    _valorMaxCtrl.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    final dados = await PreferenciasConta.carregarPerfilLicitacoes();
    if (!mounted) return;
    final rawPalavras = (dados['palavrasChave'] ?? '').toString();
    final minVal = (dados['valorMinimo'] as num?)?.toDouble();
    final maxVal = (dados['valorMaximo'] as num?)?.toDouble();

    setState(() {
      _ufsSelecionadas =
          ((dados['ufs'] as List<dynamic>?) ?? ['SP']).map((e) => '$e').toSet();
      _palavrasChips = rawPalavras
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      _modalidadesSelecionadas =
          ((dados['modalidades'] as List<dynamic>?) ?? ['Pregão'])
              .map((e) => '$e')
              .toSet();
      _valorMinCtrl.text =
          minVal != null ? formatarValorPtBrSemSimbolo(minVal) : '';
      _valorMaxCtrl.text =
          maxVal != null ? formatarValorPtBrSemSimbolo(maxVal) : '';
      _carregando = false;
    });
  }

  void _adicionarPalavra(String raw) {
    final limpo = raw.trim();
    if (limpo.isEmpty) return;
    if (!_palavrasChips.any((p) => p.toLowerCase() == limpo.toLowerCase())) {
      setState(() => _palavrasChips.add(limpo));
    }
    _palavraInputCtrl?.clear();
  }

  Future<void> _salvarEVerRecomendacoes() async {
    final minVal = parseValorPtBr(_valorMinCtrl.text);
    final maxVal = parseValorPtBr(_valorMaxCtrl.text);

    if (minVal != null && maxVal != null && maxVal < minVal) {
      setState(() {
        _erroValor = 'O valor máximo não pode ser menor que o valor mínimo.';
      });
      return;
    }

    String faixaCompat = 'QUALQUER';
    if (minVal != null && minVal >= 500000) {
      faixaCompat = 'ACIMA_500K';
    } else if (minVal != null && minVal >= 100000) {
      faixaCompat = 'ACIMA_100K';
    } else if (maxVal != null && maxVal <= 100000) {
      faixaCompat = 'ATE_100K';
    }

    await PreferenciasConta.salvarPerfilLicitacoes({
      'ufs': _ufsSelecionadas.toList(),
      'palavrasChave': _palavrasChips.join(', '),
      'faixaValor': faixaCompat,
      'valorMinimo': minVal,
      'valorMaximo': maxVal,
      'modalidades': _modalidadesSelecionadas.toList(),
    });
    if (!mounted) return;
    Navigator.of(context).pop();

    if (widget.onVerRecomendacoes != null) {
      widget.onVerRecomendacoes!();
    } else if (widget.onAplicarNaBusca != null) {
      widget.onAplicarNaBusca!(
        uf: _ufsSelecionadas.isNotEmpty ? _ufsSelecionadas.first : null,
        termo: _palavrasChips.isNotEmpty ? _palavrasChips.first : null,
      );
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Perfil de licitações salvo com sucesso.'),
        backgroundColor: Color(0xFF059669),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = CoresPainel.of(context);

    return AppDialog(
      icon: Icons.tune_rounded,
      title: 'Perfil de Licitações',
      maxWidth: 560,
      content: _carregando
          ? const SizedBox(
              height: 180,
              child: Center(child: CircularProgressIndicator()),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Configure os interesses da sua empresa para priorizar oportunidades e recomendações do PNCP.',
                  style: TextStyle(fontSize: 13, color: c.textoSecundario),
                ),
                const SizedBox(height: 18),
                DialogSection(
                  title: 'Estados (UFs) de atuação',
                  subtitle: 'Selecione uma ou mais entre as 27 UFs.',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Autocomplete<String>(
                              optionsBuilder: (textEditingValue) {
                                final q =
                                    textEditingValue.text.trim().toUpperCase();
                                return todasUfsBrasil.where((uf) {
                                  if (_ufsSelecionadas.contains(uf)) {
                                    return false;
                                  }
                                  return q.isEmpty || uf.contains(q);
                                });
                              },
                              onSelected: (uf) {
                                setState(() => _ufsSelecionadas.add(uf));
                                _ufInputCtrl?.clear();
                              },
                              fieldViewBuilder:
                                  (ctx, ctrl, focusNode, onSubmitted) {
                                _ufInputCtrl = ctrl;
                                return TextField(
                                  controller: ctrl,
                                  focusNode: focusNode,
                                  decoration: const InputDecoration(
                                    labelText: 'Adicionar UF',
                                    hintText: 'Ex.: SP, RJ, MG...',
                                    prefixIcon:
                                        Icon(Icons.location_on_outlined, size: 18),
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                if (_ufsSelecionadas.length ==
                                    todasUfsBrasil.length) {
                                  _ufsSelecionadas = {'SP'};
                                } else {
                                  _ufsSelecionadas =
                                      todasUfsBrasil.toSet();
                                }
                              });
                            },
                            child: Text(
                              _ufsSelecionadas.length == todasUfsBrasil.length
                                  ? 'Limpar'
                                  : 'Todas (27)',
                            ),
                          ),
                        ],
                      ),
                      if (_ufsSelecionadas.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _ufsSelecionadas.map((uf) {
                            return Chip(
                              label: Text(uf),
                              onDeleted: () =>
                                  setState(() => _ufsSelecionadas.remove(uf)),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Divider(height: 1, color: c.borda),
                ),
                DialogSection(
                  title: 'Segmentos e palavras-chave',
                  subtitle: 'Digite e pressione Enter ou escolha uma sugestão.',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Autocomplete<String>(
                        optionsBuilder: (textEditingValue) {
                          final q = textEditingValue.text.trim().toLowerCase();
                          return _sugestoesPalavras.where((item) {
                            if (_palavrasChips.any(
                              (p) => p.toLowerCase() == item.toLowerCase(),
                            )) {
                              return false;
                            }
                            return q.isEmpty || item.toLowerCase().contains(q);
                          });
                        },
                        onSelected: _adicionarPalavra,
                        fieldViewBuilder: (ctx, ctrl, focusNode, onSubmitted) {
                          _palavraInputCtrl = ctrl;
                          return TextField(
                            controller: ctrl,
                            focusNode: focusNode,
                            onSubmitted: (v) => _adicionarPalavra(v),
                            decoration: InputDecoration(
                              labelText: 'Adicionar palavra-chave',
                              hintText: 'Ex.: Software, Cloud, Mobiliário...',
                              border: const OutlineInputBorder(),
                              isDense: true,
                              suffixIcon: IconButton(
                                tooltip: 'Adicionar',
                                icon: const Icon(Icons.add_rounded),
                                onPressed: () => _adicionarPalavra(ctrl.text),
                              ),
                            ),
                          );
                        },
                      ),
                      if (_palavrasChips.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _palavrasChips.map((palavra) {
                            return Chip(
                              label: Text(palavra),
                              onDeleted: () => setState(
                                () => _palavrasChips.remove(palavra),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Divider(height: 1, color: c.borda),
                ),
                DialogSection(
                  title: 'Modalidades preferenciais',
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _modalidadesDisponiveis.map((mod) {
                      final sel = _modalidadesSelecionadas.contains(mod);
                      return FilterChip(
                        label: Text(mod),
                        selected: sel,
                        onSelected: (v) {
                          setState(() {
                            if (v) {
                              _modalidadesSelecionadas.add(mod);
                            } else {
                              _modalidadesSelecionadas.remove(mod);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Divider(height: 1, color: c.borda),
                ),
                DialogSection(
                  title: 'Faixa de valor estimado',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: CurrencyField(
                              controller: _valorMinCtrl,
                              label: 'Valor mínimo',
                              onChanged: (_) =>
                                  setState(() => _erroValor = null),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: CurrencyField(
                              controller: _valorMaxCtrl,
                              label: 'Valor máximo',
                              onChanged: (_) =>
                                  setState(() => _erroValor = null),
                            ),
                          ),
                        ],
                      ),
                      if (_erroValor != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _erroValor!,
                          style: const TextStyle(
                            color: Color(0xFFDC2626),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: _carregando ? null : _salvarEVerRecomendacoes,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF004CA3),
            foregroundColor: Colors.white,
          ),
          child: const Text('Salvar e ver recomendações'),
        ),
      ],
    );
  }
}

/// Modal 2: Alertas e Notificações (certidões com antecedência 7/15/30 dias, PNCP, funil e canais Checkbox).
class DialogAlertasNotificacoes extends StatefulWidget {
  const DialogAlertasNotificacoes({super.key});

  @override
  State<DialogAlertasNotificacoes> createState() =>
      _DialogAlertasNotificacoesState();
}

class _DialogAlertasNotificacoesState extends State<DialogAlertasNotificacoes> {
  bool _certidoesVencendo = true;
  int _antecedenciaCertidoesDias = 15;
  bool _novosEditaisPncp = true;
  bool _prazosFunil = true;
  bool _resumoSemanal = false;
  bool _canalEmail = true;
  bool _canalPainel = true;
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    final dados = await PreferenciasConta.carregarAlertas();
    if (!mounted) return;
    final dias = (dados['antecedenciaCertidoesDias'] as num?)?.toInt() ?? 15;
    setState(() {
      _certidoesVencendo = dados['certidoesVencendo'] == true;
      _antecedenciaCertidoesDias =
          const [7, 15, 30].contains(dias) ? dias : 15;
      _novosEditaisPncp = dados['novosEditaisPncp'] == true;
      _prazosFunil = dados['prazosFunil'] == true;
      _resumoSemanal = dados['resumoSemanal'] == true;
      _canalEmail = dados['canalEmail'] == true;
      _canalPainel = dados['canalPainel'] == true;
      _carregando = false;
    });
  }

  Future<void> _salvar() async {
    await PreferenciasConta.salvarAlertas({
      'certidoesVencendo': _certidoesVencendo,
      'antecedenciaCertidoesDias': _antecedenciaCertidoesDias,
      'novosEditaisPncp': _novosEditaisPncp,
      'prazosFunil': _prazosFunil,
      'resumoSemanal': _resumoSemanal,
      'canalEmail': _canalEmail,
      'canalPainel': _canalPainel,
    });
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Preferências de alertas atualizadas.'),
        backgroundColor: Color(0xFF059669),
      ),
    );
  }

  Widget _linhaSwitchAlerta({
    required CoresPainel c,
    required IconData icone,
    required String titulo,
    required String subtitulo,
    required bool valor,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        Icon(icone, size: 20, color: c.destaque),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                  color: c.texto,
                ),
              ),
              Text(
                subtitulo,
                style: TextStyle(fontSize: 12, color: c.textoSecundario),
              ),
            ],
          ),
        ),
        SwitchPadrao(value: valor, onChanged: onChanged),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = CoresPainel.of(context);

    return AppDialog(
      icon: Icons.notifications_outlined,
      title: 'Alertas e Notificações',
      maxWidth: 500,
      content: _carregando
          ? const SizedBox(
              height: 180,
              child: Center(child: CircularProgressIndicator()),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DialogSection(
                  title: 'Eventos monitorados',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _linhaSwitchAlerta(
                        c: c,
                        icone: Icons.verified_user_outlined,
                        titulo: 'Vencimento de certidões',
                        subtitulo:
                            'Avisar sobre documentos próximos do vencimento.',
                        valor: _certidoesVencendo,
                        onChanged: (v) =>
                            setState(() => _certidoesVencendo = v),
                      ),
                      if (_certidoesVencendo) ...[
                        const SizedBox(height: 12),
                        DropdownButtonFormField<int>(
                          initialValue: _antecedenciaCertidoesDias,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Antecedência para certidões',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: const [
                            DropdownMenuItem(value: 7, child: Text('7 dias')),
                            DropdownMenuItem(value: 15, child: Text('15 dias')),
                            DropdownMenuItem(value: 30, child: Text('30 dias')),
                          ],
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _antecedenciaCertidoesDias = v);
                            }
                          },
                        ),
                      ],
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Divider(height: 1, color: c.borda),
                      ),
                      _linhaSwitchAlerta(
                        c: c,
                        icone: Icons.sync_rounded,
                        titulo: 'Novos editais do PNCP',
                        subtitulo:
                            'Notificar quando novas oportunidades compatíveis forem importadas.',
                        valor: _novosEditaisPncp,
                        onChanged: (v) =>
                            setState(() => _novosEditaisPncp = v),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Divider(height: 1, color: c.borda),
                      ),
                      _linhaSwitchAlerta(
                        c: c,
                        icone: Icons.event_available_outlined,
                        titulo: 'Prazos do Funil de Disputas',
                        subtitulo:
                            'Lembrar datas de encerramento de propostas acompanhadas no Kanban.',
                        valor: _prazosFunil,
                        onChanged: (v) => setState(() => _prazosFunil = v),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Divider(height: 1, color: c.borda),
                      ),
                      _linhaSwitchAlerta(
                        c: c,
                        icone: Icons.summarize_outlined,
                        titulo: 'Resumo semanal de oportunidades',
                        subtitulo:
                            'Receber um consolidado toda segunda-feira com as principais licitações.',
                        valor: _resumoSemanal,
                        onChanged: (v) => setState(() => _resumoSemanal = v),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Divider(height: 1, color: c.borda),
                ),
                DialogSection(
                  title: 'Canais de entrega',
                  child: Column(
                    children: [
                      CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        value: _canalPainel,
                        onChanged: (v) =>
                            setState(() => _canalPainel = v ?? false),
                        title: const Text('Notificações no Painel'),
                      ),
                      CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        value: _canalEmail,
                        onChanged: (v) =>
                            setState(() => _canalEmail = v ?? false),
                        title: const Text('E-mail corporativo'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: _carregando ? null : _salvar,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF004CA3),
            foregroundColor: Colors.white,
          ),
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}

/// Modal 3: Ajuda e Suporte (guia rápido do painel e canal de atendimento).
class DialogAjudaSuporte extends StatelessWidget {
  const DialogAjudaSuporte({super.key});

  @override
  Widget build(BuildContext context) {
    final c = CoresPainel.of(context);

    Widget itemGuia(IconData icone, String titulo, String descricao) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: c.destaqueFundo,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icone, size: 19, color: c.destaque),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: c.texto,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    descricao,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: c.textoSecundario,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return AppDialog(
      icon: Icons.help_outline_rounded,
      title: 'Ajuda e Suporte',
      maxWidth: 500,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          itemGuia(
            Icons.sync_rounded,
            'Sincronização com o PNCP',
            'Use o botão "Sincronizar PNCP" na barra lateral ou na Sala de Disputa para importar as contratações públicas mais recentes direto do Portal Nacional.',
          ),
          itemGuia(
            Icons.search_rounded,
            'Busca rápida e filtros por UF',
            'Clique em qualquer barra de estado no gráfico do Dashboard ou digite na barra superior para filtrar editais instantaneamente.',
          ),
          itemGuia(
            Icons.filter_alt_outlined,
            'Funil de Disputas (Kanban)',
            'Envie editais relevantes para o Funil e arraste os cartões entre as etapas (Interesse, Em Análise, Proposta Enviada, Ganha e Perdida).',
          ),
          itemGuia(
            Icons.description_outlined,
            'Documentos e Certidões',
            'Armazene CNDs e comprovantes com data de validade para monitorar vencimentos antes de participar das disputas.',
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.destaqueFundo,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: c.destaque.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.support_agent_rounded, size: 22, color: c.destaque),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Precisa de atendimento?',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: c.texto,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'contato@licithub.com.br • Santos - SP, Brasil',
                        style: TextStyle(
                          fontSize: 12,
                          color: c.textoSecundario,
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
      actions: [
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF004CA3),
            foregroundColor: Colors.white,
          ),
          child: const Text('Fechar'),
        ),
      ],
    );
  }
}

/// Modal 4: Privacidade e dados (LGPD) — Direitos do Titular (Art. 18 da LGPD).
class DialogCentralPrivacidadeLgpd extends StatefulWidget {
  final VoidCallback? onContaExcluida;
  final VoidCallback? onEditarCofreCompleto;

  const DialogCentralPrivacidadeLgpd({
    super.key,
    this.onContaExcluida,
    this.onEditarCofreCompleto,
  });

  @override
  State<DialogCentralPrivacidadeLgpd> createState() =>
      _DialogCentralPrivacidadeLgpdState();
}

class _DialogCentralPrivacidadeLgpdState
    extends State<DialogCentralPrivacidadeLgpd> {
  bool _carregando = true;
  bool _exportando = false;
  bool _excluindo = false;
  List<EventoAuditoriaCofre> _auditoria = [];
  PerfilEmpresaCofre? _perfilEmpresa;

  @override
  void initState() {
    super.initState();
    _carregarDados();
  }

  Future<void> _carregarDados() async {
    setState(() => _carregando = true);
    final resultados = await Future.wait([
      CofreServico.carregarPerfilCofre(),
      CofreServico.listarAuditoriaCofre(),
    ]);
    if (!mounted) return;
    setState(() {
      _perfilEmpresa = resultados[0] as PerfilEmpresaCofre?;
      _auditoria = resultados[1] as List<EventoAuditoriaCofre>;
      _carregando = false;
    });
  }

  Future<void> _exportarPortabilidade() async {
    setState(() => _exportando = true);
    try {
      final json = await CofreServico.exportarPortabilidadeJson();
      await _carregarDados();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AppDialog(
          icon: Icons.download_rounded,
          title: 'Portabilidade de Dados (Art. 18, V LGPD)',
          maxWidth: 560,
          content: SizedBox(
            height: 320,
            child: SingleChildScrollView(
              child: SelectableText(
                json,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          ),
          actions: [
            OutlinedButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: json));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('JSON copiado para a área de transferência.'),
                  ),
                );
              },
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: const Text('Copiar JSON'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF004CA3),
                foregroundColor: Colors.white,
              ),
              child: const Text('Fechar'),
            ),
          ],
        ),
      );
    } finally {
      if (mounted) setState(() => _exportando = false);
    }
  }

  Future<void> _confirmarExclusaoConta() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AppDialog(
        icon: Icons.delete_forever_outlined,
        iconColor: const Color(0xFFDC2626),
        title: 'Solicitar exclusão dos dados (LGPD)',
        maxWidth: 460,
        content: const Text(
          'Esta ação eliminará os dados pessoais e empresariais protegidos, '
          'revogará seus consentimentos e anonimizará seu acesso em definitivo, '
          'conforme o Art. 18, VI da Lei nº 13.709/2018. Deseja prosseguir?',
          style: TextStyle(fontSize: 13.5, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirmar exclusão'),
          ),
        ],
      ),
    );

    if (confirmar != true || !mounted) return;

    setState(() => _excluindo = true);
    try {
      await CofreServico.excluirEAnonimizarConta();
      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onContaExcluida?.call();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } finally {
      if (mounted) setState(() => _excluindo = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = CoresPainel.of(context);
    final usuarioAtual = SessaoUsuario.emailUsuario.trim().isNotEmpty
        ? SessaoUsuario.emailUsuario.trim()
        : SessaoUsuario.nomeUsuario;

    return AppDialog(
      icon: Icons.shield_outlined,
      title: 'Privacidade e dados (LGPD)',
      maxWidth: 580,
      content: _carregando
          ? const SizedBox(
              height: 220,
              child: Center(child: CircularProgressIndicator()),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF059669).withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFF059669).withValues(alpha: 0.30),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.verified_user_outlined,
                        color: Color(0xFF059669),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _perfilEmpresa != null
                              ? 'Proteção ativa (${_perfilEmpresa!.identificacao.razaoSocial}) • Termos ${TermoUsoPrivacidadeOficial.versaoAtual} assinados por ${_perfilEmpresa!.consentimentoLgpd.nomeAssinanteEletronico}.'
                              : 'Seus dados empresariais são protegidos sob os requisitos da Lei nº 13.709/2018 (LGPD).',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: c.texto,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                DialogSection(
                  title: 'Direitos do titular',
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.borda),
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          leading: Icon(
                            Icons.edit_note_rounded,
                            color: c.destaque,
                          ),
                          title: const Text(
                            'Editar dados da empresa',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () {
                            Navigator.of(context).pop();
                            widget.onEditarCofreCompleto?.call();
                          },
                        ),
                        Divider(height: 1, color: c.borda),
                        ListTile(
                          leading: Icon(
                            Icons.download_rounded,
                            color: c.destaque,
                          ),
                          title: Text(
                            _exportando
                                ? 'Exportando dados...'
                                : 'Exportar meus dados (JSON)',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: _exportando ? null : _exportarPortabilidade,
                        ),
                        if (!SessaoUsuario.ehAdmin) ...[
                          Divider(height: 1, color: c.borda),
                          ListTile(
                            leading: const Icon(
                              Icons.delete_forever_outlined,
                              color: Color(0xFFDC2626),
                            ),
                            title: const Text(
                              'Solicitar exclusão dos dados',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFDC2626),
                              ),
                            ),
                            trailing: const Icon(
                              Icons.chevron_right_rounded,
                              color: Color(0xFFDC2626),
                            ),
                            onTap: _excluindo ? null : _confirmarExclusaoConta,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Divider(height: 1, color: c.borda),
                ),
                DialogSection(
                  title: 'Trilha de auditoria da conta (Art. 37 da LGPD)',
                  child: _auditoria.isEmpty
                      ? Text(
                          'Nenhuma operação registrada.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: c.textoSecundario,
                          ),
                        )
                      : Container(
                          constraints: const BoxConstraints(maxHeight: 180),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: c.borda),
                          ),
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: _auditoria.length,
                            separatorBuilder: (_, _) =>
                                Divider(height: 1, color: c.borda),
                            itemBuilder: (_, idx) {
                              final ev = _auditoria[idx];
                              final dt = ev.dataOcorrencia.toLocal();
                              final dataHora =
                                  '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
                              return ListTile(
                                dense: true,
                                leading: Icon(
                                  Icons.history_rounded,
                                  size: 17,
                                  color: c.destaque,
                                ),
                                title: Text(
                                  ev.operacao,
                                  style: const TextStyle(
                                    fontSize: 12.2,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  '$dataHora • $usuarioAtual\n${ev.detalhe}',
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ],
            ),
      actions: [
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF004CA3),
            foregroundColor: Colors.white,
          ),
          child: const Text('Fechar'),
        ),
      ],
    );
  }
}
