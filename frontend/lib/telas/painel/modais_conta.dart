import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../configuracoes/tema_app.dart';
import '../../servicos/api_servico.dart';

/// Preferências sincronizadas com o MySQL (tb_empresas_regioes e tb_filtros_alertas)
/// com cache/fallback em SharedPreferences.
class PreferenciasConta {
  static const _kPerfilLicitacoes = 'licithub_perfil_licitacoes';
  static const _kAlertasNotificacoes = 'licithub_alertas_notificacoes';

  static bool get _temSessaoRemota {
    final t = SessaoUsuario.accessToken;
    return t != null && t.isNotEmpty && !t.startsWith('local_token_');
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
            await prefs.setString(_kPerfilLicitacoes, jsonEncode(map));
            return map;
          }
        }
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
      'modalidades': <String>['Pregão', 'Dispensa'],
    };
  }

  static Future<void> salvarPerfilLicitacoes(Map<String, dynamic> dados) async {
    final prefs = await SharedPreferences.getInstance();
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

/// Modal 1: Perfil de Licitações (UFs, palavras-chave, modalidades e faixa de valor).
class DialogPerfilLicitacoes extends StatefulWidget {
  final void Function({String? uf, String? termo})? onAplicarNaBusca;

  const DialogPerfilLicitacoes({super.key, this.onAplicarNaBusca});

  @override
  State<DialogPerfilLicitacoes> createState() => _DialogPerfilLicitacoesState();
}

class _DialogPerfilLicitacoesState extends State<DialogPerfilLicitacoes> {
  static const List<String> _ufsDisponiveis = [
    'SP',
    'RJ',
    'MG',
    'RS',
    'PR',
    'SC',
    'BA',
    'CE',
    'DF',
    'ES',
    'GO',
    'PE',
    'RN',
  ];

  static const List<String> _modalidadesDisponiveis = [
    'Pregão',
    'Concorrência',
    'Dispensa',
    'Inexigibilidade',
  ];

  final TextEditingController _palavrasCtrl = TextEditingController();
  Set<String> _ufsSelecionadas = {'SP'};
  Set<String> _modalidadesSelecionadas = {'Pregão', 'Dispensa'};
  String _faixaValor = 'ACIMA_100K';
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _palavrasCtrl.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    final dados = await PreferenciasConta.carregarPerfilLicitacoes();
    if (!mounted) return;
    setState(() {
      _ufsSelecionadas =
          ((dados['ufs'] as List<dynamic>?) ?? ['SP']).map((e) => '$e').toSet();
      _palavrasCtrl.text = (dados['palavrasChave'] ?? '').toString();
      _faixaValor = (dados['faixaValor'] ?? 'QUALQUER').toString();
      _modalidadesSelecionadas =
          ((dados['modalidades'] as List<dynamic>?) ?? ['Pregão'])
              .map((e) => '$e')
              .toSet();
      _carregando = false;
    });
  }

  Future<void> _salvar({bool filtrarAgora = false}) async {
    await PreferenciasConta.salvarPerfilLicitacoes({
      'ufs': _ufsSelecionadas.toList(),
      'palavrasChave': _palavrasCtrl.text.trim(),
      'faixaValor': _faixaValor,
      'modalidades': _modalidadesSelecionadas.toList(),
    });
    if (!mounted) return;
    Navigator.of(context).pop();

    if (filtrarAgora && widget.onAplicarNaBusca != null) {
      final primeiraUf =
          _ufsSelecionadas.isNotEmpty ? _ufsSelecionadas.first : null;
      final primeiroTermo = _palavrasCtrl.text
          .split(',')
          .map((e) => e.trim())
          .firstWhere((e) => e.isNotEmpty, orElse: () => '');
      widget.onAplicarNaBusca!(
        uf: primeiraUf,
        termo: primeiroTermo.isNotEmpty ? primeiroTermo : null,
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

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.tune_rounded, size: 22, color: c.destaque),
          const SizedBox(width: 10),
          const Expanded(child: Text('Perfil de Licitações')),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: _carregando
            ? const SizedBox(
                height: 180,
                child: Center(child: CircularProgressIndicator()),
              )
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Configure os interesses da sua empresa para priorizar oportunidades e recomendações do PNCP.',
                      style: TextStyle(fontSize: 13, color: c.textoSecundario),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Estados (UFs) de atuação',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: c.texto,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _ufsDisponiveis.map((uf) {
                        final sel = _ufsSelecionadas.contains(uf);
                        return FilterChip(
                          label: Text(uf),
                          selected: sel,
                          onSelected: (v) {
                            setState(() {
                              if (v) {
                                _ufsSelecionadas.add(uf);
                              } else {
                                _ufsSelecionadas.remove(uf);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: _palavrasCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Segmentos e palavras-chave (separados por vírgula)',
                        hintText: 'Ex: TI, Infraestrutura, Mobiliário, Saúde',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Modalidades preferenciais',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: c.texto,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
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
                    const SizedBox(height: 18),
                    DropdownButtonFormField<String>(
                      initialValue: _faixaValor,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Faixa de valor estimado',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'QUALQUER',
                          child: Text('Qualquer valor'),
                        ),
                        DropdownMenuItem(
                          value: 'ATE_100K',
                          child: Text('Até R\$ 100 mil'),
                        ),
                        DropdownMenuItem(
                          value: 'ACIMA_100K',
                          child: Text('Acima de R\$ 100 mil'),
                        ),
                        DropdownMenuItem(
                          value: 'ACIMA_500K',
                          child: Text('Acima de R\$ 500 mil'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _faixaValor = v);
                      },
                    ),
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        if (widget.onAplicarNaBusca != null)
          OutlinedButton.icon(
            onPressed: _carregando ? null : () => _salvar(filtrarAgora: true),
            icon: const Icon(Icons.search_rounded, size: 16),
            label: const Text('Salvar e Filtrar'),
          ),
        ElevatedButton(
          onPressed: _carregando ? null : () => _salvar(),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF004CA3),
            foregroundColor: Colors.white,
          ),
          child: const Text('Salvar Perfil'),
        ),
      ],
    );
  }
}

/// Modal 2: Alertas e Notificações (certidões, PNCP, prazos do funil e canais).
class DialogAlertasNotificacoes extends StatefulWidget {
  const DialogAlertasNotificacoes({super.key});

  @override
  State<DialogAlertasNotificacoes> createState() =>
      _DialogAlertasNotificacoesState();
}

class _DialogAlertasNotificacoesState extends State<DialogAlertasNotificacoes> {
  bool _certidoesVencendo = true;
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
    setState(() {
      _certidoesVencendo = dados['certidoesVencendo'] == true;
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

  @override
  Widget build(BuildContext context) {
    final c = CoresPainel.of(context);

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.notifications_outlined, size: 22, color: c.destaque),
          const SizedBox(width: 10),
          const Expanded(child: Text('Alertas e Notificações')),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: _carregando
            ? const SizedBox(
                height: 180,
                child: Center(child: CircularProgressIndicator()),
              )
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(Icons.verified_user_outlined,
                          color: c.destaque),
                      title: const Text(
                        'Vencimento de certidões',
                        style: TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 14),
                      ),
                      subtitle: const Text(
                        'Avisar com 15 dias de antecedência sobre documentos próximos do vencimento.',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: _certidoesVencendo,
                      onChanged: (v) => setState(() => _certidoesVencendo = v),
                    ),
                    Divider(height: 12, color: c.borda),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(Icons.sync_rounded, color: c.destaque),
                      title: const Text(
                        'Novos editais do PNCP',
                        style: TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 14),
                      ),
                      subtitle: const Text(
                        'Notificar quando novas oportunidades compatíveis forem importadas.',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: _novosEditaisPncp,
                      onChanged: (v) => setState(() => _novosEditaisPncp = v),
                    ),
                    Divider(height: 12, color: c.borda),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(Icons.event_available_outlined,
                          color: c.destaque),
                      title: const Text(
                        'Prazos do Funil de Disputas',
                        style: TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 14),
                      ),
                      subtitle: const Text(
                        'Lembrar datas de encerramento de propostas acompanhadas no Kanban.',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: _prazosFunil,
                      onChanged: (v) => setState(() => _prazosFunil = v),
                    ),
                    Divider(height: 12, color: c.borda),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary:
                          Icon(Icons.summarize_outlined, color: c.destaque),
                      title: const Text(
                        'Resumo semanal de oportunidades',
                        style: TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 14),
                      ),
                      subtitle: const Text(
                        'Receber um consolidado toda segunda-feira com as principais licitações.',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: _resumoSemanal,
                      onChanged: (v) => setState(() => _resumoSemanal = v),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Canais de entrega',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: c.textoSecundario,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        FilterChip(
                          avatar: const Icon(Icons.notifications_active_outlined,
                              size: 16),
                          label: const Text('Notificações no Painel'),
                          selected: _canalPainel,
                          onSelected: (v) => setState(() => _canalPainel = v),
                        ),
                        FilterChip(
                          avatar: const Icon(Icons.mail_outline_rounded,
                              size: 16),
                          label: const Text('E-mail corporativo'),
                          selected: _canalEmail,
                          onSelected: (v) => setState(() => _canalEmail = v),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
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
          child: const Text('Salvar Alertas'),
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

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.help_outline_rounded, size: 22, color: c.destaque),
          const SizedBox(width: 10),
          const Expanded(child: Text('Ajuda e Suporte')),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              itemGuia(
                Icons.sync_rounded,
                'Sincronização com o PNCP',
                'Use o botão "Sincronizar PNCP" no Dashboard para importar as contratações públicas mais recentes direto do Portal Nacional.',
              ),
              itemGuia(
                Icons.search_rounded,
                'Busca rápida e filtros por UF',
                'Clique em qualquer barra de estado no gráfico do Dashboard ou digite na barra superior para filtrar editais instantaneamente.',
              ),
              itemGuia(
                Icons.filter_alt_outlined,
                'Funil de Disputas (Kanban)',
                'Envie editais relevantes para o Funil e arraste os cartões entre as etapas (Interesse, Em Análise, Proposta Enviada e Ganha).',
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
                    Icon(Icons.support_agent_rounded,
                        size: 22, color: c.destaque),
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
        ),
      ),
      actions: [
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF004CA3),
            foregroundColor: Colors.white,
          ),
          child: const Text('Entendi'),
        ),
      ],
    );
  }
}
