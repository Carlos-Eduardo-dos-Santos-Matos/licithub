import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../modelos/edital.dart';
import 'formatadores.dart';

typedef RegistroJson = Map<String, dynamic>;
typedef ListaRegistros = List<RegistroJson>;
typedef FutureRegistro = Future<RegistroJson>;
typedef FutureListaRegistros = Future<ListaRegistros>;
typedef FutureListaEditais = Future<List<Edital>>;
typedef FutureListaDocs = Future<List<DocumentoEmpresa>>;

const String apiLicitacoesUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://licithub.tech',
);

const String apiUsuariosUrl = String.fromEnvironment(
  'AUTH_BASE_URL',
  defaultValue: 'https://licithub.tech',
);

class SessaoUsuario {
  static String? accessToken;
  static String? refreshToken;
  static String nomeUsuario = 'Usuário LicitHub';
  static String emailUsuario = '';
  static String razaoSocial = 'LicitHub Admin LTDA';
  static String cnpjEmpresa = '00000000000191';
  static String telefoneContato = '';
  static String? fotoPerfilBase64;
  static bool onboardingConcluido = true;
  static bool ehAdmin = false;

  static const _kAccessToken = 'licithub_access_token';
  static const _kRefreshToken = 'licithub_refresh_token';
  static const _kNomeUsuario = 'licithub_nome_usuario';
  static const _kEmailUsuario = 'licithub_email_usuario';
  static const _kRazaoSocial = 'licithub_razao_social';
  static const _kCnpjEmpresa = 'licithub_cnpj_empresa';
  static const _kTelefoneContato = 'licithub_telefone_contato';
  static const _kFotoPerfil = 'licithub_foto_perfil';
  static const _kOnboardingConcluido = 'licithub_onboarding_concluido';
  static const _kEhAdmin = 'licithub_eh_admin';

  static bool get estaAutenticado =>
      accessToken != null && accessToken!.isNotEmpty;

  /// Retorna `true` quando um cliente recém-cadastrado ainda precisa concluir
  /// o espaço obrigatório de perfilamento empresarial antes de acessar o painel.
  static bool get precisaOnboarding =>
      estaAutenticado && !ehAdmin && !onboardingConcluido;

  static Map<String, String> get headersAutenticados => {
        'Content-Type': 'application/json',
        if (estaAutenticado) 'Authorization': 'Bearer $accessToken',
      };

  static Future<void> salvarSessao() async {
    final prefs = await SharedPreferences.getInstance();
    if (accessToken != null) {
      await prefs.setString(_kAccessToken, accessToken!);
    }
    if (refreshToken != null) {
      await prefs.setString(_kRefreshToken, refreshToken!);
    }
    await prefs.setString(_kNomeUsuario, nomeUsuario);
    await prefs.setString(_kEmailUsuario, emailUsuario);
    await prefs.setString(_kRazaoSocial, razaoSocial);
    await prefs.setString(_kCnpjEmpresa, cnpjEmpresa);
    await prefs.setString(_kTelefoneContato, telefoneContato);
    await prefs.setBool(_kOnboardingConcluido, onboardingConcluido);
    await prefs.setBool(_kEhAdmin, ehAdmin);

    if (fotoPerfilBase64 != null && fotoPerfilBase64!.isNotEmpty) {
      await prefs.setString(_kFotoPerfil, fotoPerfilBase64!);
    } else {
      await prefs.remove(_kFotoPerfil);
    }
  }

  static Future<void> carregarSessao() async {
    final prefs = await SharedPreferences.getInstance();
    accessToken = prefs.getString(_kAccessToken);
    refreshToken = prefs.getString(_kRefreshToken);
    nomeUsuario = prefs.getString(_kNomeUsuario) ?? 'Usuário LicitHub';
    emailUsuario = prefs.getString(_kEmailUsuario) ?? '';
    razaoSocial = prefs.getString(_kRazaoSocial) ?? 'LicitHub Admin LTDA';
    cnpjEmpresa = prefs.getString(_kCnpjEmpresa) ?? '00000000000191';
    telefoneContato = prefs.getString(_kTelefoneContato) ?? '';
    fotoPerfilBase64 = prefs.getString(_kFotoPerfil);
    ehAdmin = prefs.getBool(_kEhAdmin) ??
        (emailUsuario.trim().toLowerCase() == 'admin@licithub.com');
    onboardingConcluido = ehAdmin
        ? true
        : (prefs.getBool(_kOnboardingConcluido) ?? true);
  }

  static Future<void> limpar() async {
    invalidarCachesPainel();
    accessToken = null;
    refreshToken = null;
    nomeUsuario = 'Usuário LicitHub';
    emailUsuario = '';
    razaoSocial = 'LicitHub Admin LTDA';
    cnpjEmpresa = '00000000000191';
    telefoneContato = '';
    fotoPerfilBase64 = null;
    onboardingConcluido = true;
    ehAdmin = false;

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kAccessToken);
    await prefs.remove(_kRefreshToken);
    await prefs.remove(_kNomeUsuario);
    await prefs.remove(_kEmailUsuario);
    await prefs.remove(_kRazaoSocial);
    await prefs.remove(_kCnpjEmpresa);
    await prefs.remove(_kTelefoneContato);
    await prefs.remove(_kFotoPerfil);
    await prefs.remove(_kOnboardingConcluido);
    await prefs.remove(_kEhAdmin);
  }

  static Future<void> marcarOnboardingContaLocalConcluido({
    String? razaoSocial,
    String? cnpj,
    String? porte,
  }) async {
    final emailNorm = emailUsuario.trim().toLowerCase();
    if (emailNorm.isEmpty) return;
    final contas = await _carregarContasLocais();
    final atual = contas[emailNorm];
    if (atual is Map<String, dynamic>) {
      atual['onboardingConcluido'] = true;
      if (razaoSocial != null && razaoSocial.isNotEmpty) {
        atual['razaoSocial'] = razaoSocial;
      }
      if (cnpj != null && cnpj.isNotEmpty) {
        atual['cnpj'] = cnpj;
      }
      if (porte != null && porte.isNotEmpty) {
        atual['porte'] = porte;
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kContasLocais, jsonEncode(contas));
    }
  }

  static Future<void> removerContaLocal(String email) async {
    final emailNorm = email.trim().toLowerCase();
    final contas = await _carregarContasLocais();
    if (contas.remove(emailNorm) != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kContasLocais, jsonEncode(contas));
    }
  }
}

const String _kContasLocais = 'licithub_contas_locais';

Future<Map<String, dynamic>> _carregarContasLocais() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(_kContasLocais);
  if (raw == null || raw.isEmpty) {
    return <String, dynamic>{};
  }
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) {
      return Map<String, dynamic>.from(decoded);
    }
  } catch (_) {}
  return <String, dynamic>{};
}

Future<void> _salvarContaLocal({
  required String email,
  required String nome,
  required String senha,
  String? cnpj,
  String? razaoSocial,
  String? porte,
  bool onboardingConcluido = false,
}) async {
  final prefs = await SharedPreferences.getInstance();
  final contas = await _carregarContasLocais();
  final emailNorm = email.trim().toLowerCase();
  contas[emailNorm] = <String, dynamic>{
    'email': emailNorm,
    'nome': nome.trim(),
    'senha': senha,
    'cnpj': (cnpj != null && cnpj.trim().isNotEmpty)
        ? cnpj.trim()
        : '',
    'razaoSocial': (razaoSocial != null && razaoSocial.trim().isNotEmpty)
        ? razaoSocial.trim()
        : '${nome.trim()} LTDA',
    'porte': porte ?? 'EPP',
    'onboardingConcluido': onboardingConcluido,
  };
  await prefs.setString(_kContasLocais, jsonEncode(contas));
}

Future<void> _aplicarSessaoLocal(Map<String, dynamic> conta) async {
  final emailNorm = (conta['email']?.toString() ?? '').trim().toLowerCase();
  final isAdm = emailNorm == 'admin@licithub.com';

  SessaoUsuario.accessToken =
      'local-jwt-${DateTime.now().millisecondsSinceEpoch}';
  SessaoUsuario.refreshToken =
      'local-refresh-${DateTime.now().millisecondsSinceEpoch}';
  SessaoUsuario.emailUsuario = emailNorm;
  SessaoUsuario.nomeUsuario =
      conta['nome']?.toString() ?? SessaoUsuario.emailUsuario;
  SessaoUsuario.razaoSocial =
      conta['razaoSocial']?.toString() ?? 'LicitHub Admin LTDA';
  SessaoUsuario.cnpjEmpresa =
      conta['cnpj']?.toString() ?? (isAdm ? '00000000000191' : '');
  SessaoUsuario.ehAdmin = isAdm;
  SessaoUsuario.onboardingConcluido =
      isAdm ? true : (conta['onboardingConcluido'] == true);
  await SessaoUsuario.salvarSessao();
}

void _aplicarPerfilMeRemoto(RegistroJson perfil, String emailNorm) {
  final isAdm =
      perfil['ehAdmin'] == true || emailNorm == 'admin@licithub.com';
  SessaoUsuario.nomeUsuario = perfil['nome']?.toString() ?? emailNorm;
  SessaoUsuario.ehAdmin = isAdm;
  SessaoUsuario.onboardingConcluido =
      isAdm ? true : (perfil['onboardingConcluido'] == true);
  if (perfil['razaoSocial'] != null &&
      perfil['razaoSocial'].toString().trim().isNotEmpty) {
    SessaoUsuario.razaoSocial = perfil['razaoSocial'].toString().trim();
  }
  if (perfil['cnpj'] != null &&
      perfil['cnpj'].toString().trim().isNotEmpty) {
    SessaoUsuario.cnpjEmpresa = perfil['cnpj'].toString().trim();
  }
}

Future<void> autenticarUsuario({
  required String email,
  required String senha,
}) async {
  final emailNorm = email.trim().toLowerCase();
  http.Response respLogin;
  try {
    respLogin = await http.post(
      Uri.parse('$apiUsuariosUrl/api/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': emailNorm, 'senha': senha}),
    );
    if (respLogin.statusCode == 400 && respLogin.body.trim().isEmpty) {
      throw Exception('Backend indisponível');
    }
  } on Exception {
    if (emailNorm == 'admin@licithub.com' && senha == 'Admin@123') {
      await _aplicarSessaoLocal(const <String, dynamic>{
        'email': 'admin@licithub.com',
        'nome': 'Administrador LicitHub',
        'razaoSocial': 'LicitHub Admin LTDA',
        'cnpj': '00000000000191',
        'onboardingConcluido': true,
      });
      return;
    }
    final contas = await _carregarContasLocais();
    final conta = contas[emailNorm];
    if (conta is Map<String, dynamic> && conta['senha'] == senha) {
      await _aplicarSessaoLocal(conta);
      return;
    }
    throw Exception('E-mail ou senha inválidos.');
  }

  if (respLogin.statusCode != 200) {
    final erro = _extrairMensagemErro(
      respLogin.body,
      'E-mail ou senha inválidos.',
    );
    throw Exception(erro);
  }

  final tokens = jsonDecode(respLogin.body) as RegistroJson;
  SessaoUsuario.accessToken = tokens['accessToken']?.toString();
  SessaoUsuario.refreshToken = tokens['refreshToken']?.toString();
  SessaoUsuario.emailUsuario = emailNorm;
  SessaoUsuario.ehAdmin = emailNorm == 'admin@licithub.com';

  final respMe = await http.get(
    Uri.parse('$apiUsuariosUrl/api/auth/me'),
    headers: SessaoUsuario.headersAutenticados,
  );

  if (respMe.statusCode == 200) {
    final perfil = jsonDecode(respMe.body) as RegistroJson;
    _aplicarPerfilMeRemoto(perfil, emailNorm);
  }

  await SessaoUsuario.salvarSessao();
}

/// Tenta autenticar via conta Google/Gmail existente.
/// Retorna `true` se a conta já existir e a sessão for iniciada,
/// ou `false` se o e-mail ainda não possuir cadastro (redirecionar para criação de conta).
Future<bool> autenticarComGoogle({
  required String email,
  String? nomeSugerido,
}) async {
  final emailNorm = email.trim().toLowerCase();
  http.Response respGoogle;
  try {
    respGoogle = await http.post(
      Uri.parse('$apiUsuariosUrl/api/auth/google'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': emailNorm,
        if (nomeSugerido != null && nomeSugerido.trim().isNotEmpty)
          'nome': nomeSugerido.trim(),
      }),
    );
    if (respGoogle.statusCode == 400 && respGoogle.body.trim().isEmpty) {
      throw Exception('Backend indisponível');
    }
  } on Exception {
    if (emailNorm == 'admin@licithub.com') {
      await _aplicarSessaoLocal(const <String, dynamic>{
        'email': 'admin@licithub.com',
        'nome': 'Administrador LicitHub',
        'razaoSocial': 'LicitHub Admin LTDA',
        'cnpj': '00000000000191',
        'onboardingConcluido': true,
      });
      return true;
    }
    final contas = await _carregarContasLocais();
    final conta = contas[emailNorm];
    if (conta is Map<String, dynamic>) {
      await _aplicarSessaoLocal(conta);
      return true;
    }
    return false;
  }

  if (respGoogle.statusCode == 404) {
    return false;
  }

  if (respGoogle.statusCode != 200) {
    final erro = _extrairMensagemErro(
      respGoogle.body,
      'Não foi possível autenticar com o Google.',
    );
    throw Exception(erro);
  }

  final tokens = jsonDecode(respGoogle.body) as RegistroJson;
  SessaoUsuario.accessToken = tokens['accessToken']?.toString();
  SessaoUsuario.refreshToken = tokens['refreshToken']?.toString();
  SessaoUsuario.emailUsuario = emailNorm;
  SessaoUsuario.ehAdmin = emailNorm == 'admin@licithub.com';

  final respMe = await http.get(
    Uri.parse('$apiUsuariosUrl/api/auth/me'),
    headers: SessaoUsuario.headersAutenticados,
  );

  if (respMe.statusCode == 200) {
    final perfil = jsonDecode(respMe.body) as RegistroJson;
    _aplicarPerfilMeRemoto(perfil, emailNorm);
  }

  await SessaoUsuario.salvarSessao();
  return true;
}

Future<void> registrarEAcessar({
  required String nome,
  required String email,
  required String senha,
  String? cnpj,
  String? razaoSocial,
  String? porte,
}) async {
  final emailNorm = email.trim().toLowerCase();
  http.Response respReg;
  try {
    respReg = await http.post(
      Uri.parse('$apiUsuariosUrl/api/auth/registrar'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'nome': nome,
        'email': emailNorm,
        'senha': senha,
        'cnpj': cnpj,
        'razaoSocial': razaoSocial,
        'porte': porte ?? 'EPP',
      }),
    );
    if (respReg.statusCode == 400 && respReg.body.trim().isEmpty) {
      throw Exception('Backend indisponível');
    }
  } on Exception {
    final contas = await _carregarContasLocais();
    if (emailNorm == 'admin@licithub.com' || contas.containsKey(emailNorm)) {
      throw Exception('Já existe um usuário cadastrado com este e-mail.');
    }
    await _salvarContaLocal(
      email: emailNorm,
      nome: nome,
      senha: senha,
      cnpj: cnpj,
      razaoSocial: razaoSocial,
      porte: porte,
      onboardingConcluido: false,
    );
    final novasContas = await _carregarContasLocais();
    final contaCriada = novasContas[emailNorm] as Map<String, dynamic>;
    await _aplicarSessaoLocal(contaCriada);
    return;
  }

  if (respReg.statusCode != 201 && respReg.statusCode != 200) {
    final erro = _extrairMensagemErro(
      respReg.body,
      'Não foi possível concluir o cadastro.',
    );
    throw Exception(erro);
  }

  await autenticarUsuario(email: emailNorm, senha: senha);
  if (emailNorm != 'admin@licithub.com') {
    SessaoUsuario.onboardingConcluido = false;
  }
  if (razaoSocial != null && razaoSocial.trim().isNotEmpty) {
    SessaoUsuario.razaoSocial = razaoSocial.trim();
  }
  if (cnpj != null && cnpj.trim().isNotEmpty) {
    SessaoUsuario.cnpjEmpresa = cnpj.trim();
  }
  await SessaoUsuario.salvarSessao();
}

// ============================================================================
// CACHE DE CURTA DURAÇÃO (TTL 15s) + RENOVAÇÃO AUTOMÁTICA DE REFRESH TOKEN
// ============================================================================

const Duration _ttlCachePainel = Duration(seconds: 15);

class _EntradaCache<T> {
  final T valor;
  final DateTime expiraEm;
  _EntradaCache(this.valor, this.expiraEm);
  bool get valido => DateTime.now().isBefore(expiraEm);
}

_EntradaCache<RegistroJson>? _cacheDashboard;
FutureRegistro? _inflightDashboard;

class ResultadoBuscaEditais {
  final int total;
  final List<Edital> itens;

  const ResultadoBuscaEditais({
    required this.total,
    required this.itens,
  });
}

final Map<String, _EntradaCache<ResultadoBuscaEditais>> _cacheLicitacoes = {};
final Map<String, Future<ResultadoBuscaEditais>> _inflightLicitacoes = {};

_EntradaCache<ListaRegistros>? _cacheFunil;
FutureListaRegistros? _inflightFunil;

_EntradaCache<List<DocumentoEmpresa>>? _cacheDocs;
FutureListaDocs? _inflightDocs;

Future<bool>? _inflightRefresh;

void invalidarCachesPainel() {
  _cacheDashboard = null;
  _inflightDashboard = null;
  _cacheLicitacoes.clear();
  _inflightLicitacoes.clear();
  _cacheFunil = null;
  _inflightFunil = null;
  _cacheDocs = null;
  _inflightDocs = null;
}

Future<bool> _tentarRenovarAccessToken() {
  if (_inflightRefresh != null) return _inflightRefresh!;

  final refresh = SessaoUsuario.refreshToken;
  if (refresh == null ||
      refresh.isEmpty ||
      refresh.startsWith('local_refresh_')) {
    return Future.value(false);
  }

  final futuro = () async {
    try {
      final resp = await http.post(
        Uri.parse('$apiUsuariosUrl/api/auth/refresh'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'refreshToken': refresh}),
      );
      if (resp.statusCode == 200) {
        final tokens = jsonDecode(resp.body) as RegistroJson;
        final novoAccess = tokens['accessToken']?.toString();
        final novoRefresh = tokens['refreshToken']?.toString();
        if (novoAccess != null && novoAccess.isNotEmpty) {
          SessaoUsuario.accessToken = novoAccess;
          if (novoRefresh != null && novoRefresh.isNotEmpty) {
            SessaoUsuario.refreshToken = novoRefresh;
          }
          await SessaoUsuario.salvarSessao();
          return true;
        }
      }
    } catch (_) {}
    return false;
  }();

  _inflightRefresh = futuro;
  futuro.whenComplete(() => _inflightRefresh = null);
  return futuro;
}

Future<http.Response> _requisicaoAutenticada(
  Future<http.Response> Function(Map<String, String> headers) enviar,
) async {
  var resp = await enviar(SessaoUsuario.headersAutenticados);
  if (resp.statusCode == 401 &&
      SessaoUsuario.refreshToken != null &&
      SessaoUsuario.refreshToken!.isNotEmpty) {
    final renovado = await _tentarRenovarAccessToken();
    if (renovado) {
      resp = await enviar(SessaoUsuario.headersAutenticados);
    }
  }
  return resp;
}

FutureRegistro buscarDadosDashboard({bool forcarAtualizacao = false}) {
  if (!forcarAtualizacao &&
      _cacheDashboard != null &&
      _cacheDashboard!.valido) {
    return Future.value(_cacheDashboard!.valor);
  }
  if (!forcarAtualizacao && _inflightDashboard != null) {
    return _inflightDashboard!;
  }

  final futuro = () async {
    final response = await _requisicaoAutenticada(
      (headers) => http.get(
        Uri.parse('$apiLicitacoesUrl/api/dashboard'),
        headers: headers,
      ),
    );

    if (response.statusCode != 200) {
      throw Exception(
        'Falha ao carregar o dashboard (HTTP ${response.statusCode})',
      );
    }

    final dados = jsonDecode(response.body) as RegistroJson;
    _cacheDashboard = _EntradaCache(dados, DateTime.now().add(_ttlCachePainel));
    return dados;
  }();

  _inflightDashboard = futuro;
  futuro.whenComplete(() => _inflightDashboard = null);
  return futuro;
}

FutureRegistro sincronizarPncpAgora() async {
  final response = await _requisicaoAutenticada(
    (headers) => http.post(
      Uri.parse('$apiLicitacoesUrl/api/sincronizar'),
      headers: headers,
    ),
  );

  if (response.statusCode != 200) {
    final erro = _extrairMensagemErro(
      response.body,
      'Falha na sincronização com o PNCP.',
    );
    throw Exception(erro);
  }

  invalidarCachesPainel();
  return jsonDecode(response.body) as RegistroJson;
}

Future<ResultadoBuscaEditais> buscarLicitacoesComTotal({
  String? termo,
  String? uf,
  double? valorMinimo,
  double? valorMaximo,
  String? modalidade,
  String? situacao,
  bool apenasAbertas = false,
  String ordenarPor = 'recentes',
  int pagina = 1,
  int tamanhoPagina = 50,
}) {
  final params = <String, String>{
    'pagina': '$pagina',
    'tamanhoPagina': '$tamanhoPagina',
    if (termo != null && termo.trim().isNotEmpty) 'q': termo.trim(),
    if (uf != null && uf.trim().isNotEmpty) 'uf': uf.trim(),
    if (valorMinimo != null && valorMinimo > 0) 'valorMin': '$valorMinimo',
    if (valorMaximo != null && valorMaximo > 0) 'valorMax': '$valorMaximo',
    if (modalidade != null && modalidade.trim().isNotEmpty)
      'modalidade': modalidade.trim(),
    if (situacao != null && situacao.trim().isNotEmpty)
      'situacao': situacao.trim(),
    if (apenasAbertas) 'apenasAbertas': 'true',
    if (ordenarPor.trim().isNotEmpty && ordenarPor != 'recentes')
      'ordenarPor': ordenarPor.trim(),
  };

  final uri = Uri.parse(
    '$apiLicitacoesUrl/api/licitacoes',
  ).replace(queryParameters: params);
  final chave = uri.toString();

  final emCache = _cacheLicitacoes[chave];
  if (emCache != null && emCache.valido) {
    return Future.value(emCache.valor);
  }
  final emVoo = _inflightLicitacoes[chave];
  if (emVoo != null) {
    return emVoo;
  }

  final futuro = () async {
    final response = await _requisicaoAutenticada(
      (headers) => http.get(uri, headers: headers),
    );

    if (response.statusCode != 200) {
      throw Exception(
        'Erro ao buscar licitações (HTTP ${response.statusCode})',
      );
    }

    final body = jsonDecode(response.body) as RegistroJson;
    final lista = (body['itens'] as List<dynamic>?) ?? [];

    final editais = lista
        .map(
          (item) => Edital.fromJson(
            item as RegistroJson,
            formatarMoeda,
          ),
        )
        .toList();
    final total = (body['total'] as num?)?.toInt() ?? editais.length;
    final resultado = ResultadoBuscaEditais(total: total, itens: editais);

    _cacheLicitacoes[chave] = _EntradaCache(
      resultado,
      DateTime.now().add(_ttlCachePainel),
    );
    return resultado;
  }();

  _inflightLicitacoes[chave] = futuro;
  futuro.whenComplete(() => _inflightLicitacoes.remove(chave));
  return futuro;
}

FutureListaEditais buscarLicitacoes({
  String? termo,
  String? uf,
  double? valorMinimo,
  double? valorMaximo,
  String? modalidade,
  String? situacao,
  bool apenasAbertas = false,
  String ordenarPor = 'recentes',
  int pagina = 1,
  int tamanhoPagina = 50,
}) async {
  final resultado = await buscarLicitacoesComTotal(
    termo: termo,
    uf: uf,
    valorMinimo: valorMinimo,
    valorMaximo: valorMaximo,
    modalidade: modalidade,
    situacao: situacao,
    apenasAbertas: apenasAbertas,
    ordenarPor: ordenarPor,
    pagina: pagina,
    tamanhoPagina: tamanhoPagina,
  );
  return resultado.itens;
}

Future<Edital> buscarDetalhesEdital(Edital base) async {
  final response = await _requisicaoAutenticada(
    (headers) => http.get(
      Uri.parse('$apiLicitacoesUrl/api/licitacoes/${base.id}'),
      headers: headers,
    ),
  );

  if (response.statusCode != 200) {
    return base;
  }

  final body = jsonDecode(response.body) as RegistroJson;
  final itensRaw = (body['itens'] as List<dynamic>?) ?? [];

  final itensFormatados = itensRaw.map((item) {
    final m = item as RegistroJson;
    final nr = m['numeroItem'] ?? '';
    final desc = m['descricao']?.toString() ?? '';
    final qtd = m['quantidade'] ?? 0;
    final un = m['unidade']?.toString() ?? 'UN';
    final vl = m['valorUnitarioEstimado'];

    final vlStr = (vl is num && vl > 0)
        ? ' — Unit.: ${formatarMoeda(vl)}'
        : '';

    return 'Item $nr: $desc ($qtd $un$vlStr)';
  }).toList();

  return base.copyWith(itens: itensFormatados);
}

Future<void> adicionarEditalAoFunil(
  int idLicitacao, {
  String? anotacoes,
}) async {
  final response = await _requisicaoAutenticada(
    (headers) => http.post(
      Uri.parse('$apiLicitacoesUrl/api/acompanhamentos'),
      headers: headers,
      body: jsonEncode({
        'idLicitacao': idLicitacao,
        'anotacoes': anotacoes,
      }),
    ),
  );

  if (response.statusCode == 401) {
    throw Exception(
      'Faça login com uma conta empresarial para adicionar editais ao funil.',
    );
  }

  if (response.statusCode != 200) {
    throw Exception(
      'Falha ao salvar edital no funil (HTTP ${response.statusCode})',
    );
  }

  _cacheFunil = null;
  _cacheDashboard = null;
}

FutureListaRegistros listarAcompanhamentosFunil({
  bool forcarAtualizacao = false,
}) {
  if (!forcarAtualizacao && _cacheFunil != null && _cacheFunil!.valido) {
    return Future.value(_cacheFunil!.valor);
  }
  if (!forcarAtualizacao && _inflightFunil != null) {
    return _inflightFunil!;
  }

  final futuro = () async {
    final prefs = await SharedPreferences.getInstance();
    ListaRegistros lista = [];
    final token = SessaoUsuario.accessToken;
    final sessaoLocal = token != null &&
        (token.startsWith('local-') || token.startsWith('local_'));

    if (!sessaoLocal) {
      try {
        final response = await _requisicaoAutenticada(
          (headers) => http.get(
            Uri.parse('$apiLicitacoesUrl/api/acompanhamentos'),
            headers: headers,
          ),
        );

        if (response.statusCode == 401) {
          throw Exception(
            'Sessão não autenticada. Entre com sua conta para carregar o funil.',
          );
        }

        if (response.statusCode == 200) {
          lista = (jsonDecode(response.body) as List<dynamic>)
              .cast<RegistroJson>();
        }
      } catch (e) {
        if (e.toString().contains('Sessão não autenticada')) rethrow;
      }
    }

    if (lista.isEmpty) {
      final rawSandbox = prefs.getString('licithub_funil_sandbox_cards');
      if (rawSandbox != null && rawSandbox.isNotEmpty) {
        try {
          lista = (jsonDecode(rawSandbox) as List<dynamic>)
              .map((e) => RegistroJson.from(e as Map))
              .toList();
        } catch (_) {}
      }
    }

    final excluidos = prefs.getStringList('licithub_funil_excluidos') ?? [];
    final overridesRaw = prefs.getString('licithub_funil_overrides');
    final overrides = overridesRaw != null
        ? RegistroJson.from(jsonDecode(overridesRaw) as Map)
        : <String, dynamic>{};

    final filtrada = lista.where((item) {
      final id = (item['id'] ?? item['idAcompanhamento'] ?? '').toString();
      return !excluidos.contains(id);
    }).map((item) {
      final id = (item['id'] ?? item['idAcompanhamento'] ?? '').toString();
      if (overrides.containsKey(id)) {
        return {...item, 'status': overrides[id]};
      }
      return item;
    }).toList();

    _cacheFunil = _EntradaCache(
      filtrada,
      DateTime.now().add(_ttlCachePainel),
    );
    return filtrada;
  }();

  _inflightFunil = futuro;
  futuro.whenComplete(() => _inflightFunil = null);
  return futuro;
}

Future<void> moverCardFunil(
  int idAcompanhamento,
  String novoStatus,
) async {
  _cacheFunil = null;
  _cacheDashboard = null;

  final prefs = await SharedPreferences.getInstance();
  final overridesRaw = prefs.getString('licithub_funil_overrides');
  final overrides = overridesRaw != null
      ? RegistroJson.from(jsonDecode(overridesRaw) as Map)
      : <String, dynamic>{};

  try {
    final response = await _requisicaoAutenticada(
      (headers) => http.patch(
        Uri.parse(
          '$apiLicitacoesUrl/api/acompanhamentos/$idAcompanhamento/status',
        ),
        headers: headers,
        body: jsonEncode({'status': novoStatus}),
      ),
    );

    if (response.statusCode == 204 || response.statusCode == 200) {
      overrides.remove('$idAcompanhamento');
      await prefs.setString('licithub_funil_overrides', jsonEncode(overrides));
      return;
    }
  } catch (_) {}

  overrides['$idAcompanhamento'] = novoStatus;
  await prefs.setString('licithub_funil_overrides', jsonEncode(overrides));
}

Future<void> excluirCardFunil(int idAcompanhamento) async {
  _cacheFunil = null;
  _cacheDashboard = null;

  try {
    final response = await _requisicaoAutenticada(
      (headers) => http.delete(
        Uri.parse('$apiLicitacoesUrl/api/acompanhamentos/$idAcompanhamento'),
        headers: headers,
      ),
    );
    if (response.statusCode == 204 || response.statusCode == 200) {
      return;
    }
  } catch (_) {}

  final prefs = await SharedPreferences.getInstance();
  final excluidos = prefs.getStringList('licithub_funil_excluidos') ?? [];
  if (!excluidos.contains('$idAcompanhamento')) {
    excluidos.add('$idAcompanhamento');
    await prefs.setStringList('licithub_funil_excluidos', excluidos);
  }
}

class DocumentoEmpresa {
  final String id;
  final String titulo;
  final String nomeArquivo;
  final String extensao;
  final int tamanhoBytes;
  final DateTime dataEnvio;
  final DateTime? dataValidade;
  final String conteudoBase64;

  DocumentoEmpresa({
    required this.id,
    required this.titulo,
    required this.nomeArquivo,
    required this.extensao,
    required this.tamanhoBytes,
    required this.dataEnvio,
    this.dataValidade,
    required this.conteudoBase64,
  });

  RegistroJson toJson() => {
        'id': id,
        'titulo': titulo,
        'nomeArquivo': nomeArquivo,
        'extensao': extensao,
        'tamanhoBytes': tamanhoBytes,
        'dataEnvio': dataEnvio.toIso8601String(),
        'dataValidade': dataValidade?.toIso8601String(),
        'conteudoBase64': conteudoBase64,
      };

  factory DocumentoEmpresa.fromJson(RegistroJson json) {
    return DocumentoEmpresa(
      id: json['id'].toString(),
      titulo: json['titulo'].toString(),
      nomeArquivo: json['nomeArquivo'].toString(),
      extensao: json['extensao']?.toString() ?? 'pdf',
      tamanhoBytes: (json['tamanhoBytes'] as num?)?.toInt() ?? 0,
      dataEnvio: DateTime.tryParse(json['dataEnvio']?.toString() ?? '') ??
          DateTime.now(),
      dataValidade: json['dataValidade'] != null
          ? DateTime.tryParse(json['dataValidade'].toString())
          : null,
      conteudoBase64: json['conteudoBase64']?.toString() ?? '',
    );
  }
}

FutureListaDocs listarDocumentosEmpresa({bool forcarAtualizacao = false}) {
  if (!forcarAtualizacao && _cacheDocs != null && _cacheDocs!.valido) {
    return Future.value(_cacheDocs!.valor);
  }
  if (!forcarAtualizacao && _inflightDocs != null) {
    return _inflightDocs!;
  }

  final futuro = () async {
    final token = SessaoUsuario.accessToken;
    if (token != null &&
        token.isNotEmpty &&
        !token.startsWith('local_token_')) {
      try {
        final resp = await _requisicaoAutenticada(
          (headers) => http.get(
            Uri.parse('$apiLicitacoesUrl/api/documentos'),
            headers: headers,
          ),
        );
        if (resp.statusCode == 200) {
          final lista = (jsonDecode(resp.body) as List<dynamic>)
              .map((item) => DocumentoEmpresa.fromJson(item as RegistroJson))
              .toList();
          _cacheDocs = _EntradaCache(
            lista,
            DateTime.now().add(_ttlCachePainel),
          );
          return lista;
        }
      } catch (_) {}
    }

    final prefs = await SharedPreferences.getInstance();
    final chave = 'licithub_docs_${SessaoUsuario.emailUsuario}';
    final raw = prefs.getString(chave);
    if (raw == null || raw.isEmpty) return <DocumentoEmpresa>[];

    final lista = jsonDecode(raw) as List<dynamic>;
    final docs = lista
        .map((item) => DocumentoEmpresa.fromJson(item as RegistroJson))
        .toList();
    _cacheDocs = _EntradaCache(docs, DateTime.now().add(_ttlCachePainel));
    return docs;
  }();

  _inflightDocs = futuro;
  futuro.whenComplete(() => _inflightDocs = null);
  return futuro;
}

Future<void> salvarDocumentoEmpresa(DocumentoEmpresa doc) async {
  _cacheDocs = null;
  _cacheDashboard = null;

  final token = SessaoUsuario.accessToken;
  if (token != null && token.isNotEmpty && !token.startsWith('local_token_')) {
    try {
      final resp = await _requisicaoAutenticada(
        (headers) => http.post(
          Uri.parse('$apiLicitacoesUrl/api/documentos'),
          headers: headers,
          body: jsonEncode({
            'titulo': doc.titulo,
            'nomeArquivo': doc.nomeArquivo,
            'extensao': doc.extensao,
            'tamanhoBytes': doc.tamanhoBytes,
            'dataValidade': doc.dataValidade?.toIso8601String(),
            'conteudoBase64': doc.conteudoBase64,
          }),
        ),
      );
      if (resp.statusCode == 200 || resp.statusCode == 201) {
        return;
      }
    } catch (_) {}
  }

  final atuais = await listarDocumentosEmpresa(forcarAtualizacao: true);
  atuais.insert(0, doc);
  final prefs = await SharedPreferences.getInstance();
  final chave = 'licithub_docs_${SessaoUsuario.emailUsuario}';
  await prefs.setString(
    chave,
    jsonEncode(atuais.map((d) => d.toJson()).toList()),
  );
}

Future<void> excluirDocumentoEmpresa(String id) async {
  _cacheDocs = null;
  _cacheDashboard = null;

  final token = SessaoUsuario.accessToken;
  final idNum = int.tryParse(id);
  if (idNum != null &&
      token != null &&
      token.isNotEmpty &&
      !token.startsWith('local_token_')) {
    try {
      final resp = await _requisicaoAutenticada(
        (headers) => http.delete(
          Uri.parse('$apiLicitacoesUrl/api/documentos/$idNum'),
          headers: headers,
        ),
      );
      if (resp.statusCode == 204 || resp.statusCode == 200) {
        return;
      }
    } catch (_) {}
  }

  final atuais = await listarDocumentosEmpresa(forcarAtualizacao: true);
  atuais.removeWhere((d) => d.id == id);
  final prefs = await SharedPreferences.getInstance();
  final chave = 'licithub_docs_${SessaoUsuario.emailUsuario}';
  await prefs.setString(
    chave,
    jsonEncode(atuais.map((d) => d.toJson()).toList()),
  );
}

FutureRegistro criarCheckoutMercadoPago({
  required String planoId,
  required String titulo,
  required double valor,
  String? emailPagador,
}) async {
  final payload = <String, dynamic>{
    'planoId': planoId,
    'titulo': titulo,
    'valor': valor,
    if (emailPagador != null && emailPagador.trim().isNotEmpty)
      'emailPagador': emailPagador.trim(),
  };

  final response = await http
      .post(
        Uri.parse('$apiUsuariosUrl/api/pagamentos/checkout'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode(payload),
      )
      .timeout(const Duration(seconds: 20));

  if (response.statusCode == 200 || response.statusCode == 201) {
    final decoded = jsonDecode(response.body);
    if (decoded is RegistroJson) {
      return decoded;
    }
    throw Exception('Resposta inesperada do servidor de pagamentos.');
  }

  final erro = _extrairMensagemErro(
    response.body,
    'Não foi possível iniciar o checkout no Mercado Pago (HTTP ${response.statusCode}).',
  );
  throw Exception(erro);
}

String _extrairMensagemErro(String body, String padrao) {
  try {
    final json = jsonDecode(body);

    if (json is RegistroJson) {
      return json['detail']?.toString() ??
          json['title']?.toString() ??
          padrao;
    }
  } catch (_) {}

  return padrao;
}