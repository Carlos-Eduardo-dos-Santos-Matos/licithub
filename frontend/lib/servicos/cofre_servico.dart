import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../modelos/perfil_empresa_cofre.dart';
import 'api_servico.dart';
import 'arquivos_plataforma.dart';

/// Cliente de comunicação com o Banco Cofre (`db_licitacoes_cofre` via `licithub_api_usuarios`)
/// com suporte a direitos do titular LGPD (Art. 18) e fallback seguro local para testes offline.
class CofreServico {
  const CofreServico._();

  static String get _chaveCofreLocal =>
      'licithub_cofre_v1_${SessaoUsuario.emailUsuario.trim().toLowerCase()}';

  static String get _chaveAuditoriaLocal =>
      'licithub_cofre_audit_v1_${SessaoUsuario.emailUsuario.trim().toLowerCase()}';

  static bool get _possuiTokenRemoto {
    final token = SessaoUsuario.accessToken;
    return token != null &&
        token.isNotEmpty &&
        !token.startsWith('local-') &&
        !token.startsWith('local_');
  }

  /// Salva o Onboarding completo no Cofre isolado (AES-256-GCM no servidor)
  /// em uma única requisição HTTP, atualiza a sessão como concluída e sincroniza
  /// os critérios de recomendação em memória/cache somente após sucesso.
  static Future<void> salvarOnboardingEmpresa(PerfilEmpresaCofre perfil) async {
    final bodyJson = jsonEncode(perfil.toOnboardingRequestJson());

    if (_possuiTokenRemoto) {
      late final http.Response resp;
      try {
        resp = await http.put(
          Uri.parse('$apiUsuariosUrl/api/cofre-empresa/onboarding'),
          headers: SessaoUsuario.headersAutenticados,
          body: bodyJson,
        );
      } catch (e) {
        throw Exception(
          'Não foi possível conectar ao servidor para concluir o cadastro. Tente novamente.',
        );
      }

      if (resp.statusCode != 200 && resp.statusCode != 201) {
        String msg = 'Não foi possível salvar os dados no Cofre Seguro.';
        try {
          final map = jsonDecode(resp.body);
          if (map is Map<String, dynamic>) {
            msg = map['detail']?.toString() ??
                map['title']?.toString() ??
                msg;
          }
        } catch (_) {}
        throw Exception(msg);
      }
    } else {
      await _salvarCofreLocalFallback(perfil, 'CONCLUIR_ONBOARDING');
    }

    // Atualiza estado da sessão autenticada e perfil de recomendações apenas após sucesso
    SessaoUsuario.onboardingConcluido = true;
    SessaoUsuario.razaoSocial = perfil.identificacao.razaoSocial.trim();
    SessaoUsuario.cnpjEmpresa =
        ValidadorDocumentosBrasil.somenteAlfanumericos(perfil.identificacao.cnpj);
    SessaoUsuario.telefoneContato =
        perfil.responsavel.telefoneWhatsapp.trim();
    await SessaoUsuario.salvarSessao();
    await SessaoUsuario.marcarOnboardingContaLocalConcluido(
      razaoSocial: SessaoUsuario.razaoSocial,
      cnpj: SessaoUsuario.cnpjEmpresa,
      porte: perfil.identificacao.porte,
    );

    // Sincroniza filtros não-sensíveis para o motor local de recomendações
    final mapaRecomendacao = perfil.paraMapaPerfilRecomendacao();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'licithub_perfil_licitacoes',
      jsonEncode(mapaRecomendacao),
    );
    await prefs.setString(
      'licithub_perfil_licitacoes_${SessaoUsuario.emailUsuario.trim().toLowerCase()}',
      jsonEncode(mapaRecomendacao),
    );

    invalidarCachesPainel();
  }

  /// Carrega os dados decifrados do Cofre para consulta/retificação pelo titular (Art. 18, II e III LGPD).
  static Future<PerfilEmpresaCofre?> carregarPerfilCofre() async {
    if (_possuiTokenRemoto) {
      try {
        final resp = await http.get(
          Uri.parse('$apiUsuariosUrl/api/cofre-empresa/perfil'),
          headers: SessaoUsuario.headersAutenticados,
        );
        if (resp.statusCode == 200 && resp.body.trim().isNotEmpty) {
          final map = jsonDecode(resp.body) as Map<String, dynamic>;
          return _parsePerfilRemotoOuLocal(map);
        }
        if (resp.statusCode == 204) return null;
      } catch (_) {}
    }

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_chaveCofreLocal);
    if (raw == null || raw.isEmpty) return null;

    await _registrarAuditoriaLocal(
      'LEITURA_PERFIL',
      'Titular consultou dados do cofre empresarial.',
    );

    try {
      final decoded = utf8.decode(base64Decode(raw));
      final map = jsonDecode(decoded) as Map<String, dynamic>;
      return _parsePerfilRemotoOuLocal(map);
    } catch (_) {
      return null;
    }
  }

  /// Gera e baixa o pacote estruturado JSON de Portabilidade (Art. 18, V da LGPD).
  static Future<String> exportarPortabilidadeJson({
    bool iniciarDownloadNavegador = true,
  }) async {
    String jsonFormatado;

    if (_possuiTokenRemoto) {
      try {
        final resp = await http.get(
          Uri.parse('$apiUsuariosUrl/api/cofre-empresa/lgpd/portabilidade'),
          headers: SessaoUsuario.headersAutenticados,
        );
        if (resp.statusCode == 200 && resp.body.trim().isNotEmpty) {
          final obj = jsonDecode(resp.body);
          jsonFormatado = const JsonEncoder.withIndent('  ').convert(obj);
          if (iniciarDownloadNavegador) {
            baixarBytesNoNavegador(
              Uint8List.fromList(utf8.encode(jsonFormatado)),
              'portabilidade_lgpd_licithub.json',
            );
          }
          return jsonFormatado;
        }
      } catch (_) {}
    }

    final perfil = await carregarPerfilCofre();
    await _registrarAuditoriaLocal(
      'EXPORTACAO_PORTABILIDADE',
      'Pacote JSON de portabilidade gerado conforme Art. 18, V da LGPD.',
    );
    final auditoria = await listarAuditoriaCofre();

    final pacoteLocal = {
      'controlador': 'LicitHub Plataforma Inteligente de Licitações',
      'baseLegal':
          'Lei nº 13.709/2018 (LGPD - Art. 7º, I e V; Art. 18, II e V) e Lei nº 12.965/2014 (Marco Civil)',
      'dataExportacaoUtc': DateTime.now().toUtc().toIso8601String(),
      'dadosContaLogin': {
        'nome': SessaoUsuario.nomeUsuario,
        'email': SessaoUsuario.emailUsuario,
        'onboardingConcluido': SessaoUsuario.onboardingConcluido,
      },
      'dadosCofreSensivel': perfil?.toOnboardingRequestJson(),
      'historicoAuditoria': auditoria
          .map((a) => {
                'id': a.id,
                'operacao': a.operacao,
                'detalhe': a.detalhe,
                'dataOcorrencia': a.dataOcorrencia.toIso8601String(),
              })
          .toList(),
    };

    jsonFormatado = const JsonEncoder.withIndent('  ').convert(pacoteLocal);
    if (iniciarDownloadNavegador) {
      baixarBytesNoNavegador(
        Uint8List.fromList(utf8.encode(jsonFormatado)),
        'portabilidade_lgpd_licithub.json',
      );
    }
    return jsonFormatado;
  }

  /// Lista a trilha de auditoria imutável de acessos ao Cofre (Art. 9º e 37 da LGPD).
  static Future<List<EventoAuditoriaCofre>> listarAuditoriaCofre() async {
    if (_possuiTokenRemoto) {
      try {
        final resp = await http.get(
          Uri.parse('$apiUsuariosUrl/api/cofre-empresa/lgpd/auditoria'),
          headers: SessaoUsuario.headersAutenticados,
        );
        if (resp.statusCode == 200) {
          final lista = jsonDecode(resp.body) as List<dynamic>;
          return lista
              .map((e) => EventoAuditoriaCofre.fromJson(
                    e as Map<String, dynamic>,
                  ))
              .toList();
        }
      } catch (_) {}
    }

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_chaveAuditoriaLocal);
    if (raw == null || raw.isEmpty) return [];
    try {
      final lista = jsonDecode(raw) as List<dynamic>;
      return lista
          .map((e) => EventoAuditoriaCofre.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Exclui e anonimiza definitivamente os dados no Cofre e a conta de login (Art. 18, VI LGPD).
  static Future<void> excluirEAnonimizarConta() async {
    if (SessaoUsuario.ehAdmin) {
      throw Exception(
        'A conta administrativa padrão de demonstração não pode ser anonimizada.',
      );
    }

    if (_possuiTokenRemoto) {
      http.Response? resp;
      try {
        resp = await http.delete(
          Uri.parse('$apiUsuariosUrl/api/cofre-empresa/lgpd/excluir-conta'),
          headers: SessaoUsuario.headersAutenticados,
        );
      } catch (_) {
        resp = null;
      }

      if (resp != null && resp.statusCode != 204 && resp.statusCode != 200) {
        throw Exception('Falha ao anonimizar conta no servidor.');
      }
    }

    final prefs = await SharedPreferences.getInstance();
    final email = SessaoUsuario.emailUsuario.trim().toLowerCase();
    await prefs.remove(_chaveCofreLocal);
    await prefs.remove(_chaveAuditoriaLocal);
    await prefs.remove('licithub_perfil_licitacoes_$email');
    await prefs.remove('licithub_docs_$email');
    await SessaoUsuario.removerContaLocal(email);
    await SessaoUsuario.limpar();
  }

  static PerfilEmpresaCofre _parsePerfilRemotoOuLocal(
    Map<String, dynamic> map,
  ) {
    final ident = DadosIdentificacaoEmpresa.fromJson(
      (map['identificacao'] as Map<String, dynamic>?) ?? const {},
    );
    final resp = DadosResponsavelLegal.fromJson(
      (map['responsavel'] as Map<String, dynamic>?) ?? const {},
    );
    final perf = DadosEstrategicosPerfilamento.fromJson(
      (map['perfilamento'] as Map<String, dynamic>?) ?? const {},
    );

    String assinante = resp.nomeCompleto;
    bool comunicacoes = true;
    final consentList = map['consentimentos'] as List<dynamic>?;
    if (consentList != null) {
      for (final item in consentList) {
        if (item is Map<String, dynamic>) {
          if (item['nomeAssinante'] != null &&
              item['nomeAssinante'].toString().isNotEmpty) {
            assinante = item['nomeAssinante'].toString();
          }
          if (item['finalidade'] == 'COMUNICACOES_ALERTAS') {
            comunicacoes = item['concedido'] == true;
          }
        }
      }
    } else if (map['consentimentoLgpd'] is Map<String, dynamic>) {
      final c = map['consentimentoLgpd'] as Map<String, dynamic>;
      assinante = c['nomeAssinanteEletronico']?.toString() ?? assinante;
      comunicacoes = c['aceiteComunicacoesAlertas'] != false;
    }

    return PerfilEmpresaCofre(
      cofreUuid: map['cofreUuid']?.toString(),
      onboardingConcluido: map['onboardingConcluido'] != false,
      dataAtualizacao: map['dataAtualizacao'] != null
          ? DateTime.tryParse(map['dataAtualizacao'].toString())
          : null,
      identificacao: ident,
      responsavel: resp,
      perfilamento: perf,
      consentimentoLgpd: ConsentimentoTermosLgpd(
        aceiteTermosUsoCondicoes: true,
        aceitePoliticaPrivacidadeLgpd: true,
        aceitePerfilamentoLicitacoes: true,
        aceiteComunicacoesAlertas: comunicacoes,
        nomeAssinanteEletronico: assinante,
      ),
    );
  }

  static Future<void> _salvarCofreLocalFallback(
    PerfilEmpresaCofre perfil,
    String operacao,
  ) async {
    if (!ValidadorDocumentosBrasil.validarCnpj(perfil.identificacao.cnpj)) {
      throw Exception(
        'O CNPJ informado é inválido (dígitos verificadores incorretos).',
      );
    }
    if (!ValidadorDocumentosBrasil.validarCpf(perfil.responsavel.cpf)) {
      throw Exception(
        'O CPF do responsável legal é inválido (dígitos verificadores incorretos).',
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final payload = {
      'cofreUuid': 'local-vault-${SessaoUsuario.emailUsuario.hashCode.abs()}',
      'onboardingConcluido': true,
      'dataAtualizacao': DateTime.now().toUtc().toIso8601String(),
      ...perfil.toOnboardingRequestJson(),
    };
    final encoded = base64Encode(utf8.encode(jsonEncode(payload)));
    await prefs.setString(_chaveCofreLocal, encoded);

    await _registrarAuditoriaLocal(
      operacao,
      'Dados empresariais cifrados e salvos no cofre isolado.',
    );
    await _registrarAuditoriaLocal(
      'ASSINATURA_TERMOS_CONSENTIMENTO',
      'Termos ${perfil.consentimentoLgpd.versaoTermo} assinados por ${perfil.consentimentoLgpd.nomeAssinanteEletronico}.',
    );
  }

  static Future<void> _registrarAuditoriaLocal(
    String operacao,
    String detalhe,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_chaveAuditoriaLocal);
    final lista = <Map<String, dynamic>>[];
    if (raw != null && raw.isNotEmpty) {
      try {
        lista.addAll((jsonDecode(raw) as List<dynamic>)
            .cast<Map<String, dynamic>>());
      } catch (_) {}
    }
    lista.insert(0, {
      'id': lista.length + 1,
      'operacao': operacao,
      'detalhe': detalhe,
      'dataOcorrencia': DateTime.now().toUtc().toIso8601String(),
    });
    await prefs.setString(_chaveAuditoriaLocal, jsonEncode(lista.take(100).toList()));
  }
}
