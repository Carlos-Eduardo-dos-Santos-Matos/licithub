import 'package:flutter/material.dart';
import '../../componentes/cnpj_input.dart';
import '../../componentes/logo_licithub.dart';
import '../../configuracoes/tema_app.dart';
import '../../modelos/perfil_empresa_cofre.dart';
import '../../servicos/api_servico.dart';
import '../../servicos/cofre_servico.dart';
import 'protecao_saida_wizard.dart';

class _Etapa1Dados {
  final String razaoSocial;
  final String nomeFantasia;
  final String cnpj;
  final String inscricaoEstadual;
  final String inscricaoMunicipal;
  final String anoFundacao;
  final String porte;
  final String regimeTributario;

  const _Etapa1Dados({
    this.razaoSocial = '',
    this.nomeFantasia = '',
    this.cnpj = '',
    this.inscricaoEstadual = '',
    this.inscricaoMunicipal = '',
    this.anoFundacao = '2020',
    this.porte = 'EPP',
    this.regimeTributario = 'Simples Nacional',
  });

  _Etapa1Dados copyWith({
    String? razaoSocial,
    String? nomeFantasia,
    String? cnpj,
    String? inscricaoEstadual,
    String? inscricaoMunicipal,
    String? anoFundacao,
    String? porte,
    String? regimeTributario,
  }) {
    return _Etapa1Dados(
      razaoSocial: razaoSocial ?? this.razaoSocial,
      nomeFantasia: nomeFantasia ?? this.nomeFantasia,
      cnpj: cnpj ?? this.cnpj,
      inscricaoEstadual: inscricaoEstadual ?? this.inscricaoEstadual,
      inscricaoMunicipal: inscricaoMunicipal ?? this.inscricaoMunicipal,
      anoFundacao: anoFundacao ?? this.anoFundacao,
      porte: porte ?? this.porte,
      regimeTributario: regimeTributario ?? this.regimeTributario,
    );
  }
}

class _Etapa2Dados {
  final String respNome;
  final String respCpf;
  final String respCargo;
  final String respEmail;
  final String respTelefone;
  final String cep;
  final String logradouro;
  final String numero;
  final String complemento;
  final String bairro;
  final String municipio;
  final String ufSede;

  const _Etapa2Dados({
    this.respNome = '',
    this.respCpf = '',
    this.respCargo = 'Sócio-Administrador',
    this.respEmail = '',
    this.respTelefone = '',
    this.cep = '',
    this.logradouro = '',
    this.numero = '',
    this.complemento = '',
    this.bairro = '',
    this.municipio = '',
    this.ufSede = 'SP',
  });

  _Etapa2Dados copyWith({
    String? respNome,
    String? respCpf,
    String? respCargo,
    String? respEmail,
    String? respTelefone,
    String? cep,
    String? logradouro,
    String? numero,
    String? complemento,
    String? bairro,
    String? municipio,
    String? ufSede,
  }) {
    return _Etapa2Dados(
      respNome: respNome ?? this.respNome,
      respCpf: respCpf ?? this.respCpf,
      respCargo: respCargo ?? this.respCargo,
      respEmail: respEmail ?? this.respEmail,
      respTelefone: respTelefone ?? this.respTelefone,
      cep: cep ?? this.cep,
      logradouro: logradouro ?? this.logradouro,
      numero: numero ?? this.numero,
      complemento: complemento ?? this.complemento,
      bairro: bairro ?? this.bairro,
      municipio: municipio ?? this.municipio,
      ufSede: ufSede ?? this.ufSede,
    );
  }
}

class _Etapa3Dados {
  final String cnaePrincipal;
  final String descricaoCnaePrincipal;
  final Set<String> cnaesSecundarios;
  final Set<String> segmentosSelecionados;
  final bool atuacaoNacional;
  final Set<String> ufsAtuacao;
  final Set<String> esferasInteresse;
  final String palavrasPositivas;
  final String palavrasNegativas;

  const _Etapa3Dados({
    this.cnaePrincipal = '6201501',
    this.descricaoCnaePrincipal =
        'Desenvolvimento de programas de computador sob encomenda',
    this.cnaesSecundarios = const {},
    this.segmentosSelecionados = const {'Tecnologia da Informação'},
    this.atuacaoNacional = false,
    this.ufsAtuacao = const {'SP'},
    this.esferasInteresse = const {'FEDERAL', 'ESTADUAL', 'MUNICIPAL'},
    this.palavrasPositivas = 'Software, Sistema Web, Cloud, Suporte Técnico',
    this.palavrasNegativas = '',
  });

  _Etapa3Dados copyWith({
    String? cnaePrincipal,
    String? descricaoCnaePrincipal,
    Set<String>? cnaesSecundarios,
    Set<String>? segmentosSelecionados,
    bool? atuacaoNacional,
    Set<String>? ufsAtuacao,
    Set<String>? esferasInteresse,
    String? palavrasPositivas,
    String? palavrasNegativas,
  }) {
    return _Etapa3Dados(
      cnaePrincipal: cnaePrincipal ?? this.cnaePrincipal,
      descricaoCnaePrincipal:
          descricaoCnaePrincipal ?? this.descricaoCnaePrincipal,
      cnaesSecundarios: cnaesSecundarios ?? this.cnaesSecundarios,
      segmentosSelecionados:
          segmentosSelecionados ?? this.segmentosSelecionados,
      atuacaoNacional: atuacaoNacional ?? this.atuacaoNacional,
      ufsAtuacao: ufsAtuacao ?? this.ufsAtuacao,
      esferasInteresse: esferasInteresse ?? this.esferasInteresse,
      palavrasPositivas: palavrasPositivas ?? this.palavrasPositivas,
      palavrasNegativas: palavrasNegativas ?? this.palavrasNegativas,
    );
  }
}

class _Etapa4Dados {
  final String capitalSocial;
  final String ticketMinimo;
  final String ticketMaximo;
  final String margemAlvo;
  final Set<String> modalidadesPreferidas;
  final bool beneficioMeEpp;
  final Set<String> certidoesDisponiveis;

  const _Etapa4Dados({
    this.capitalSocial = '250000',
    this.ticketMinimo = '10000',
    this.ticketMaximo = '800000',
    this.margemAlvo = '18',
    this.modalidadesPreferidas = const {'Pregão', 'Dispensa'},
    this.beneficioMeEpp = true,
    this.certidoesDisponiveis = const {
      'SICAF Regularizado',
      'CND Tributos Federais e Dívida Ativa (PGFN)',
      'CRF Regularidade do FGTS (Caixa)',
      'CNDT Certidão Negativa de Débitos Trabalhistas',
    },
  });

  _Etapa4Dados copyWith({
    String? capitalSocial,
    String? ticketMinimo,
    String? ticketMaximo,
    String? margemAlvo,
    Set<String>? modalidadesPreferidas,
    bool? beneficioMeEpp,
    Set<String>? certidoesDisponiveis,
  }) {
    return _Etapa4Dados(
      capitalSocial: capitalSocial ?? this.capitalSocial,
      ticketMinimo: ticketMinimo ?? this.ticketMinimo,
      ticketMaximo: ticketMaximo ?? this.ticketMaximo,
      margemAlvo: margemAlvo ?? this.margemAlvo,
      modalidadesPreferidas:
          modalidadesPreferidas ?? this.modalidadesPreferidas,
      beneficioMeEpp: beneficioMeEpp ?? this.beneficioMeEpp,
      certidoesDisponiveis: certidoesDisponiveis ?? this.certidoesDisponiveis,
    );
  }
}

class _Etapa5Dados {
  final bool aceiteTermosLgpd;
  final bool aceitePerfilamento;
  final bool aceiteComunicacoes;
  final String assinaturaEletronica;

  const _Etapa5Dados({
    this.aceiteTermosLgpd = false,
    this.aceitePerfilamento = false,
    this.aceiteComunicacoes = true,
    this.assinaturaEletronica = '',
  });

  bool get aceiteObrigatorioCompleto => aceiteTermosLgpd && aceitePerfilamento;

  _Etapa5Dados copyWith({
    bool? aceiteTermosLgpd,
    bool? aceitePerfilamento,
    bool? aceiteComunicacoes,
    String? assinaturaEletronica,
  }) {
    return _Etapa5Dados(
      aceiteTermosLgpd: aceiteTermosLgpd ?? this.aceiteTermosLgpd,
      aceitePerfilamento: aceitePerfilamento ?? this.aceitePerfilamento,
      aceiteComunicacoes: aceiteComunicacoes ?? this.aceiteComunicacoes,
      assinaturaEletronica: assinaturaEletronica ?? this.assinaturaEletronica,
    );
  }
}

class _EstadoWizardOnboarding {
  final _Etapa1Dados etapa1;
  final _Etapa2Dados etapa2;
  final _Etapa3Dados etapa3;
  final _Etapa4Dados etapa4;
  final _Etapa5Dados etapa5;

  const _EstadoWizardOnboarding({
    this.etapa1 = const _Etapa1Dados(),
    this.etapa2 = const _Etapa2Dados(),
    this.etapa3 = const _Etapa3Dados(),
    this.etapa4 = const _Etapa4Dados(),
    this.etapa5 = const _Etapa5Dados(),
  });

  _EstadoWizardOnboarding copyWith({
    _Etapa1Dados? etapa1,
    _Etapa2Dados? etapa2,
    _Etapa3Dados? etapa3,
    _Etapa4Dados? etapa4,
    _Etapa5Dados? etapa5,
  }) {
    return _EstadoWizardOnboarding(
      etapa1: etapa1 ?? this.etapa1,
      etapa2: etapa2 ?? this.etapa2,
      etapa3: etapa3 ?? this.etapa3,
      etapa4: etapa4 ?? this.etapa4,
      etapa5: etapa5 ?? this.etapa5,
    );
  }
}

class _WizardOnboardingProvider extends InheritedWidget {
  final _EstadoWizardOnboarding estado;
  final int revisao;
  final void Function(
    _EstadoWizardOnboarding Function(_EstadoWizardOnboarding atual) transform, {
    bool incrementarRevisao,
  }) atualizarEstado;
  final VoidCallback abrirModalContrato;

  const _WizardOnboardingProvider({
    required this.estado,
    required this.revisao,
    required this.atualizarEstado,
    required this.abrirModalContrato,
    required super.child,
  });

  static _WizardOnboardingProvider of(BuildContext context) {
    final provider =
        context.dependOnInheritedWidgetOfExactType<_WizardOnboardingProvider>();
    assert(provider != null, '_WizardOnboardingProvider não encontrado.');
    return provider!;
  }

  @override
  bool updateShouldNotify(_WizardOnboardingProvider oldWidget) {
    return estado != oldWidget.estado || revisao != oldWidget.revisao;
  }
}

/// Espaço exclusivo em tela cheia (sem sidebar, sem dashboard e sem menus do sistema)
/// exibido obrigatoriamente após o cadastro da conta cliente para realizar o
/// perfilamento profundo da empresa e coletar o aceite eletrônico dos Termos/LGPD.
class TelaOnboardingEmpresa extends StatefulWidget {
  final bool modoEdicaoPainel;
  final VoidCallback? onConcluido;

  const TelaOnboardingEmpresa({
    super.key,
    this.modoEdicaoPainel = false,
    this.onConcluido,
  });

  @override
  State<TelaOnboardingEmpresa> createState() => _TelaOnboardingEmpresaState();
}

class _TelaOnboardingEmpresaState extends State<TelaOnboardingEmpresa> {
  int _etapaAtual = 0;
  int _maiorEtapaAlcancada = 0;
  int _indicePresetFicticio = 0;
  int _revisaoCampos = 0;
  bool _carregandoInicial = false;
  bool _salvando = false;
  bool _houveAlteracaoNaoSalva = false;
  String? _erroEtapa;

  _EstadoWizardOnboarding _estado = const _EstadoWizardOnboarding();
  final GlobalKey<FormState> _formKeyEtapaAtual = GlobalKey<FormState>();

  static const List<({String titulo, String subtitulo, IconData icone})>
      _etapas = [
    (
      titulo: 'Empresa & Fiscal',
      subtitulo: 'CNPJ, porte e enquadramento',
      icone: Icons.business_rounded,
    ),
    (
      titulo: 'Responsável & Sede',
      subtitulo: 'Dados protegidos no Cofre',
      icone: Icons.verified_user_outlined,
    ),
    (
      titulo: 'Ramo & Abrangência',
      subtitulo: 'CNAEs, UFs e palavras-chave',
      icone: Icons.radar_rounded,
    ),
    (
      titulo: 'Capacidade & Habilitação',
      subtitulo: 'Tickets, margem e certidões',
      icone: Icons.account_balance_wallet_outlined,
    ),
    (
      titulo: 'Termos & LGPD',
      subtitulo: 'Revisão e assinatura eletrônica',
      icone: Icons.gavel_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _preencherBaseDaSessao();
    configurarProtecaoBeforeUnload(() => _temDadosNaoSalvos);
    if (widget.modoEdicaoPainel) {
      _carregarDoCofreExistente();
    }
  }

  @override
  void dispose() {
    removerProtecaoBeforeUnload();
    super.dispose();
  }

  bool get _temDadosNaoSalvos {
    if (_salvando) return false;
    if (_houveAlteracaoNaoSalva) return true;
    final e1 = _estado.etapa1;
    final e2 = _estado.etapa2;
    return e1.razaoSocial.trim().isNotEmpty ||
        e1.nomeFantasia.trim().isNotEmpty ||
        e1.cnpj.trim().isNotEmpty ||
        e2.respCpf.trim().isNotEmpty ||
        e2.logradouro.trim().isNotEmpty;
  }

  void _preencherBaseDaSessao() {
    final e1 = _estado.etapa1;
    final e2 = _estado.etapa2;
    final e5 = _estado.etapa5;

    final razao = (SessaoUsuario.razaoSocial.isNotEmpty &&
            SessaoUsuario.razaoSocial != 'LicitHub Admin LTDA')
        ? SessaoUsuario.razaoSocial
        : e1.razaoSocial;
    final cnpj = (SessaoUsuario.cnpjEmpresa.isNotEmpty &&
            SessaoUsuario.cnpjEmpresa != '00000000000191')
        ? ValidadorDocumentosBrasil.formatarCnpj(SessaoUsuario.cnpjEmpresa)
        : e1.cnpj;
    final nome = (SessaoUsuario.nomeUsuario.isNotEmpty &&
            SessaoUsuario.nomeUsuario != 'Usuário LicitHub')
        ? SessaoUsuario.nomeUsuario
        : e2.respNome;
    final email = SessaoUsuario.emailUsuario.isNotEmpty
        ? SessaoUsuario.emailUsuario
        : e2.respEmail;

    _estado = _estado.copyWith(
      etapa1: e1.copyWith(razaoSocial: razao, cnpj: cnpj),
      etapa2: e2.copyWith(respNome: nome, respEmail: email),
      etapa5: e5.copyWith(assinaturaEletronica: nome),
    );
  }

  Future<void> _carregarDoCofreExistente() async {
    setState(() => _carregandoInicial = true);
    try {
      final existente = await CofreServico.carregarPerfilCofre();
      if (existente != null && mounted) {
        _aplicarModeloNosCampos(
          existente,
          manterAceites: true,
          marcarComoAlterado: false,
        );
      }
    } finally {
      if (mounted) setState(() => _carregandoInicial = false);
    }
  }

  void _aplicarModeloNosCampos(
    PerfilEmpresaCofre p, {
    bool manterAceites = false,
    bool marcarComoAlterado = true,
  }) {
    setState(() {
      _erroEtapa = null;
      _revisaoCampos++;
      if (marcarComoAlterado) _houveAlteracaoNaoSalva = true;
      _estado = _EstadoWizardOnboarding(
        etapa1: _Etapa1Dados(
          razaoSocial: p.identificacao.razaoSocial,
          nomeFantasia: p.identificacao.nomeFantasia,
          cnpj: ValidadorDocumentosBrasil.formatarCnpj(p.identificacao.cnpj),
          inscricaoEstadual: p.identificacao.inscricaoEstadual,
          inscricaoMunicipal: p.identificacao.inscricaoMunicipal,
          porte: p.identificacao.porte,
          regimeTributario: p.identificacao.regimeTributario,
          anoFundacao: '${p.identificacao.anoFundacao ?? 2020}',
        ),
        etapa2: _Etapa2Dados(
          respNome: p.responsavel.nomeCompleto,
          respCpf: ValidadorDocumentosBrasil.formatarCpf(p.responsavel.cpf),
          respCargo: p.responsavel.cargo,
          respEmail: p.responsavel.emailCorporativo,
          respTelefone: p.responsavel.telefoneWhatsapp,
          cep: p.identificacao.cep,
          logradouro: p.identificacao.logradouro,
          numero: p.identificacao.numero,
          complemento: p.identificacao.complemento,
          bairro: p.identificacao.bairro,
          municipio: p.identificacao.municipioSede,
          ufSede: p.identificacao.ufSede,
        ),
        etapa3: _Etapa3Dados(
          atuacaoNacional: p.perfilamento.atuacaoNacional,
          ufsAtuacao: Set<String>.from(p.perfilamento.ufsAtuacao),
          esferasInteresse: Set<String>.from(p.perfilamento.esferasInteresse),
          cnaePrincipal: p.perfilamento.cnaePrincipal,
          descricaoCnaePrincipal: p.perfilamento.descricaoCnaePrincipal,
          cnaesSecundarios: Set<String>.from(p.perfilamento.cnaesSecundarios),
          segmentosSelecionados:
              Set<String>.from(p.perfilamento.segmentosAtuacao),
          palavrasPositivas: p.perfilamento.palavrasChavePositivas,
          palavrasNegativas: p.perfilamento.palavrasChaveNegativas,
        ),
        etapa4: _Etapa4Dados(
          modalidadesPreferidas:
              Set<String>.from(p.perfilamento.modalidadesPreferidas),
          capitalSocial: p.perfilamento.capitalSocial != null
              ? p.perfilamento.capitalSocial!.toStringAsFixed(0)
              : '',
          ticketMinimo: p.perfilamento.ticketMinimo != null
              ? p.perfilamento.ticketMinimo!.toStringAsFixed(0)
              : '',
          ticketMaximo: p.perfilamento.ticketMaximo != null
              ? p.perfilamento.ticketMaximo!.toStringAsFixed(0)
              : '',
          margemAlvo: p.perfilamento.margemMinimaAlvoPercentual != null
              ? p.perfilamento.margemMinimaAlvoPercentual!.toStringAsFixed(1)
              : '15',
          beneficioMeEpp: p.perfilamento.beneficioMeEpp,
          certidoesDisponiveis:
              Set<String>.from(p.perfilamento.certidoesDisponiveis),
        ),
        etapa5: _Etapa5Dados(
          aceiteTermosLgpd: manterAceites &&
              p.consentimentoLgpd.aceiteTermosUsoCondicoes &&
              p.consentimentoLgpd.aceitePoliticaPrivacidadeLgpd,
          aceitePerfilamento: manterAceites &&
              p.consentimentoLgpd.aceitePerfilamentoLicitacoes,
          aceiteComunicacoes: manterAceites
              ? p.consentimentoLgpd.aceiteComunicacoesAlertas
              : _estado.etapa5.aceiteComunicacoes,
          assinaturaEletronica:
              p.consentimentoLgpd.nomeAssinanteEletronico.isNotEmpty
                  ? p.consentimentoLgpd.nomeAssinanteEletronico
                  : p.responsavel.nomeCompleto,
        ),
      );
    });
  }

  void _atualizarEstado(
    _EstadoWizardOnboarding Function(_EstadoWizardOnboarding atual) transform, {
    bool incrementarRevisao = false,
  }) {
    setState(() {
      _estado = transform(_estado);
      _houveAlteracaoNaoSalva = true;
      _erroEtapa = null;
      if (incrementarRevisao) {
        _revisaoCampos++;
      }
    });
  }

  void _preencherDadosFicticios() {
    final modelo = GeradorEmpresaFicticia.gerar(
      indicePreset: _indicePresetFicticio,
      nomeUsuarioAtual: SessaoUsuario.nomeUsuario,
      emailUsuarioAtual: SessaoUsuario.emailUsuario,
    );
    _indicePresetFicticio++;
    _aplicarModeloNosCampos(modelo);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Dados fictícios preenchidos: ${modelo.identificacao.nomeFantasia} (CNPJ/CPF válidos).',
        ),
        backgroundColor: const Color(0xFF004CA3),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  static double? _lerNumero(String raw) {
    final limpo = raw
        .replaceAll('R\$', '')
        .replaceAll('.', '')
        .replaceAll(',', '.')
        .trim();
    return double.tryParse(limpo);
  }

  String? _validarEtapa(int etapa) {
    if (etapa == 0) {
      final e1 = _estado.etapa1;
      if (e1.razaoSocial.trim().length < 3) {
        return 'Informe a Razão Social completa da empresa.';
      }
      final erroCnpj = ValidadorDocumentosBrasil.validarCnpjComMensagem(
        e1.cnpj,
        obrigatorio: true,
      );
      if (erroCnpj != null) {
        return erroCnpj;
      }
    } else if (etapa == 1) {
      final e2 = _estado.etapa2;
      if (e2.respNome.trim().length < 3) {
        return 'Informe o nome completo do responsável legal.';
      }
      if (!ValidadorDocumentosBrasil.validarCpf(e2.respCpf)) {
        return 'Informe um CPF válido (11 dígitos com dígitos verificadores corretos).';
      }
      if (!e2.respEmail.contains('@')) {
        return 'Informe um e-mail corporativo válido.';
      }
      if (ValidadorDocumentosBrasil.somenteDigitos(e2.respTelefone).length <
          10) {
        return 'Informe um telefone ou WhatsApp com DDD.';
      }
      if (e2.logradouro.trim().isEmpty || e2.municipio.trim().isEmpty) {
        return 'Preencha o endereço sede e o município da empresa.';
      }
    } else if (etapa == 2) {
      final e3 = _estado.etapa3;
      if (e3.cnaePrincipal.trim().isEmpty) {
        return 'Selecione ou digite o CNAE principal da empresa.';
      }
      if (!e3.atuacaoNacional && e3.ufsAtuacao.isEmpty) {
        return 'Selecione pelo menos um estado (UF) de atuação ou ative "Atuação Nacional".';
      }
      if (e3.palavrasPositivas.trim().length < 3) {
        return 'Informe ao menos uma palavra-chave ou segmento para orientar as recomendações.';
      }
    } else if (etapa == 3) {
      final e4 = _estado.etapa4;
      final min = _lerNumero(e4.ticketMinimo);
      final max = _lerNumero(e4.ticketMaximo);
      if (min != null && max != null && max < min) {
        return 'O Ticket Máximo não pode ser menor que o Ticket Mínimo.';
      }
      if (e4.modalidadesPreferidas.isEmpty) {
        return 'Selecione pelo menos uma modalidade licitatória de interesse.';
      }
    } else if (etapa == 4) {
      final e5 = _estado.etapa5;
      if (!e5.aceiteObrigatorioCompleto) {
        return 'Para prosseguir, marque os aceites obrigatórios dos Termos de Uso e da Política de Privacidade (LGPD).';
      }
      if (e5.assinaturaEletronica.trim().length < 3) {
        return 'Digite seu nome completo no campo de assinatura eletrônica dos Termos e Condições.';
      }
    }
    return null;
  }

  void _avancarEtapa() {
    final formValido = _formKeyEtapaAtual.currentState?.validate() ?? true;
    final erro = _validarEtapa(_etapaAtual);
    if (!formValido || erro != null) {
      setState(() => _erroEtapa = erro ?? 'Revise os campos obrigatórios desta etapa.');
      return;
    }

    if (_etapaAtual == 1 &&
        _estado.etapa5.assinaturaEletronica.trim().isEmpty) {
      _estado = _estado.copyWith(
        etapa5: _estado.etapa5.copyWith(
          assinaturaEletronica: _estado.etapa2.respNome.trim(),
        ),
      );
    }

    setState(() {
      _erroEtapa = null;
      if (_etapaAtual < _etapas.length - 1) {
        _etapaAtual++;
        if (_etapaAtual > _maiorEtapaAlcancada) {
          _maiorEtapaAlcancada = _etapaAtual;
        }
      }
    });
  }

  void _voltarEtapa() {
    setState(() {
      _erroEtapa = null;
      if (_etapaAtual > 0) _etapaAtual--;
    });
  }

  void _irParaEtapaConcluida(int indice) {
    if (indice > _maiorEtapaAlcancada || indice == _etapaAtual) return;
    setState(() {
      _erroEtapa = null;
      _etapaAtual = indice;
    });
  }

  Future<void> _concluirOnboarding() async {
    final formAtualValido = _formKeyEtapaAtual.currentState?.validate() ?? true;
    for (var i = 0; i < _etapas.length; i++) {
      final erro = _validarEtapa(i);
      if (erro != null || (i == _etapaAtual && !formAtualValido)) {
        setState(() {
          _etapaAtual = i;
          _erroEtapa = erro ?? 'Revise os campos obrigatórios desta etapa.';
        });
        return;
      }
    }

    setState(() {
      _salvando = true;
      _erroEtapa = null;
    });

    try {
      final e1 = _estado.etapa1;
      final e2 = _estado.etapa2;
      final e3 = _estado.etapa3;
      final e4 = _estado.etapa4;
      final e5 = _estado.etapa5;

      final perfil = PerfilEmpresaCofre(
        identificacao: DadosIdentificacaoEmpresa(
          razaoSocial: e1.razaoSocial.trim(),
          nomeFantasia: e1.nomeFantasia.trim(),
          cnpj: e1.cnpj.trim(),
          inscricaoEstadual: e1.inscricaoEstadual.trim(),
          inscricaoMunicipal: e1.inscricaoMunicipal.trim(),
          porte: e1.porte,
          regimeTributario: e1.regimeTributario,
          anoFundacao: int.tryParse(e1.anoFundacao.trim()),
          cep: e2.cep.trim(),
          logradouro: e2.logradouro.trim(),
          numero: e2.numero.trim(),
          complemento: e2.complemento.trim(),
          bairro: e2.bairro.trim(),
          municipioSede: e2.municipio.trim(),
          ufSede: e2.ufSede,
        ),
        responsavel: DadosResponsavelLegal(
          nomeCompleto: e2.respNome.trim(),
          cpf: e2.respCpf.trim(),
          cargo: e2.respCargo.trim(),
          emailCorporativo: e2.respEmail.trim(),
          telefoneWhatsapp: e2.respTelefone.trim(),
        ),
        perfilamento: DadosEstrategicosPerfilamento(
          atuacaoNacional: e3.atuacaoNacional,
          ufsAtuacao: e3.ufsAtuacao.toList(),
          esferasInteresse: e3.esferasInteresse.toList(),
          cnaePrincipal: e3.cnaePrincipal,
          descricaoCnaePrincipal: e3.descricaoCnaePrincipal,
          cnaesSecundarios: e3.cnaesSecundarios.toList(),
          segmentosAtuacao: e3.segmentosSelecionados.toList(),
          palavrasChavePositivas: e3.palavrasPositivas.trim(),
          palavrasChaveNegativas: e3.palavrasNegativas.trim(),
          modalidadesPreferidas: e4.modalidadesPreferidas.toList(),
          capitalSocial: _lerNumero(e4.capitalSocial),
          ticketMinimo: _lerNumero(e4.ticketMinimo),
          ticketMaximo: _lerNumero(e4.ticketMaximo),
          margemMinimaAlvoPercentual: _lerNumero(e4.margemAlvo),
          beneficioMeEpp: e4.beneficioMeEpp,
          certidoesDisponiveis: e4.certidoesDisponiveis.toList(),
        ),
        consentimentoLgpd: ConsentimentoTermosLgpd(
          aceiteTermosUsoCondicoes: e5.aceiteTermosLgpd,
          aceitePoliticaPrivacidadeLgpd: e5.aceiteTermosLgpd,
          aceitePerfilamentoLicitacoes: e5.aceitePerfilamento,
          aceiteComunicacoesAlertas: e5.aceiteComunicacoes,
          nomeAssinanteEletronico: e5.assinaturaEletronica.trim(),
          versaoTermo: TermoUsoPrivacidadeOficial.versaoAtual,
          dataHoraAceiteUtc: DateTime.now().toUtc(),
        ),
      );

      await CofreServico.salvarOnboardingEmpresa(perfil);

      _houveAlteracaoNaoSalva = false;
      removerProtecaoBeforeUnload();

      if (!mounted) return;
      if (widget.onConcluido != null) {
        widget.onConcluido!();
      } else if (widget.modoEdicaoPainel && Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      } else {
        Navigator.of(context).pushNamedAndRemoveUntil('/painel', (_) => false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erroEtapa = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Future<bool> _confirmarSaidaSemSalvar() async {
    if (!_temDadosNaoSalvos) return true;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Color(0xFFD97706)),
            SizedBox(width: 10),
            Expanded(child: Text('Dados não salvos')),
          ],
        ),
        content: const Text(
          'Seus dados ainda não foram salvos. Deseja sair mesmo assim?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Continuar preenchendo'),
          ),
          ElevatedButton(
            key: const Key('botao_confirmar_saida_wizard'),
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            child: const Text('Sair mesmo assim'),
          ),
        ],
      ),
    );
    return confirmar ?? false;
  }

  Future<void> _sairDaConta() async {
    final podeSair = await _confirmarSaidaSemSalvar();
    if (!podeSair || !mounted) return;
    _houveAlteracaoNaoSalva = false;
    removerProtecaoBeforeUnload();
    await SessaoUsuario.limpar();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
  }

  Future<void> _voltarAoPainel() async {
    final podeSair = await _confirmarSaidaSemSalvar();
    if (!podeSair || !mounted) return;
    _houveAlteracaoNaoSalva = false;
    removerProtecaoBeforeUnload();
    Navigator.of(context).maybePop();
  }

  void _abrirModalContratoIntegral() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.gavel_rounded, color: Color(0xFF004CA3), size: 22),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Termos de Uso e Política de Privacidade (LGPD)',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 640,
          height: 440,
          child: SingleChildScrollView(
            child: SelectableText(
              TermoUsoPrivacidadeOficial.textoIntegral,
              style: const TextStyle(fontSize: 13, height: 1.55),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Fechar'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              _atualizarEstado(
                (atual) => atual.copyWith(
                  etapa5: atual.etapa5.copyWith(
                    aceiteTermosLgpd: true,
                    aceitePerfilamento: true,
                  ),
                ),
              );
              Navigator.of(ctx).pop();
            },
            icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
            label: const Text('Li e aceito os termos'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF004CA3),
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final corFundo = isDark ? const Color(0xFF0B1120) : const Color(0xFFF4F7FB);
    final corCard = isDark ? const Color(0xFF11192C) : Colors.white;
    final corTexto = isDark ? Colors.white : const Color(0xFF0F172A);
    final corSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final corBorda = isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0);

    return PopScope(
      canPop: !_temDadosNaoSalvos,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final sair = await _confirmarSaidaSemSalvar();
        if (sair && context.mounted) {
          _houveAlteracaoNaoSalva = false;
          removerProtecaoBeforeUnload();
          Navigator.of(context).pop();
        }
      },
      child: _WizardOnboardingProvider(
        estado: _estado,
        revisao: _revisaoCampos,
        atualizarEstado: _atualizarEstado,
        abrirModalContrato: _abrirModalContratoIntegral,
        child: Scaffold(
          backgroundColor: corFundo,
          body: SafeArea(
            child: Column(
              children: [
                _buildBarraTopo(corCard, corTexto, corSub, corBorda),
                Expanded(
                  child: _carregandoInicial
                      ? const Center(child: CircularProgressIndicator())
                      : SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 28,
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 960),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _buildCabecalhoBoasVindas(corTexto, corSub),
                                  const SizedBox(height: 22),
                                  _buildStepperHorizontal(
                                    corCard,
                                    corTexto,
                                    corSub,
                                    corBorda,
                                  ),
                                  const SizedBox(height: 22),
                                  Material(
                                    color: corCard,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      side: BorderSide(color: corBorda),
                                    ),
                                    elevation: isDark ? 0 : 2,
                                    shadowColor: const Color(0xFF0F172A)
                                        .withValues(alpha: 0.08),
                                    clipBehavior: Clip.antiAlias,
                                    child: Padding(
                                      padding: const EdgeInsets.all(28),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Form(
                                            key: _formKeyEtapaAtual,
                                            child: KeyedSubtree(
                                              key: ValueKey(
                                                'etapa_${_etapaAtual}_rev_$_revisaoCampos',
                                              ),
                                              child: _buildConteudoEtapaAtual(
                                                corTexto,
                                                corSub,
                                                corBorda,
                                              ),
                                            ),
                                          ),
                                          if (_erroEtapa != null) ...[
                                            const SizedBox(height: 18),
                                            Container(
                                              padding: const EdgeInsets.all(12),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFFEF2F2),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                border: Border.all(
                                                  color:
                                                      const Color(0xFFFECACA),
                                                ),
                                              ),
                                              child: Row(
                                                children: [
                                                  const Icon(
                                                    Icons.error_outline_rounded,
                                                    color: Color(0xFFDC2626),
                                                    size: 20,
                                                  ),
                                                  const SizedBox(width: 10),
                                                  Expanded(
                                                    child: Text(
                                                      _erroEtapa!,
                                                      style: const TextStyle(
                                                        color:
                                                            Color(0xFFB91C1C),
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 26),
                                          Divider(color: corBorda, height: 1),
                                          const SizedBox(height: 20),
                                          _buildBotoesNavegacao(corSub),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBarraTopo(
    Color corCard,
    Color corTexto,
    Color corSub,
    Color corBorda,
  ) {
    final largura = MediaQuery.of(context).size.width;
    final compacto = largura < 760;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compacto ? 16 : 32,
        vertical: 14,
      ),
      decoration: BoxDecoration(
        color: corCard,
        border: Border(bottom: BorderSide(color: corBorda)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 10,
        children: [
          LogoLicitHub(
            primaryColor: corTexto,
            subtitleColor: corSub,
          ),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                key: const Key('botao_preencher_empresa_ficticia'),
                onPressed: _salvando ? null : _preencherDadosFicticios,
                icon: const Icon(Icons.bolt_rounded, size: 17),
                label: const Text('Preencher dados fictícios'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF004CA3),
                  side: const BorderSide(color: Color(0xFF93C5FD)),
                ),
              ),
              if (widget.modoEdicaoPainel)
                TextButton.icon(
                  onPressed: _salvando ? null : _voltarAoPainel,
                  icon: const Icon(Icons.close_rounded, size: 17),
                  label: const Text('Voltar ao Painel'),
                )
              else
                TextButton.icon(
                  key: const Key('botao_sair_wizard'),
                  onPressed: _salvando ? null : _sairDaConta,
                  icon: const Icon(
                    Icons.logout_rounded,
                    size: 16,
                    color: Color(0xFFDC2626),
                  ),
                  label: const Text(
                    'Sair',
                    style: TextStyle(color: Color(0xFFDC2626)),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCabecalhoBoasVindas(Color corTexto, Color corSub) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.modoEdicaoPainel
              ? 'Atualizar Perfilamento e Cofre da Empresa'
              : 'Configuração Inicial e Perfilamento da Empresa',
          style: TextStyle(
            fontFamily: TemaApp.fonteSerifada,
            fontFamilyFallback: TemaApp.fallbackSerifada,
            fontSize: 28,
            fontWeight: FontWeight.w600,
            color: corTexto,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          widget.modoEdicaoPainel
              ? 'Edite suas informações cadastrais, estratégicas e de recomendação armazenadas no Cofre Seguro.'
              : 'Antes de acessar o painel do LicitHub, detalhe o perfil da sua empresa. Quanto mais precisos forem os dados, melhores serão as recomendações de licitações públicas para a sua realidade.',
          style: TextStyle(fontSize: 14, color: corSub, height: 1.45),
        ),
      ],
    );
  }

  Widget _buildStepperHorizontal(
    Color corCard,
    Color corTexto,
    Color corSub,
    Color corBorda,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: corCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: corBorda),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        alignment: WrapAlignment.spaceBetween,
        children: List.generate(_etapas.length, (i) {
          final e = _etapas[i];
          final ativo = i == _etapaAtual;
          final concluido = i < _etapaAtual ||
              (i <= _maiorEtapaAlcancada && i != _etapaAtual);
          final clicavel = i <= _maiorEtapaAlcancada && i != _etapaAtual;
          final corCirculo = ativo
              ? const Color(0xFF004CA3)
              : concluido
                  ? const Color(0xFF059669)
                  : corBorda;

          return InkWell(
            key: Key('stepper_etapa_$i'),
            borderRadius: BorderRadius.circular(8),
            onTap: clicavel ? () => _irParaEtapaConcluida(i) : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: corCirculo,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: concluido
                        ? const Icon(Icons.check, size: 16, color: Colors.white)
                        : Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: ativo ? Colors.white : corTexto,
                            ),
                          ),
                  ),
                  const SizedBox(width: 9),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        e.titulo,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight:
                              ativo ? FontWeight.w700 : FontWeight.w600,
                          color: ativo ? const Color(0xFF004CA3) : corTexto,
                        ),
                      ),
                      Text(
                        e.subtitulo,
                        style: TextStyle(fontSize: 11, color: corSub),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildConteudoEtapaAtual(
    Color corTexto,
    Color corSub,
    Color corBorda,
  ) {
    switch (_etapaAtual) {
      case 0:
        return _Etapa1EmpresaFiscalStep(corTexto: corTexto, corSub: corSub);
      case 1:
        return _Etapa2ResponsavelSedeStep(corTexto: corTexto, corSub: corSub);
      case 2:
        return _Etapa3RamoAbrangenciaStep(
          corTexto: corTexto,
          corSub: corSub,
          corBorda: corBorda,
        );
      case 3:
        return _Etapa4CapacidadeHabilitacaoStep(
          corTexto: corTexto,
          corSub: corSub,
        );
      case 4:
        return _Etapa5TermosLgpdStep(
          corTexto: corTexto,
          corSub: corSub,
          corBorda: corBorda,
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildBotoesNavegacao(Color corSub) {
    final ultimaEtapa = _etapaAtual == _etapas.length - 1;
    final podeConcluir =
        !_salvando && _estado.etapa5.aceiteObrigatorioCompleto;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        if (_etapaAtual > 0)
          OutlinedButton.icon(
            key: const Key('botao_etapa_anterior_onboarding'),
            onPressed: _salvando ? null : _voltarEtapa,
            icon: const Icon(Icons.arrow_back_rounded, size: 17),
            label: const Text('Etapa anterior'),
          )
        else
          Text(
            'Etapa ${_etapaAtual + 1} de ${_etapas.length}',
            style: TextStyle(fontSize: 12.5, color: corSub),
          ),
        if (!ultimaEtapa)
          ElevatedButton.icon(
            key: const Key('botao_proxima_etapa_onboarding'),
            onPressed: _salvando ? null : _avancarEtapa,
            icon: const Icon(Icons.arrow_forward_rounded, size: 17),
            label: const Text('Próxima etapa'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF004CA3),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
            ),
          )
        else
          ElevatedButton.icon(
            key: const Key('botao_concluir_onboarding'),
            onPressed: podeConcluir ? _concluirOnboarding : null,
            icon: _salvando
                ? const SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.verified_rounded, size: 18),
            label: Text(
              widget.modoEdicaoPainel
                  ? 'Salvar Alterações no Cofre'
                  : 'Confirmar e concluir cadastro',
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
              foregroundColor: Colors.white,
              disabledBackgroundColor: const Color(0xFF94A3B8),
              disabledForegroundColor: Colors.white70,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            ),
          ),
      ],
    );
  }
}

class _Etapa1EmpresaFiscalStep extends StatelessWidget {
  final Color corTexto;
  final Color corSub;

  const _Etapa1EmpresaFiscalStep({
    required this.corTexto,
    required this.corSub,
  });

  @override
  Widget build(BuildContext context) {
    final wizard = _WizardOnboardingProvider.of(context);
    final e1 = wizard.estado.etapa1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _tituloSecao(
          '1. Dados Cadastrais e Enquadramento Fiscal',
          'Esses dados definem o porte da empresa e elegibilidade a benefícios legais (como exclusividade ME/EPP da LC 123/2006).',
          corTexto,
          corSub,
        ),
        const SizedBox(height: 20),
        _linhaResponsiva([
          _campoTextoWizard(
            label: 'Razão Social *',
            hint: 'Ex.: Aurora Tecnologia e Sistemas LTDA',
            valorInicial: e1.razaoSocial,
            onChanged: (v) => wizard.atualizarEstado(
              (a) => a.copyWith(etapa1: a.etapa1.copyWith(razaoSocial: v)),
            ),
          ),
          _campoTextoWizard(
            label: 'Nome Fantasia',
            hint: 'Ex.: Aurora Tech',
            valorInicial: e1.nomeFantasia,
            onChanged: (v) => wizard.atualizarEstado(
              (a) => a.copyWith(etapa1: a.etapa1.copyWith(nomeFantasia: v)),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        _linhaResponsiva([
          CnpjInput(
            key: const Key('campo_cnpj_onboarding'),
            label: 'CNPJ *',
            valorInicial: e1.cnpj,
            onChanged: (v) => wizard.atualizarEstado(
              (a) => a.copyWith(etapa1: a.etapa1.copyWith(cnpj: v)),
            ),
          ),
          _dropdownSimplesWizard(
            label: 'Porte Empresarial *',
            valor: e1.porte,
            itens: const [
              ('MEI', 'MEI — Microempreendedor Individual'),
              ('ME', 'ME — Microempresa'),
              ('EPP', 'EPP — Empresa de Pequeno Porte'),
              ('MEDIO', 'Médio Porte'),
              ('GRANDE', 'Grande Porte'),
            ],
            onChanged: (v) => wizard.atualizarEstado(
              (a) => a.copyWith(
                etapa1: a.etapa1.copyWith(porte: v),
                etapa4: a.etapa4.copyWith(
                  beneficioMeEpp: v == 'MEI' || v == 'ME' || v == 'EPP',
                ),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        _linhaResponsiva([
          _dropdownSimplesWizard(
            label: 'Regime Tributário *',
            valor: e1.regimeTributario,
            itens: const [
              ('Simples Nacional', 'Simples Nacional'),
              ('Lucro Presumido', 'Lucro Presumido'),
              ('Lucro Real', 'Lucro Real'),
            ],
            onChanged: (v) => wizard.atualizarEstado(
              (a) => a.copyWith(etapa1: a.etapa1.copyWith(regimeTributario: v)),
            ),
          ),
          _campoTextoWizard(
            label: 'Ano de Fundação',
            hint: '2020',
            valorInicial: e1.anoFundacao,
            teclado: TextInputType.number,
            onChanged: (v) => wizard.atualizarEstado(
              (a) => a.copyWith(etapa1: a.etapa1.copyWith(anoFundacao: v)),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        _linhaResponsiva([
          _campoTextoWizard(
            label: 'Inscrição Estadual (opcional)',
            hint: 'Isento ou número IE',
            valorInicial: e1.inscricaoEstadual,
            onChanged: (v) => wizard.atualizarEstado(
              (a) => a.copyWith(
                etapa1: a.etapa1.copyWith(inscricaoEstadual: v),
              ),
            ),
          ),
          _campoTextoWizard(
            label: 'Inscrição Municipal (opcional)',
            hint: 'Número IM',
            valorInicial: e1.inscricaoMunicipal,
            onChanged: (v) => wizard.atualizarEstado(
              (a) => a.copyWith(
                etapa1: a.etapa1.copyWith(inscricaoMunicipal: v),
              ),
            ),
          ),
        ]),
      ],
    );
  }
}

class _Etapa2ResponsavelSedeStep extends StatelessWidget {
  final Color corTexto;
  final Color corSub;

  const _Etapa2ResponsavelSedeStep({
    required this.corTexto,
    required this.corSub,
  });

  @override
  Widget build(BuildContext context) {
    final wizard = _WizardOnboardingProvider.of(context);
    final e2 = wizard.estado.etapa2;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _tituloSecao(
          '2. Responsável Legal e Endereço Sede',
          'Armazenados exclusivamente no banco isolado `db_licitacoes_cofre` com criptografia autenticada AES-256-GCM.',
          corTexto,
          corSub,
        ),
        const SizedBox(height: 20),
        _linhaResponsiva([
          _campoTextoWizard(
            label: 'Nome Completo do Representante Legal *',
            hint: 'Nome do sócio ou procurador',
            valorInicial: e2.respNome,
            onChanged: (v) => wizard.atualizarEstado(
              (a) => a.copyWith(etapa2: a.etapa2.copyWith(respNome: v)),
            ),
          ),
          _campoTextoWizard(
            label: 'CPF do Representante (11 dígitos) *',
            hint: '000.000.000-00',
            valorInicial: e2.respCpf,
            onChanged: (v) => wizard.atualizarEstado(
              (a) => a.copyWith(etapa2: a.etapa2.copyWith(respCpf: v)),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        _linhaResponsiva([
          _campoTextoWizard(
            label: 'Cargo / Função *',
            hint: 'Ex.: Sócio-Administrador, Diretor Comercial',
            valorInicial: e2.respCargo,
            onChanged: (v) => wizard.atualizarEstado(
              (a) => a.copyWith(etapa2: a.etapa2.copyWith(respCargo: v)),
            ),
          ),
          _campoTextoWizard(
            label: 'Telefone / WhatsApp com DDD *',
            hint: '(13) 99999-0000',
            valorInicial: e2.respTelefone,
            teclado: TextInputType.phone,
            onChanged: (v) => wizard.atualizarEstado(
              (a) => a.copyWith(etapa2: a.etapa2.copyWith(respTelefone: v)),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        _campoTextoWizard(
          label: 'E-mail Corporativo do Setor de Licitações *',
          hint: 'licitacoes@suaempresa.com.br',
          valorInicial: e2.respEmail,
          teclado: TextInputType.emailAddress,
          onChanged: (v) => wizard.atualizarEstado(
            (a) => a.copyWith(etapa2: a.etapa2.copyWith(respEmail: v)),
          ),
        ),
        const SizedBox(height: 22),
        Text(
          'Endereço da Sede Empresarial',
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            color: corTexto,
          ),
        ),
        const SizedBox(height: 12),
        _linhaResponsiva([
          _campoTextoWizard(
            label: 'CEP',
            hint: '11000-000',
            valorInicial: e2.cep,
            onChanged: (v) => wizard.atualizarEstado(
              (a) => a.copyWith(etapa2: a.etapa2.copyWith(cep: v)),
            ),
          ),
          _campoTextoWizard(
            label: 'Logradouro (Rua / Avenida) *',
            hint: 'Av. Conselheiro Nébias',
            valorInicial: e2.logradouro,
            onChanged: (v) => wizard.atualizarEstado(
              (a) => a.copyWith(etapa2: a.etapa2.copyWith(logradouro: v)),
            ),
          ),
          _campoTextoWizard(
            label: 'Número',
            hint: '754',
            valorInicial: e2.numero,
            onChanged: (v) => wizard.atualizarEstado(
              (a) => a.copyWith(etapa2: a.etapa2.copyWith(numero: v)),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        _linhaResponsiva([
          _campoTextoWizard(
            label: 'Bairro',
            hint: 'Boqueirão',
            valorInicial: e2.bairro,
            onChanged: (v) => wizard.atualizarEstado(
              (a) => a.copyWith(etapa2: a.etapa2.copyWith(bairro: v)),
            ),
          ),
          _campoTextoWizard(
            label: 'Município Sede *',
            hint: 'Santos',
            valorInicial: e2.municipio,
            onChanged: (v) => wizard.atualizarEstado(
              (a) => a.copyWith(etapa2: a.etapa2.copyWith(municipio: v)),
            ),
          ),
          _dropdownSimplesWizard(
            label: 'UF Sede *',
            valor: e2.ufSede,
            itens: todasUfsBrasil.map((u) => (u, u)).toList(),
            onChanged: (v) => wizard.atualizarEstado(
              (a) => a.copyWith(etapa2: a.etapa2.copyWith(ufSede: v)),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        _campoTextoWizard(
          label: 'Complemento (opcional)',
          hint: 'Sala, Conjunto, Galpão',
          valorInicial: e2.complemento,
          onChanged: (v) => wizard.atualizarEstado(
            (a) => a.copyWith(etapa2: a.etapa2.copyWith(complemento: v)),
          ),
        ),
      ],
    );
  }
}

class _Etapa3RamoAbrangenciaStep extends StatelessWidget {
  final Color corTexto;
  final Color corSub;
  final Color corBorda;

  const _Etapa3RamoAbrangenciaStep({
    required this.corTexto,
    required this.corSub,
    required this.corBorda,
  });

  @override
  Widget build(BuildContext context) {
    final wizard = _WizardOnboardingProvider.of(context);
    final e3 = wizard.estado.etapa3;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _tituloSecao(
          '3. Ramo de Atuação, CNAEs e Abrangência Geográfica',
          'O motor de recomendações cruza essas informações com o objeto, órgão e estado de cada edital do PNCP.',
          corTexto,
          corSub,
        ),
        const SizedBox(height: 20),
        Text(
          'Atividade Principal (CNAE) *',
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: corTexto,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue:
              catalogoCnaesLicitacao.any((c) => c.codigo == e3.cnaePrincipal)
                  ? e3.cnaePrincipal
                  : catalogoCnaesLicitacao.first.codigo,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            isDense: true,
          ),
          items: catalogoCnaesLicitacao
              .map(
                (c) => DropdownMenuItem(
                  value: c.codigo,
                  child: Text(
                    '${c.codigo} — ${c.descricao} (${c.segmento})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(),
          onChanged: (codigo) {
            if (codigo == null) return;
            final item = catalogoCnaesLicitacao.firstWhere(
              (c) => c.codigo == codigo,
            );
            wizard.atualizarEstado(
              (a) {
                final novosSegs = Set<String>.from(a.etapa3.segmentosSelecionados)
                  ..add(item.segmento);
                final palavras = a.etapa3.palavrasPositivas.trim().isEmpty
                    ? item.palavrasSugeridas
                    : a.etapa3.palavrasPositivas;
                return a.copyWith(
                  etapa3: a.etapa3.copyWith(
                    cnaePrincipal: item.codigo,
                    descricaoCnaePrincipal: item.descricao,
                    segmentosSelecionados: novosSegs,
                    palavrasPositivas: palavras,
                  ),
                );
              },
              incrementarRevisao: aPalavrasVazias(e3.palavrasPositivas),
            );
          },
        ),
        const SizedBox(height: 16),
        Text(
          'CNAEs Secundários / Segmentos Complementares',
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: corTexto,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: catalogoCnaesLicitacao
              .where((c) => c.codigo != e3.cnaePrincipal)
              .map((c) {
            final sel = e3.cnaesSecundarios.contains(c.codigo);
            return FilterChip(
              label: Text('${c.segmento} (${c.codigo})'),
              selected: sel,
              onSelected: (v) {
                wizard.atualizarEstado((a) {
                  final novosCnaes = Set<String>.from(a.etapa3.cnaesSecundarios);
                  final novosSegs =
                      Set<String>.from(a.etapa3.segmentosSelecionados);
                  if (v) {
                    novosCnaes.add(c.codigo);
                    novosSegs.add(c.segmento);
                  } else {
                    novosCnaes.remove(c.codigo);
                  }
                  return a.copyWith(
                    etapa3: a.etapa3.copyWith(
                      cnaesSecundarios: novosCnaes,
                      segmentosSelecionados: novosSegs,
                    ),
                  );
                });
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 20),
        _campoTextoWizard(
          label: 'Palavras-chave POSITIVAS (o que sua empresa fornece) *',
          hint:
              'Separadas por vírgula. Ex.: Software, Cloud, Suporte, Licenciamento',
          valorInicial: e3.palavrasPositivas,
          onChanged: (v) => wizard.atualizarEstado(
            (a) => a.copyWith(etapa3: a.etapa3.copyWith(palavrasPositivas: v)),
          ),
        ),
        const SizedBox(height: 16),
        _campoTextoWizard(
          label:
              'Palavras-chave NEGATIVAS (termos para excluir das recomendações)',
          hint:
              'Separadas por vírgula. Ex.: Merenda Escolar, Medicamento, Pavimentação',
          valorInicial: e3.palavrasNegativas,
          onChanged: (v) => wizard.atualizarEstado(
            (a) => a.copyWith(etapa3: a.etapa3.copyWith(palavrasNegativas: v)),
          ),
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Estados (UFs) onde sua empresa pode entregar/atuar *',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: corTexto,
                ),
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Checkbox(
                  value: e3.atuacaoNacional,
                  onChanged: (v) => wizard.atualizarEstado(
                    (a) => a.copyWith(
                      etapa3: a.etapa3.copyWith(atuacaoNacional: v ?? false),
                    ),
                  ),
                ),
                Text(
                  'Atuação Nacional (27 UFs)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: corTexto,
                  ),
                ),
              ],
            ),
          ],
        ),
        if (!e3.atuacaoNacional) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: todasUfsBrasil.map((uf) {
              final sel = e3.ufsAtuacao.contains(uf);
              return FilterChip(
                label: Text(uf),
                selected: sel,
                onSelected: (v) {
                  wizard.atualizarEstado((a) {
                    final novasUfs = Set<String>.from(a.etapa3.ufsAtuacao);
                    if (v) {
                      novasUfs.add(uf);
                    } else {
                      novasUfs.remove(uf);
                    }
                    return a.copyWith(
                      etapa3: a.etapa3.copyWith(ufsAtuacao: novasUfs),
                    );
                  });
                },
              );
            }).toList(),
          ),
        ],
        const SizedBox(height: 20),
        Text(
          'Esferas Governamentais de Interesse',
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: corTexto,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: const [
            ('FEDERAL', 'Federal'),
            ('ESTADUAL', 'Estadual'),
            ('MUNICIPAL', 'Municipal'),
            ('DISTRITAL', 'Distrital'),
          ].map((item) {
            final sel = e3.esferasInteresse.contains(item.$1);
            return FilterChip(
              label: Text(item.$2),
              selected: sel,
              onSelected: (v) {
                wizard.atualizarEstado((a) {
                  final novasEsferas =
                      Set<String>.from(a.etapa3.esferasInteresse);
                  if (v) {
                    novasEsferas.add(item.$1);
                  } else {
                    novasEsferas.remove(item.$1);
                  }
                  return a.copyWith(
                    etapa3: a.etapa3.copyWith(esferasInteresse: novasEsferas),
                  );
                });
              },
            );
          }).toList(),
        ),
      ],
    );
  }

  static bool aPalavrasVazias(String s) => s.trim().isEmpty;
}

class _Etapa4CapacidadeHabilitacaoStep extends StatelessWidget {
  final Color corTexto;
  final Color corSub;

  const _Etapa4CapacidadeHabilitacaoStep({
    required this.corTexto,
    required this.corSub,
  });

  @override
  Widget build(BuildContext context) {
    final wizard = _WizardOnboardingProvider.of(context);
    final e4 = wizard.estado.etapa4;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _tituloSecao(
          '4. Capacidade Operacional, Financeira e Habilitação',
          'Define sua faixa ideal de contratos, margem mínima alvo e prontidão documental (dados estratégicos cifrados no Cofre).',
          corTexto,
          corSub,
        ),
        const SizedBox(height: 20),
        _linhaResponsiva([
          _campoTextoWizard(
            label: 'Capital Social (R\$)',
            hint: '250000',
            valorInicial: e4.capitalSocial,
            teclado: TextInputType.number,
            onChanged: (v) => wizard.atualizarEstado(
              (a) => a.copyWith(etapa4: a.etapa4.copyWith(capitalSocial: v)),
            ),
          ),
          _campoTextoWizard(
            label: 'Ticket Mínimo por Licitação (R\$)',
            hint: '10000',
            valorInicial: e4.ticketMinimo,
            teclado: TextInputType.number,
            onChanged: (v) => wizard.atualizarEstado(
              (a) => a.copyWith(etapa4: a.etapa4.copyWith(ticketMinimo: v)),
            ),
          ),
          _campoTextoWizard(
            label: 'Ticket Máximo por Licitação (R\$)',
            hint: '800000',
            valorInicial: e4.ticketMaximo,
            teclado: TextInputType.number,
            onChanged: (v) => wizard.atualizarEstado(
              (a) => a.copyWith(etapa4: a.etapa4.copyWith(ticketMaximo: v)),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        _linhaResponsiva([
          _campoTextoWizard(
            label: 'Margem Mínima Alvo (%) — Base de Segurança',
            hint: 'Ex.: 18.0',
            valorInicial: e4.margemAlvo,
            teclado: TextInputType.number,
            onChanged: (v) => wizard.atualizarEstado(
              (a) => a.copyWith(etapa4: a.etapa4.copyWith(margemAlvo: v)),
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Usar benefícios ME/EPP (LC 123/2006)',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: corTexto,
              ),
            ),
            subtitle: Text(
              'Empate ficto e licitações exclusivas até R\$ 80 mil.',
              style: TextStyle(fontSize: 12, color: corSub),
            ),
            value: e4.beneficioMeEpp,
            onChanged: (v) => wizard.atualizarEstado(
              (a) => a.copyWith(etapa4: a.etapa4.copyWith(beneficioMeEpp: v)),
            ),
          ),
        ]),
        const SizedBox(height: 18),
        Text(
          'Modalidades Preferidas *',
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: corTexto,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: const [
            'Pregão',
            'Dispensa',
            'Concorrência',
            'Inexigibilidade',
            'Credenciamento',
          ].map((mod) {
            final sel = e4.modalidadesPreferidas.contains(mod);
            return FilterChip(
              label: Text(mod),
              selected: sel,
              onSelected: (v) {
                wizard.atualizarEstado((a) {
                  final novasMods =
                      Set<String>.from(a.etapa4.modalidadesPreferidas);
                  if (v) {
                    novasMods.add(mod);
                  } else {
                    novasMods.remove(mod);
                  }
                  return a.copyWith(
                    etapa4: a.etapa4.copyWith(modalidadesPreferidas: novasMods),
                  );
                });
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 20),
        Text(
          'Certidões e Documentos de Habilitação Já Regularizados',
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: corTexto,
          ),
        ),
        const SizedBox(height: 8),
        ...certidoesPadraoHabilitacao.map((cert) {
          final marcado = e4.certidoesDisponiveis.contains(cert);
          return CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(cert, style: TextStyle(fontSize: 13, color: corTexto)),
            value: marcado,
            onChanged: (v) {
              wizard.atualizarEstado((a) {
                final novasCerts =
                    Set<String>.from(a.etapa4.certidoesDisponiveis);
                if (v == true) {
                  novasCerts.add(cert);
                } else {
                  novasCerts.remove(cert);
                }
                return a.copyWith(
                  etapa4: a.etapa4.copyWith(certidoesDisponiveis: novasCerts),
                );
              });
            },
          );
        }),
      ],
    );
  }
}

class _Etapa5TermosLgpdStep extends StatelessWidget {
  final Color corTexto;
  final Color corSub;
  final Color corBorda;

  const _Etapa5TermosLgpdStep({
    required this.corTexto,
    required this.corSub,
    required this.corBorda,
  });

  @override
  Widget build(BuildContext context) {
    final wizard = _WizardOnboardingProvider.of(context);
    final e1 = wizard.estado.etapa1;
    final e3 = wizard.estado.etapa3;
    final e4 = wizard.estado.etapa4;
    final e5 = wizard.estado.etapa5;
    final todosMarcados = e5.aceiteObrigatorioCompleto;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _tituloSecao(
          '5. Revisão Final, Proteção de Dados (LGPD) e Assinatura dos Termos',
          'Confira o resumo do seu perfilamento e formalize o aceite eletrônico exigido pela Lei nº 13.709/2018 (LGPD).',
          corTexto,
          corSub,
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF004CA3).withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: const Color(0xFF004CA3).withValues(alpha: 0.22),
            ),
          ),
          child: Wrap(
            spacing: 24,
            runSpacing: 10,
            children: [
              _itemResumo('Empresa', e1.razaoSocial, corTexto, corSub),
              _itemResumo(
                'CNPJ / Porte',
                '${e1.cnpj} (${e1.porte})',
                corTexto,
                corSub,
              ),
              _itemResumo(
                'Abrangência',
                e3.atuacaoNacional
                    ? 'Nacional (27 UFs)'
                    : e3.ufsAtuacao.join(', '),
                corTexto,
                corSub,
              ),
              _itemResumo(
                'CNAE Principal',
                e3.cnaePrincipal,
                corTexto,
                corSub,
              ),
              _itemResumo(
                'Faixa de Ticket',
                'R\$ ${e4.ticketMinimo} a R\$ ${e4.ticketMaximo}',
                corTexto,
                corSub,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Instrumento de Termos e Condições de Uso e Privacidade (${TermoUsoPrivacidadeOficial.versaoAtual})',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: corTexto,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: wizard.abrirModalContrato,
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: const Text('Expandir contrato completo'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          height: 165,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: corBorda),
          ),
          child: const SingleChildScrollView(
            child: Text(
              TermoUsoPrivacidadeOficial.textoIntegral,
              style: TextStyle(fontSize: 12.2, height: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            key: const Key('botao_marcar_todos_termos'),
            onPressed: () {
              final novo = !todosMarcados;
              wizard.atualizarEstado(
                (a) => a.copyWith(
                  etapa5: a.etapa5.copyWith(
                    aceiteTermosLgpd: novo,
                    aceitePerfilamento: novo,
                  ),
                ),
              );
            },
            icon: Icon(
              todosMarcados
                  ? Icons.check_box_rounded
                  : Icons.check_box_outline_blank_rounded,
              size: 18,
            ),
            label: Text(
              todosMarcados
                  ? 'Desmarcar aceites obrigatórios'
                  : 'Aceitar todos os termos obrigatórios com 1 clique',
            ),
          ),
        ),
        CheckboxListTile(
          key: const Key('check_termos_uso'),
          dense: true,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: e5.aceiteTermosLgpd,
          onChanged: (v) => wizard.atualizarEstado(
            (a) => a.copyWith(
              etapa5: a.etapa5.copyWith(aceiteTermosLgpd: v ?? false),
            ),
          ),
          title: Text(
            'Li e aceito os Termos de Uso e a Política de Privacidade (LGPD) *',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: corTexto,
            ),
          ),
        ),
        CheckboxListTile(
          key: const Key('check_perfilamento'),
          dense: true,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: e5.aceitePerfilamento,
          onChanged: (v) => wizard.atualizarEstado(
            (a) => a.copyWith(
              etapa5: a.etapa5.copyWith(aceitePerfilamento: v ?? false),
            ),
          ),
          title: Text(
            'Autorizo o tratamento dos dados empresariais para perfilamento e recomendação personalizada de licitações públicas. *',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: corTexto,
            ),
          ),
        ),
        CheckboxListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: e5.aceiteComunicacoes,
          onChanged: (v) => wizard.atualizarEstado(
            (a) => a.copyWith(
              etapa5: a.etapa5.copyWith(aceiteComunicacoes: v ?? false),
            ),
          ),
          title: Text(
            '(Opcional) Desejo receber alertas sobre prazos, certidões e novos editais compatíveis (revogável a qualquer momento).',
            style: TextStyle(fontSize: 12.8, color: corSub),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: corBorda),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.draw_rounded,
                    size: 18,
                    color: Color(0xFF004CA3),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Assinatura Eletrônica do Representante *',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: corTexto,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Confirme seu nome completo abaixo para assinar eletronicamente os Termos e Condições (com registro de data/hora UTC e versão ${TermoUsoPrivacidadeOficial.versaoAtual}).',
                style: TextStyle(fontSize: 12, color: corSub),
              ),
              const SizedBox(height: 10),
              TextFormField(
                key: const Key('campo_assinatura_eletronica'),
                initialValue: e5.assinaturaEletronica,
                onChanged: (v) => wizard.atualizarEstado(
                  (a) => a.copyWith(
                    etapa5: a.etapa5.copyWith(assinaturaEletronica: v),
                  ),
                ),
                decoration: const InputDecoration(
                  labelText: 'Nome completo do assinante *',
                  hintText: 'Digite seu nome completo como assinatura',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

Widget _tituloSecao(
  String titulo,
  String descricao,
  Color corTexto,
  Color corSub,
) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        titulo,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: corTexto,
        ),
      ),
      const SizedBox(height: 4),
      Text(descricao, style: TextStyle(fontSize: 13, color: corSub)),
    ],
  );
}

Widget _linhaResponsiva(List<Widget> filhos) {
  return LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 640) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < filhos.length; i++) ...[
              if (i > 0) const SizedBox(height: 14),
              filhos[i],
            ],
          ],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < filhos.length; i++) ...[
            if (i > 0) const SizedBox(width: 14),
            Expanded(child: filhos[i]),
          ],
        ],
      );
    },
  );
}

Widget _campoTextoWizard({
  required String label,
  required String hint,
  required String valorInicial,
  required ValueChanged<String> onChanged,
  TextInputType teclado = TextInputType.text,
}) {
  return TextFormField(
    initialValue: valorInicial,
    keyboardType: teclado,
    onChanged: onChanged,
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      border: const OutlineInputBorder(),
      isDense: true,
    ),
  );
}

Widget _dropdownSimplesWizard({
  required String label,
  required String valor,
  required List<(String, String)> itens,
  required ValueChanged<String> onChanged,
}) {
  final valorSeguro = itens.any((e) => e.$1 == valor) ? valor : itens.first.$1;
  return DropdownButtonFormField<String>(
    isExpanded: true,
    initialValue: valorSeguro,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      isDense: true,
    ),
    items: itens
        .map(
          (i) => DropdownMenuItem(
            value: i.$1,
            child: Text(i.$2, overflow: TextOverflow.ellipsis),
          ),
        )
        .toList(),
    onChanged: (v) {
      if (v != null) onChanged(v);
    },
  );
}

Widget _itemResumo(
  String rotulo,
  String valor,
  Color corTexto,
  Color corSub,
) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(rotulo, style: TextStyle(fontSize: 11.5, color: corSub)),
      const SizedBox(height: 2),
      Text(
        valor.trim().isEmpty ? '—' : valor.trim(),
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: corTexto,
        ),
      ),
    ],
  );
}
