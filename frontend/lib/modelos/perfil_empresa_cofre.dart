/// Modelos de domínio do Cofre de Dados Sensíveis, validadores fiscais (CPF/CNPJ),
/// Termos de Uso & Política de Privacidade (LGPD / Marco Civil) e gerador de empresas fictícias.
library;

class OpcaoCnaeCatalogo {
  final String codigo;
  final String descricao;
  final String segmento;
  final String palavrasSugeridas;

  const OpcaoCnaeCatalogo({
    required this.codigo,
    required this.descricao,
    required this.segmento,
    required this.palavrasSugeridas,
  });
}

const List<OpcaoCnaeCatalogo> catalogoCnaesLicitacao = [
  OpcaoCnaeCatalogo(
    codigo: '6201501',
    descricao: 'Desenvolvimento de programas de computador sob encomenda',
    segmento: 'Tecnologia da Informação',
    palavrasSugeridas:
        'Software, Sistema Web, Cloud, Licenciamento, Suporte Técnico, API',
  ),
  OpcaoCnaeCatalogo(
    codigo: '6204000',
    descricao: 'Consultoria em tecnologia da informação e cibersegurança',
    segmento: 'TI & Cibersegurança',
    palavrasSugeridas:
        'Consultoria TI, Segurança da Informação, LGPD, Rede, Servidor, Firewall',
  ),
  OpcaoCnaeCatalogo(
    codigo: '4120400',
    descricao: 'Construção de edifícios e obras de engenharia civil',
    segmento: 'Engenharia & Obras',
    palavrasSugeridas:
        'Reforma, Obra Civil, Pavimentação, Manutenção Predial, Engenharia',
  ),
  OpcaoCnaeCatalogo(
    codigo: '4664800',
    descricao:
        'Comércio atacadista de máquinas, aparelhos e equipamentos hospitalares',
    segmento: 'Saúde & Hospitalar',
    palavrasSugeridas:
        'Equipamento Médico, Hospitalar, Insumos, Ambulatorial, Laboratório',
  ),
  OpcaoCnaeCatalogo(
    codigo: '4751201',
    descricao: 'Comércio varejista especializado de equipamentos de informática',
    segmento: 'Equipamentos de Informática',
    palavrasSugeridas:
        'Notebook, Computador, Monitor, Impressora, Periféricos, Switch',
  ),
  OpcaoCnaeCatalogo(
    codigo: '3101200',
    descricao: 'Fabricação e fornecimento de móveis corporativos e escolares',
    segmento: 'Mobiliário & Escritório',
    palavrasSugeridas:
        'Mobiliário, Cadeira Ergonômica, Mesa, Armário, Carteira Escolar',
  ),
  OpcaoCnaeCatalogo(
    codigo: '8121400',
    descricao: 'Limpeza em prédios, conservação e terceirização predial',
    segmento: 'Facilities & Conservação',
    palavrasSugeridas:
        'Limpeza Predial, Conservação, Jardinagem, Portaria, Zeladoria',
  ),
  OpcaoCnaeCatalogo(
    codigo: '4321500',
    descricao: 'Instalação e manutenção elétrica e energia solar fotovoltaica',
    segmento: 'Elétrica & Energia',
    palavrasSugeridas:
        'Instalação Elétrica, Iluminação LED, Fotovoltaica, Subestação, Gerador',
  ),
];

const List<String> todasUfsBrasil = [
  'AC', 'AL', 'AP', 'AM', 'BA', 'CE', 'DF', 'ES', 'GO',
  'MA', 'MT', 'MS', 'MG', 'PA', 'PB', 'PR', 'PE', 'PI',
  'RJ', 'RN', 'RS', 'RO', 'RR', 'SC', 'SP', 'SE', 'TO',
];

const List<String> certidoesPadraoHabilitacao = [
  'SICAF Regularizado',
  'CND Tributos Federais e Dívida Ativa (PGFN)',
  'CRF Regularidade do FGTS (Caixa)',
  'CNDT Certidão Negativa de Débitos Trabalhistas',
  'CND Estadual e Municipal',
  'Balanço Patrimonial Registrado',
  'Atestado(s) de Capacidade Técnica',
];

class ValidadorDocumentosBrasil {
  const ValidadorDocumentosBrasil._();

  static String somenteDigitos(String valor) =>
      valor.replaceAll(RegExp(r'[^0-9]'), '');

  static String somenteAlfanumericos(String valor) =>
      valor.replaceAll(RegExp(r'[^0-9A-Za-z]'), '').toUpperCase();

  static String formatarCnpj(String valor) {
    final v = normalizarCnpjParcial(valor);
    if (v.length != 14) return formatarCnpjParcial(v);
    return '${v.substring(0, 2)}.${v.substring(2, 5)}.${v.substring(5, 8)}/${v.substring(8, 12)}-${v.substring(12, 14)}';
  }

  /// Normaliza caracteres de entrada para CNPJ alfanumérico (até 14 posições):
  /// - Primeiras 12 posições: A-Z e 0-9 (maiúsculas)
  /// - Últimas 2 posições (DVs): somente 0-9
  static String normalizarCnpjParcial(String valor) {
    final buffer = StringBuffer();
    for (var i = 0; i < valor.length; i++) {
      final ch = valor[i].toUpperCase();
      final ehDigito = ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57;
      final ehLetra = ch.codeUnitAt(0) >= 65 && ch.codeUnitAt(0) <= 90;
      if (buffer.length < 12) {
        if (ehDigito || ehLetra) buffer.write(ch);
      } else if (buffer.length < 14) {
        if (ehDigito) buffer.write(ch);
      } else {
        break;
      }
    }
    return buffer.toString();
  }

  /// Aplica a máscara progressiva `00.000.000/0000-00` para até 14 caracteres.
  static String formatarCnpjParcial(String valor) {
    final limpo = normalizarCnpjParcial(valor);
    final sb = StringBuffer();
    for (var i = 0; i < limpo.length; i++) {
      if (i == 2 || i == 5) sb.write('.');
      if (i == 8) sb.write('/');
      if (i == 12) sb.write('-');
      sb.write(limpo[i]);
    }
    return sb.toString();
  }

  /// Retorna `null` se válido; caso contrário, retorna `"CNPJ incompleto"` ou `"CNPJ inválido"`.
  static String? validarCnpjComMensagem(
    String? cnpj, {
    bool obrigatorio = true,
  }) {
    final limpo = somenteAlfanumericos(cnpj ?? '');
    if (limpo.isEmpty) {
      return obrigatorio ? 'CNPJ incompleto' : null;
    }
    if (limpo.length < 14) {
      return 'CNPJ incompleto';
    }
    if (!validarCnpj(limpo)) {
      return 'CNPJ inválido';
    }
    return null;
  }

  static String formatarCpf(String valor) {
    final v = somenteDigitos(valor);
    if (v.length != 11) return valor;
    return '${v.substring(0, 3)}.${v.substring(3, 6)}.${v.substring(6, 9)}-${v.substring(9, 11)}';
  }

  static bool validarCpf(String? cpf) {
    final digitos = somenteDigitos(cpf ?? '');
    if (digitos.length != 11) return false;
    if (digitos.split('').toSet().length == 1) return false;

    int calcular(int tam, int pesoInicial) {
      var soma = 0;
      for (var i = 0; i < tam; i++) {
        soma += int.parse(digitos[i]) * (pesoInicial - i);
      }
      final resto = (soma * 10) % 11;
      return resto == 10 ? 0 : resto;
    }

    final d1 = calcular(9, 10);
    final d2 = calcular(10, 11);
    return int.parse(digitos[9]) == d1 && int.parse(digitos[10]) == d2;
  }

  static bool validarCnpj(String? cnpj) {
    final limpo = somenteAlfanumericos(cnpj ?? '');
    if (limpo.length != 14) return false;
    if (limpo.split('').toSet().length == 1) return false;
    if (!RegExp(r'^\d{2}$').hasMatch(limpo.substring(12, 14))) return false;

    int valorChar(String ch) => ch.codeUnitAt(0) - 48;

    int calcular(int tam, List<int> pesos) {
      var soma = 0;
      for (var i = 0; i < tam; i++) {
        soma += valorChar(limpo[i]) * pesos[i];
      }
      final resto = soma % 11;
      return resto < 2 ? 0 : 11 - resto;
    }

    const pesos1 = [5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
    const pesos2 = [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];

    final d1 = calcular(12, pesos1);
    final d2 = calcular(13, pesos2);
    return int.parse(limpo[12]) == d1 && int.parse(limpo[13]) == d2;
  }

  static String gerarCpfValido(String noveDigitos) {
    final base = somenteDigitos(noveDigitos).padLeft(9, '0').substring(0, 9);
    int calc(String s, int peso) {
      var soma = 0;
      for (var i = 0; i < s.length; i++) {
        soma += int.parse(s[i]) * (peso - i);
      }
      final r = (soma * 10) % 11;
      return r == 10 ? 0 : r;
    }

    final d1 = calc(base, 10);
    final d2 = calc('$base$d1', 11);
    return '$base$d1$d2';
  }

  static String gerarCnpjValido(String dozeDigitos) {
    final base = somenteDigitos(dozeDigitos).padLeft(12, '0').substring(0, 12);
    int calc(String s, List<int> pesos) {
      var soma = 0;
      for (var i = 0; i < s.length; i++) {
        soma += (s.codeUnitAt(i) - 48) * pesos[i];
      }
      final r = soma % 11;
      return r < 2 ? 0 : 11 - r;
    }

    const p1 = [5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
    const p2 = [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
    final d1 = calc(base, p1);
    final d2 = calc('$base$d1', p2);
    return '$base$d1$d2';
  }
}

/// Texto jurídico padrão dos Termos e Condições de Uso e Aviso de Privacidade (LGPD).
class TermoUsoPrivacidadeOficial {
  static const String versaoAtual = 'v1.0-2026';

  static const String resumoExecutivo =
      'Ao prosseguir, você declara ciência e concordância com as condições de uso da plataforma LicitHub e '
      'autoriza o tratamento dos dados empresariais e do representante legal estritamente para perfilamento '
      'de oportunidades públicas, gestão de documentos e operação segura na plataforma.';

  static const String textoIntegral = '''
TERMOS E CONDIÇÕES GERAIS DE USO E POLÍTICA DE PRIVACIDADE — LICITHUB (v1.0-2026)

1. OBJETO E NATUREZA DA PLATAFORMA
O LicitHub é uma plataforma tecnológica voltada à organização, recomendação inteligente e apoio à gestão de processos licitatórios públicos divulgados em fontes oficiais (como o Portal Nacional de Contratações Públicas — PNCP, nos termos da Lei nº 14.133/2021). O LicitHub atua como ferramenta de apoio à decisão empresarial e não substitui a leitura integral dos editais oficiais nem a assessoria jurídica ou contábil da empresa licitante.

2. ISOLAMENTO DE DADOS E SEGURANÇA DA INFORMAÇÃO (ART. 46 DA LGPD)
Em conformidade com as boas práticas de cibersegurança e Privacy by Design:
a) Os dados cadastrais sensíveis, fiscais, estratégicos e do representante legal informados no Onboarding são armazenados em Banco de Dados Cofre segregado (`db_licitacoes_cofre`), isolado da base operacional de licitações por pseudonimização via identificador opaco (UUID);
b) Todos os blocos sensíveis são protegidos em repouso por criptografia autenticada em nível de aplicação no padrão AES-256-GCM com dados autenticados associados (AAD) e índices cegos HMAC-SHA256;
c) O isolamento multiempresa (multi-tenant) garante que informações estratégicas (como capital social, capacidade financeira e margem mínima alvo) jamais sejam compartilhadas entre empresas usuárias.

3. BASES LEGAIS E FINALIDADES DO TRATAMENTO (LEI Nº 13.709/2018 — LGPD)
Nos termos dos Arts. 7º (incisos I e V), 8º e 9º da Lei Geral de Proteção de Dados Pessoais:
• Controlador: LicitHub Plataforma Inteligente de Licitações (Projeto Acadêmico / MVP — Santos/SP, contato DPO/Encarregado: privacidade@licithub.com.br);
• Finalidade Essencial 1 (Execução de Contrato e Perfilamento): cruzar porte, CNAEs, regiões, esferas e capacidade operacional com editais públicos para ranquear oportunidades compatíveis;
• Finalidade Essencial 2 (Segurança e Prevenção à Fraude): validar unicidade cadastral (CPF/CNPJ) e manter registros de acesso conforme o Art. 15 da Lei nº 12.965/2014 (Marco Civil da Internet);
• Finalidade Opcional (Comunicações e Alertas): envio de notificações sobre prazos de propostas, vencimento de certidões e novos editais compatíveis, revogável a qualquer momento.

4. DIREITOS DO TITULAR (ART. 18 DA LGPD)
O titular ou representante legal poderá, a qualquer momento e gratuitamente, por meio da "Central de Privacidade e Cofre (LGPD)" disponível no menu da conta:
I. Confirmar a existência de tratamento e acessar a íntegra dos dados decifrados;
II. Corrigir dados incompletos, inexatos ou desatualizados;
III. Exportar seus dados em formato estruturado interoperável JSON (Portabilidade — Art. 18, V);
IV. Consultar a Trilha de Auditoria de operações realizadas sobre seu cofre (Art. 37);
V. Revogar consentimentos opcionais ou solicitar a Exclusão e Anonimização definitiva da conta e destruição criptográfica dos dados no Cofre (Art. 18, VI e IX), ressalvadas apenas as obrigações legais de guarda mínima previstas no Marco Civil da Internet.

5. RESPONSABILIDADES DO USUÁRIO E VALIDADE DO ACEITE ELETRÔNICO
O usuário declara que os dados informados são verdadeiros (ou expressamente fictícios para fins de simulação/avaliação acadêmica em ambiente de testes) e reconhece a validade jurídica da assinatura eletrônica mediante autenticação na plataforma, registro de data/hora UTC e resumo criptográfico SHA-256 deste instrumento, nos termos do Art. 10, § 2º da MP nº 2.200-2/2001 e da Lei nº 14.063/2020.
''';
}

class DadosIdentificacaoEmpresa {
  final String razaoSocial;
  final String nomeFantasia;
  final String cnpj;
  final String inscricaoEstadual;
  final String inscricaoMunicipal;
  final String porte;
  final String regimeTributario;
  final int? anoFundacao;
  final String cep;
  final String logradouro;
  final String numero;
  final String complemento;
  final String bairro;
  final String municipioSede;
  final String ufSede;

  const DadosIdentificacaoEmpresa({
    required this.razaoSocial,
    this.nomeFantasia = '',
    required this.cnpj,
    this.inscricaoEstadual = '',
    this.inscricaoMunicipal = '',
    this.porte = 'EPP',
    this.regimeTributario = 'Simples Nacional',
    this.anoFundacao,
    this.cep = '',
    required this.logradouro,
    this.numero = '',
    this.complemento = '',
    this.bairro = '',
    required this.municipioSede,
    required this.ufSede,
  });

  Map<String, dynamic> toJson() => {
        'razaoSocial': razaoSocial.trim(),
        'nomeFantasia': nomeFantasia.trim().isEmpty ? null : nomeFantasia.trim(),
        'cnpj': ValidadorDocumentosBrasil.somenteAlfanumericos(cnpj),
        'inscricaoEstadual':
            inscricaoEstadual.trim().isEmpty ? null : inscricaoEstadual.trim(),
        'inscricaoMunicipal': inscricaoMunicipal.trim().isEmpty
            ? null
            : inscricaoMunicipal.trim(),
        'porte': porte.trim().toUpperCase(),
        'regimeTributario': regimeTributario.trim(),
        'anoFundacao': anoFundacao,
        'cep': cep.trim().isEmpty ? null : cep.trim(),
        'logradouro': logradouro.trim(),
        'numero': numero.trim().isEmpty ? null : numero.trim(),
        'complemento': complemento.trim().isEmpty ? null : complemento.trim(),
        'bairro': bairro.trim().isEmpty ? null : bairro.trim(),
        'municipioSede': municipioSede.trim(),
        'ufSede': ufSede.trim().toUpperCase(),
      };

  factory DadosIdentificacaoEmpresa.fromJson(Map<String, dynamic> json) {
    return DadosIdentificacaoEmpresa(
      razaoSocial: json['razaoSocial']?.toString() ?? '',
      nomeFantasia: json['nomeFantasia']?.toString() ?? '',
      cnpj: json['cnpj']?.toString() ?? '',
      inscricaoEstadual: json['inscricaoEstadual']?.toString() ?? '',
      inscricaoMunicipal: json['inscricaoMunicipal']?.toString() ?? '',
      porte: json['porte']?.toString() ?? 'EPP',
      regimeTributario:
          json['regimeTributario']?.toString() ?? 'Simples Nacional',
      anoFundacao: (json['anoFundacao'] as num?)?.toInt(),
      cep: json['cep']?.toString() ?? '',
      logradouro: json['logradouro']?.toString() ?? '',
      numero: json['numero']?.toString() ?? '',
      complemento: json['complemento']?.toString() ?? '',
      bairro: json['bairro']?.toString() ?? '',
      municipioSede: json['municipioSede']?.toString() ?? '',
      ufSede: json['ufSede']?.toString() ?? 'SP',
    );
  }
}

class DadosResponsavelLegal {
  final String nomeCompleto;
  final String cpf;
  final String cargo;
  final String emailCorporativo;
  final String telefoneWhatsapp;

  const DadosResponsavelLegal({
    required this.nomeCompleto,
    required this.cpf,
    required this.cargo,
    required this.emailCorporativo,
    required this.telefoneWhatsapp,
  });

  Map<String, dynamic> toJson() => {
        'nomeCompleto': nomeCompleto.trim(),
        'cpf': ValidadorDocumentosBrasil.somenteDigitos(cpf),
        'cargo': cargo.trim(),
        'emailCorporativo': emailCorporativo.trim().toLowerCase(),
        'telefoneWhatsapp': telefoneWhatsapp.trim(),
      };

  factory DadosResponsavelLegal.fromJson(Map<String, dynamic> json) {
    return DadosResponsavelLegal(
      nomeCompleto: json['nomeCompleto']?.toString() ?? '',
      cpf: json['cpf']?.toString() ?? '',
      cargo: json['cargo']?.toString() ?? 'Sócio-Administrador',
      emailCorporativo: json['emailCorporativo']?.toString() ?? '',
      telefoneWhatsapp: json['telefoneWhatsapp']?.toString() ?? '',
    );
  }
}

class DadosEstrategicosPerfilamento {
  final bool atuacaoNacional;
  final List<String> ufsAtuacao;
  final List<String> esferasInteresse;
  final String cnaePrincipal;
  final String descricaoCnaePrincipal;
  final List<String> cnaesSecundarios;
  final List<String> segmentosAtuacao;
  final String palavrasChavePositivas;
  final String palavrasChaveNegativas;
  final List<String> modalidadesPreferidas;
  final double? capitalSocial;
  final double? ticketMinimo;
  final double? ticketMaximo;
  final double? margemMinimaAlvoPercentual;
  final bool beneficioMeEpp;
  final List<String> certidoesDisponiveis;

  const DadosEstrategicosPerfilamento({
    this.atuacaoNacional = false,
    required this.ufsAtuacao,
    required this.esferasInteresse,
    required this.cnaePrincipal,
    this.descricaoCnaePrincipal = '',
    this.cnaesSecundarios = const [],
    this.segmentosAtuacao = const [],
    required this.palavrasChavePositivas,
    this.palavrasChaveNegativas = '',
    required this.modalidadesPreferidas,
    this.capitalSocial,
    this.ticketMinimo,
    this.ticketMaximo,
    this.margemMinimaAlvoPercentual,
    this.beneficioMeEpp = true,
    this.certidoesDisponiveis = const [],
  });

  Map<String, dynamic> toJson() => {
        'atuacaoNacional': atuacaoNacional,
        'ufsAtuacao': ufsAtuacao,
        'esferasInteresse': esferasInteresse,
        'cnaePrincipal': cnaePrincipal.trim(),
        'descricaoCnaePrincipal': descricaoCnaePrincipal.trim().isEmpty
            ? null
            : descricaoCnaePrincipal.trim(),
        'cnaesSecundarios': cnaesSecundarios,
        'segmentosAtuacao': segmentosAtuacao,
        'palavrasChavePositivas': palavrasChavePositivas.trim(),
        'palavrasChaveNegativas': palavrasChaveNegativas.trim().isEmpty
            ? null
            : palavrasChaveNegativas.trim(),
        'modalidadesPreferidas': modalidadesPreferidas,
        'capitalSocial': capitalSocial,
        'ticketMinimo': ticketMinimo,
        'ticketMaximo': ticketMaximo,
        'margemMinimaAlvoPercentual': margemMinimaAlvoPercentual,
        'beneficioMeEpp': beneficioMeEpp,
        'certidoesDisponiveis': certidoesDisponiveis,
      };

  factory DadosEstrategicosPerfilamento.fromJson(Map<String, dynamic> json) {
    List<String> lerLista(String k) =>
        ((json[k] as List<dynamic>?) ?? []).map((e) => '$e').toList();

    return DadosEstrategicosPerfilamento(
      atuacaoNacional: json['atuacaoNacional'] == true,
      ufsAtuacao: lerLista('ufsAtuacao'),
      esferasInteresse: lerLista('esferasInteresse'),
      cnaePrincipal: json['cnaePrincipal']?.toString() ?? '6201501',
      descricaoCnaePrincipal:
          json['descricaoCnaePrincipal']?.toString() ?? '',
      cnaesSecundarios: lerLista('cnaesSecundarios'),
      segmentosAtuacao: lerLista('segmentosAtuacao'),
      palavrasChavePositivas:
          json['palavrasChavePositivas']?.toString() ?? '',
      palavrasChaveNegativas:
          json['palavrasChaveNegativas']?.toString() ?? '',
      modalidadesPreferidas: lerLista('modalidadesPreferidas'),
      capitalSocial: (json['capitalSocial'] as num?)?.toDouble(),
      ticketMinimo: (json['ticketMinimo'] as num?)?.toDouble(),
      ticketMaximo: (json['ticketMaximo'] as num?)?.toDouble(),
      margemMinimaAlvoPercentual:
          (json['margemMinimaAlvoPercentual'] as num?)?.toDouble(),
      beneficioMeEpp: json['beneficioMeEpp'] != false,
      certidoesDisponiveis: lerLista('certidoesDisponiveis'),
    );
  }
}

class ConsentimentoTermosLgpd {
  final bool aceiteTermosUsoCondicoes;
  final bool aceitePoliticaPrivacidadeLgpd;
  final bool aceitePerfilamentoLicitacoes;
  final bool aceiteComunicacoesAlertas;
  final String nomeAssinanteEletronico;
  final String versaoTermo;
  final String textoIntegralAssinado;
  final DateTime? dataHoraAceiteUtc;

  const ConsentimentoTermosLgpd({
    required this.aceiteTermosUsoCondicoes,
    required this.aceitePoliticaPrivacidadeLgpd,
    required this.aceitePerfilamentoLicitacoes,
    this.aceiteComunicacoesAlertas = true,
    required this.nomeAssinanteEletronico,
    this.versaoTermo = TermoUsoPrivacidadeOficial.versaoAtual,
    this.textoIntegralAssinado = TermoUsoPrivacidadeOficial.textoIntegral,
    this.dataHoraAceiteUtc,
  });

  Map<String, dynamic> toJson() => {
        'aceiteTermosUsoCondicoes': aceiteTermosUsoCondicoes,
        'aceitePoliticaPrivacidadeLgpd': aceitePoliticaPrivacidadeLgpd,
        'aceitePerfilamentoLicitacoes': aceitePerfilamentoLicitacoes,
        'aceiteComunicacoesAlertas': aceiteComunicacoesAlertas,
        'nomeAssinanteEletronico': nomeAssinanteEletronico.trim(),
        'versaoTermo': versaoTermo,
        'textoIntegralAssinado': textoIntegralAssinado,
        'dataHoraAceiteUtc':
            (dataHoraAceiteUtc ?? DateTime.now().toUtc()).toIso8601String(),
      };
}

class PerfilEmpresaCofre {
  final String? cofreUuid;
  final bool onboardingConcluido;
  final DateTime? dataAtualizacao;
  final DadosIdentificacaoEmpresa identificacao;
  final DadosResponsavelLegal responsavel;
  final DadosEstrategicosPerfilamento perfilamento;
  final ConsentimentoTermosLgpd consentimentoLgpd;

  const PerfilEmpresaCofre({
    this.cofreUuid,
    this.onboardingConcluido = true,
    this.dataAtualizacao,
    required this.identificacao,
    required this.responsavel,
    required this.perfilamento,
    required this.consentimentoLgpd,
  });

  Map<String, dynamic> toOnboardingRequestJson() => {
        'identificacao': identificacao.toJson(),
        'responsavel': responsavel.toJson(),
        'perfilamento': perfilamento.toJson(),
        'consentimentoLgpd': consentimentoLgpd.toJson(),
      };

  /// Converte os critérios não-sensíveis para o mapa consumido por `ServicoRecomendacao`.
  Map<String, dynamic> paraMapaPerfilRecomendacao() {
    String faixa = 'QUALQUER';
    final min = perfilamento.ticketMinimo;
    final max = perfilamento.ticketMaximo;
    if (min != null && min >= 500000) {
      faixa = 'ACIMA_500K';
    } else if (min != null && min >= 100000) {
      faixa = 'ACIMA_100K';
    } else if (max != null && max <= 100000) {
      faixa = 'ATE_100K';
    }

    final termosCombinados = [
      perfilamento.palavrasChavePositivas,
      ...perfilamento.segmentosAtuacao,
    ].where((s) => s.trim().isNotEmpty).join(', ');

    return {
      'ufs': perfilamento.atuacaoNacional
          ? todasUfsBrasil
          : perfilamento.ufsAtuacao,
      'palavrasChave': termosCombinados,
      'palavrasNegativas': perfilamento.palavrasChaveNegativas,
      'faixaValor': faixa,
      'modalidades': perfilamento.modalidadesPreferidas,
      'esferas': perfilamento.esferasInteresse,
      'cnaes': [
        perfilamento.cnaePrincipal,
        ...perfilamento.cnaesSecundarios,
      ].where((e) => e.trim().isNotEmpty).toSet().toList(),
      'porte': identificacao.porte,
      'valorMinimo': perfilamento.ticketMinimo,
      'valorMaximo': perfilamento.ticketMaximo,
      'atuacaoNacional': perfilamento.atuacaoNacional,
      'beneficioMeEpp': perfilamento.beneficioMeEpp,
    };
  }
}

class EventoAuditoriaCofre {
  final int id;
  final String operacao;
  final String detalhe;
  final DateTime dataOcorrencia;

  const EventoAuditoriaCofre({
    required this.id,
    required this.operacao,
    required this.detalhe,
    required this.dataOcorrencia,
  });

  factory EventoAuditoriaCofre.fromJson(Map<String, dynamic> json) {
    return EventoAuditoriaCofre(
      id: (json['id'] as num?)?.toInt() ?? 0,
      operacao: json['operacao']?.toString() ?? '',
      detalhe: json['detalhe']?.toString() ?? '',
      dataOcorrencia:
          DateTime.tryParse(json['dataOcorrencia']?.toString() ?? '') ??
              DateTime.now(),
    );
  }
}

/// Gerador de empresas fictícias com CPF/CNPJ matematicamente válidos para testes do TCC.
class GeradorEmpresaFicticia {
  const GeradorEmpresaFicticia._();

  static PerfilEmpresaCofre gerar({
    int indicePreset = 0,
    String? nomeUsuarioAtual,
    String? emailUsuarioAtual,
  }) {
    final semente = DateTime.now().millisecondsSinceEpoch % 899 + 100;
    final idx = indicePreset % 3;

    if (idx == 1) {
      final cnpj = ValidadorDocumentosBrasil.gerarCnpjValido('34781${semente}0001');
      final cpf = ValidadorDocumentosBrasil.gerarCpfValido('418920$semente');
      final respNome = (nomeUsuarioAtual != null && nomeUsuarioAtual.trim().isNotEmpty)
          ? nomeUsuarioAtual.trim()
          : 'Ricardo Almeida Prado';
      return PerfilEmpresaCofre(
        identificacao: DadosIdentificacaoEmpresa(
          razaoSocial: 'Atlântica Engenharia e Infraestrutura Urbana LTDA',
          nomeFantasia: 'Atlântica Engenharia',
          cnpj: ValidadorDocumentosBrasil.formatarCnpj(cnpj),
          inscricaoEstadual: '633.492.810.114',
          inscricaoMunicipal: '98241-0',
          porte: 'MEDIO',
          regimeTributario: 'Lucro Presumido',
          anoFundacao: 2016,
          cep: '11060-001',
          logradouro: 'Av. Ana Costa',
          numero: '482',
          complemento: 'Conjunto 91',
          bairro: 'Gonzaga',
          municipioSede: 'Santos',
          ufSede: 'SP',
        ),
        responsavel: DadosResponsavelLegal(
          nomeCompleto: respNome,
          cpf: ValidadorDocumentosBrasil.formatarCpf(cpf),
          cargo: 'Diretor Técnico e Responsável Legal',
          emailCorporativo: (emailUsuarioAtual != null && emailUsuarioAtual.contains('@'))
              ? emailUsuarioAtual
              : 'licitacoes@atlanticaeng.com.br',
          telefoneWhatsapp: '(13) 99741-8820',
        ),
        perfilamento: const DadosEstrategicosPerfilamento(
          atuacaoNacional: false,
          ufsAtuacao: ['SP', 'RJ', 'MG', 'PR'],
          esferasInteresse: ['ESTADUAL', 'MUNICIPAL'],
          cnaePrincipal: '4120400',
          descricaoCnaePrincipal:
              'Construção de edifícios e obras de engenharia civil',
          cnaesSecundarios: ['4321500'],
          segmentosAtuacao: ['Engenharia & Obras', 'Elétrica & Energia'],
          palavrasChavePositivas:
              'Reforma, Obra Civil, Manutenção Predial, Iluminação LED, Pavimentação',
          palavrasChaveNegativas: 'Medicamento, Merenda, Software, Vigilância',
          modalidadesPreferidas: ['Concorrência', 'Pregão', 'Dispensa'],
          capitalSocial: 1800000,
          ticketMinimo: 80000,
          ticketMaximo: 4500000,
          margemMinimaAlvoPercentual: 14.5,
          beneficioMeEpp: false,
          certidoesDisponiveis: [
            'SICAF Regularizado',
            'CND Tributos Federais e Dívida Ativa (PGFN)',
            'CRF Regularidade do FGTS (Caixa)',
            'CNDT Certidão Negativa de Débitos Trabalhistas',
            'Balanço Patrimonial Registrado',
            'Atestado(s) de Capacidade Técnica',
          ],
        ),
        consentimentoLgpd: ConsentimentoTermosLgpd(
          aceiteTermosUsoCondicoes: false,
          aceitePoliticaPrivacidadeLgpd: false,
          aceitePerfilamentoLicitacoes: false,
          aceiteComunicacoesAlertas: true,
          nomeAssinanteEletronico: respNome,
        ),
      );
    }

    if (idx == 2) {
      final cnpj = ValidadorDocumentosBrasil.gerarCnpjValido('51209${semente}0001');
      final cpf = ValidadorDocumentosBrasil.gerarCpfValido('287614$semente');
      final respNome = (nomeUsuarioAtual != null && nomeUsuarioAtual.trim().isNotEmpty)
          ? nomeUsuarioAtual.trim()
          : 'Dra. Helena Vasconcelos';
      return PerfilEmpresaCofre(
        identificacao: DadosIdentificacaoEmpresa(
          razaoSocial: 'BioVida Suprimentos Médicos e Laboratoriais LTDA',
          nomeFantasia: 'BioVida Saúde',
          cnpj: ValidadorDocumentosBrasil.formatarCnpj(cnpj),
          inscricaoEstadual: '148.920.331.119',
          inscricaoMunicipal: '44120-7',
          porte: 'ME',
          regimeTributario: 'Simples Nacional',
          anoFundacao: 2021,
          cep: '04038-001',
          logradouro: 'Rua Borges Lagoa',
          numero: '1080',
          complemento: 'Sala 42',
          bairro: 'Vila Clementino',
          municipioSede: 'São Paulo',
          ufSede: 'SP',
        ),
        responsavel: DadosResponsavelLegal(
          nomeCompleto: respNome,
          cpf: ValidadorDocumentosBrasil.formatarCpf(cpf),
          cargo: 'Sócia-Administradora',
          emailCorporativo: (emailUsuarioAtual != null && emailUsuarioAtual.contains('@'))
              ? emailUsuarioAtual
              : 'comercial@biovidasaude.com.br',
          telefoneWhatsapp: '(11) 99124-5503',
        ),
        perfilamento: const DadosEstrategicosPerfilamento(
          atuacaoNacional: false,
          ufsAtuacao: ['SP', 'MG', 'SC', 'RS', 'DF'],
          esferasInteresse: ['FEDERAL', 'ESTADUAL', 'MUNICIPAL'],
          cnaePrincipal: '4664800',
          descricaoCnaePrincipal:
              'Comércio atacadista de máquinas, aparelhos e equipamentos hospitalares',
          cnaesSecundarios: [],
          segmentosAtuacao: ['Saúde & Hospitalar'],
          palavrasChavePositivas:
              'Hospitalar, Equipamento Médico, Laboratório, Ambulatorial, Insumos, Saúde',
          palavrasChaveNegativas: 'Obra Civil, Pavimentação, Limpeza Predial',
          modalidadesPreferidas: ['Pregão', 'Dispensa'],
          capitalSocial: 320000,
          ticketMinimo: 5000,
          ticketMaximo: 400000,
          margemMinimaAlvoPercentual: 18.0,
          beneficioMeEpp: true,
          certidoesDisponiveis: [
            'SICAF Regularizado',
            'CND Tributos Federais e Dívida Ativa (PGFN)',
            'CRF Regularidade do FGTS (Caixa)',
            'CNDT Certidão Negativa de Débitos Trabalhistas',
            'CND Estadual e Municipal',
          ],
        ),
        consentimentoLgpd: ConsentimentoTermosLgpd(
          aceiteTermosUsoCondicoes: false,
          aceitePoliticaPrivacidadeLgpd: false,
          aceitePerfilamentoLicitacoes: false,
          aceiteComunicacoesAlertas: true,
          nomeAssinanteEletronico: respNome,
        ),
      );
    }

    // Preset 0 (Padrão): TI & Sistemas Governamentais (EPP)
    final cnpj = ValidadorDocumentosBrasil.gerarCnpjValido('27643${semente}0001');
    final cpf = ValidadorDocumentosBrasil.gerarCpfValido('359412$semente');
    final respNome = (nomeUsuarioAtual != null && nomeUsuarioAtual.trim().isNotEmpty)
        ? nomeUsuarioAtual.trim()
        : 'Marina Duarte Silveira';

    return PerfilEmpresaCofre(
      identificacao: DadosIdentificacaoEmpresa(
        razaoSocial: 'Aurora Tecnologia e Sistemas Governamentais LTDA',
        nomeFantasia: 'Aurora Tech Gov',
        cnpj: ValidadorDocumentosBrasil.formatarCnpj(cnpj),
        inscricaoEstadual: 'Isento',
        inscricaoMunicipal: '77510-3',
        porte: 'EPP',
        regimeTributario: 'Simples Nacional',
        anoFundacao: 2019,
        cep: '11015-200',
        logradouro: 'Av. Conselheiro Nébias',
        numero: '754',
        complemento: 'Sala 1204',
        bairro: 'Boqueirão',
        municipioSede: 'Santos',
        ufSede: 'SP',
      ),
      responsavel: DadosResponsavelLegal(
        nomeCompleto: respNome,
        cpf: ValidadorDocumentosBrasil.formatarCpf(cpf),
        cargo: 'Sócia-Administradora',
        emailCorporativo: (emailUsuarioAtual != null && emailUsuarioAtual.contains('@'))
            ? emailUsuarioAtual
            : 'licitacoes@auroratechgov.com.br',
        telefoneWhatsapp: '(13) 99618-4410',
      ),
      perfilamento: const DadosEstrategicosPerfilamento(
        atuacaoNacional: true,
        ufsAtuacao: ['SP', 'DF', 'RJ', 'MG', 'PR', 'SC', 'RS'],
        esferasInteresse: ['FEDERAL', 'ESTADUAL', 'MUNICIPAL'],
        cnaePrincipal: '6201501',
        descricaoCnaePrincipal:
            'Desenvolvimento de programas de computador sob encomenda',
        cnaesSecundarios: ['6204000', '4751201'],
        segmentosAtuacao: [
          'Tecnologia da Informação',
          'TI & Cibersegurança',
        ],
        palavrasChavePositivas:
            'Software, Sistema, Cloud, Tecnologia da Informação, Suporte Técnico, Licenciamento, Informática',
        palavrasChaveNegativas:
            'Obra Civil, Merenda Escolar, Medicamento, Pavimentação',
        modalidadesPreferidas: ['Pregão', 'Dispensa', 'Concorrência'],
        capitalSocial: 650000,
        ticketMinimo: 15000,
        ticketMaximo: 1200000,
        margemMinimaAlvoPercentual: 20.0,
        beneficioMeEpp: true,
        certidoesDisponiveis: [
          'SICAF Regularizado',
          'CND Tributos Federais e Dívida Ativa (PGFN)',
          'CRF Regularidade do FGTS (Caixa)',
          'CNDT Certidão Negativa de Débitos Trabalhistas',
          'CND Estadual e Municipal',
          'Atestado(s) de Capacidade Técnica',
        ],
      ),
      consentimentoLgpd: ConsentimentoTermosLgpd(
        aceiteTermosUsoCondicoes: false,
        aceitePoliticaPrivacidadeLgpd: false,
        aceitePerfilamentoLicitacoes: false,
        aceiteComunicacoesAlertas: true,
        nomeAssinanteEletronico: respNome,
      ),
    );
  }
}
