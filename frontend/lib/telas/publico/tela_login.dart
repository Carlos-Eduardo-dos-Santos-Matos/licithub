import 'package:flutter/material.dart';
import '../../componentes/cnpj_input.dart';
import '../../componentes/ilustracoes/fundo_login_painter.dart';
import '../../componentes/ilustracoes/logo_google_painter.dart';
import '../../componentes/logo_licithub.dart';
import '../../configuracoes/tema_app.dart';
import '../../modelos/perfil_empresa_cofre.dart';
import '../../servicos/api_servico.dart';

typedef LoginPage = TelaLogin;

class TelaLogin extends StatefulWidget {
  final ValueChanged<String>? onLoginSuccess;
  final VoidCallback? onGoogleLogin;
  final bool modoInicialCadastro;
  final String? emailInicial;
  final String? nomeInicial;
  final String? avisoInicial;

  const TelaLogin({
    super.key,
    this.onLoginSuccess,
    this.onGoogleLogin,
    this.modoInicialCadastro = false,
    this.emailInicial,
    this.nomeInicial,
    this.avisoInicial,
  });

  @override
  State<TelaLogin> createState() => _TelaLoginState();
}

class _TelaLoginState extends State<TelaLogin>
    with SingleTickerProviderStateMixin {
  late final TextEditingController _nomeController;
  final TextEditingController _razaoSocialController = TextEditingController();
  final TextEditingController _cnpjController = TextEditingController();
  late final TextEditingController _emailController;
  final TextEditingController _senhaController = TextEditingController();

  late final AnimationController _entradaCtrl;
  late final Animation<double> _opacidadePainel;
  late final Animation<Offset> _slidePainel;
  late final Animation<double> _opacidadeForm;
  late final Animation<Offset> _slideForm;
  late final Animation<double> _escalaForm;

  late bool _modoCadastro;
  bool _carregando = false;
  String _porteSelecionado = 'EPP';
  String? _mensagemFeedback;
  String? _avisoInformativo;

  @override
  void initState() {
    super.initState();
    _modoCadastro = widget.modoInicialCadastro;
    _emailController = TextEditingController(text: widget.emailInicial ?? '');
    _nomeController = TextEditingController(text: widget.nomeInicial ?? '');
    _avisoInformativo = widget.avisoInicial;

    _entradaCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    final curvaPainel = CurvedAnimation(
      parent: _entradaCtrl,
      curve: const Interval(0.0, 0.72, curve: Curves.easeOutCubic),
    );
    _opacidadePainel = Tween<double>(begin: 0.0, end: 1.0).animate(curvaPainel);
    _slidePainel = Tween<Offset>(
      begin: const Offset(-0.04, 0),
      end: Offset.zero,
    ).animate(curvaPainel);

    final curvaForm = CurvedAnimation(
      parent: _entradaCtrl,
      curve: const Interval(0.18, 1.0, curve: Curves.easeOutCubic),
    );
    _opacidadeForm = Tween<double>(begin: 0.0, end: 1.0).animate(curvaForm);
    _slideForm = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(curvaForm);
    _escalaForm = Tween<double>(begin: 0.97, end: 1.0).animate(curvaForm);

    _entradaCtrl.forward();
  }

  @override
  void dispose() {
    _entradaCtrl.dispose();
    _nomeController.dispose();
    _razaoSocialController.dispose();
    _cnpjController.dispose();
    _emailController.dispose();
    _senhaController.dispose();
    super.dispose();
  }

  void _voltarParaHomepage() {
    Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
  }

  void _irParaCadastro({
    String? emailPreenchido,
    String? nomeSugerido,
    String? aviso,
  }) {
    final navigator = Navigator.of(context);
    final args = <String, dynamic>{
      if (emailPreenchido != null && emailPreenchido.isNotEmpty)
        'email': emailPreenchido,
      if (nomeSugerido != null && nomeSugerido.isNotEmpty)
        'nome': nomeSugerido,
      if (aviso != null && aviso.isNotEmpty) 'aviso': aviso,
    };

    try {
      navigator.pushNamed('/cadastro', arguments: args);
    } catch (_) {
      setState(() {
        _modoCadastro = true;
        if (emailPreenchido != null && emailPreenchido.isNotEmpty) {
          _emailController.text = emailPreenchido;
        }
        if (nomeSugerido != null &&
            nomeSugerido.isNotEmpty &&
            _nomeController.text.trim().isEmpty) {
          _nomeController.text = nomeSugerido;
        }
        _avisoInformativo = aviso;
        _mensagemFeedback = null;
      });
    }
  }

  void _alternarModoLoginCadastro() {
    if (_modoCadastro) {
      if (ModalRoute.of(context)?.settings.name == '/cadastro' &&
          Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
        return;
      }
      setState(() {
        _modoCadastro = false;
        _mensagemFeedback = null;
        _avisoInformativo = null;
      });
    } else {
      _irParaCadastro(
        emailPreenchido: _emailController.text.trim(),
      );
    }
  }

  String _sugerirNomePeloEmail(String email) {
    final prefixo = email.split('@').first;
    final partes = prefixo
        .split(RegExp(r'[._\-+]'))
        .where((p) => p.trim().isNotEmpty)
        .map((parte) {
      final limpa = parte.replaceAll(RegExp(r'\d+'), '');
      if (limpa.isEmpty) return '';
      return limpa[0].toUpperCase() + limpa.substring(1).toLowerCase();
    }).where((p) => p.isNotEmpty);
    final resultado = partes.join(' ').trim();
    return resultado.isEmpty ? '' : resultado;
  }

  Future<String?> _solicitarEmailGoogleDialog() {
    final emailAtual = _emailController.text.trim();
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => _DialogoLoginGoogle(
        emailInicial: emailAtual.contains('@') ? emailAtual : '',
      ),
    );
  }

  Future<void> _entrarComGoogle() async {
    if (widget.onGoogleLogin != null) {
      widget.onGoogleLogin!();
      return;
    }

    final emailEscolhido = await _solicitarEmailGoogleDialog();
    if (!mounted || emailEscolhido == null || emailEscolhido.isEmpty) {
      return;
    }

    setState(() {
      _carregando = true;
      _mensagemFeedback = null;
      _avisoInformativo = null;
    });

    try {
      final nomeSugerido = _sugerirNomePeloEmail(emailEscolhido);
      final autenticado = await autenticarComGoogle(
        email: emailEscolhido,
        nomeSugerido: nomeSugerido,
      );

      if (!mounted) return;

      if (autenticado) {
        widget.onLoginSuccess?.call(emailEscolhido);
      } else {
        _irParaCadastro(
          emailPreenchido: emailEscolhido,
          nomeSugerido: nomeSugerido,
          aviso:
              'Não encontramos uma conta vinculada a $emailEscolhido. Preencha os dados abaixo para criar seu login.',
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _mensagemFeedback = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() => _carregando = false);
      }
    }
  }

  Future<void> _submeterFormulario() async {
    final email = _emailController.text.trim();
    final senha = _senhaController.text;

    if (email.isEmpty || senha.isEmpty) {
      setState(() => _mensagemFeedback = 'Preencha seu e-mail e sua senha.');
      return;
    }
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      setState(
        () => _mensagemFeedback = 'Informe um endereço de e-mail válido.',
      );
      return;
    }
    if (senha.length < 6) {
      setState(
        () => _mensagemFeedback = 'A senha deve possuir pelo menos 6 caracteres.',
      );
      return;
    }

    if (_modoCadastro && _nomeController.text.trim().isEmpty) {
      setState(
        () => _mensagemFeedback = 'Informe seu nome completo para criar a conta.',
      );
      return;
    }

    if (_modoCadastro) {
      final erroCnpj = ValidadorDocumentosBrasil.validarCnpjComMensagem(
        _cnpjController.text,
        obrigatorio: false,
      );
      if (erroCnpj != null) {
        setState(() => _mensagemFeedback = erroCnpj);
        return;
      }
    }

    setState(() {
      _carregando = true;
      _mensagemFeedback = null;
    });

    try {
      if (_modoCadastro) {
        await registrarEAcessar(
          nome: _nomeController.text.trim(),
          email: email,
          senha: senha,
          cnpj: _cnpjController.text.trim(),
          razaoSocial: _razaoSocialController.text.trim(),
          porte: _porteSelecionado,
        );
      } else {
        await autenticarUsuario(email: email, senha: senha);
      }

      if (!mounted) return;
      widget.onLoginSuccess?.call(email);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _mensagemFeedback = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  Future<void> _entrarComoAdmin() async {
    setState(() {
      _modoCadastro = false;
      _emailController.text = 'admin@licithub.com';
      _senhaController.text = 'Admin@123';
      _mensagemFeedback = null;
      _avisoInformativo = null;
    });
    await _submeterFormulario();
  }

  Widget _buildBotaoVoltarHomepage({required bool claroSobreEscuro}) {
    final Color corIcone =
        claroSobreEscuro ? Colors.white : const Color(0xFF0F172A);
    final Color corBorda = claroSobreEscuro
        ? Colors.white.withValues(alpha: 0.28)
        : const Color(0xFFCBD5E1);
    final Color corHover = claroSobreEscuro
        ? Colors.white.withValues(alpha: 0.12)
        : const Color(0xFF0F172A).withValues(alpha: 0.06);

    return Tooltip(
      message: 'Voltar para a página inicial',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const Key('botao_voltar_homepage'),
          onTap: _voltarParaHomepage,
          borderRadius: BorderRadius.circular(999),
          hoverColor: corHover,
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: corBorda, width: 1),
            ),
            child: Icon(
              Icons.arrow_back_rounded,
              size: 18,
              color: corIcone,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F8FD),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final bool isDesktop = constraints.maxWidth >= 900;

          if (isDesktop) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 1,
                  child: FadeTransition(
                    opacity: _opacidadePainel,
                    child: SlideTransition(
                      position: _slidePainel,
                      child: _buildPainelDestaque(isDesktop: true),
                    ),
                  ),
                ),
                Expanded(
                  flex: 1,
                  child: Stack(
                    children: [
                      Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 48,
                            vertical: 40,
                          ),
                          child: FadeTransition(
                            opacity: _opacidadeForm,
                            child: SlideTransition(
                              position: _slideForm,
                              child: ScaleTransition(
                                scale: _escalaForm,
                                child: _buildAreaFormulario(),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 24,
                        right: 28,
                        child: FadeTransition(
                          opacity: _opacidadeForm,
                          child: _buildBotaoVoltarHomepage(
                            claroSobreEscuro: false,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          }

          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FadeTransition(
                  opacity: _opacidadePainel,
                  child: Stack(
                    children: [
                      _buildPainelDestaque(isDesktop: false),
                      Positioned(
                        top: 24,
                        right: 20,
                        child: _buildBotaoVoltarHomepage(
                          claroSobreEscuro: true,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 32,
                  ),
                  child: FadeTransition(
                    opacity: _opacidadeForm,
                    child: SlideTransition(
                      position: _slideForm,
                      child: ScaleTransition(
                        scale: _escalaForm,
                        child: Center(child: _buildAreaFormulario()),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildPainelDestaque({required bool isDesktop}) {
    return Container(
      constraints: BoxConstraints(
        minHeight: isDesktop ? double.infinity : 320,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: [0.0, 0.52, 1.0],
          colors: [Color(0xFF061B49), Color(0xFF00459E), Color(0xFF006EE6)],
        ),
      ),
      child: ClipRect(
        child: CustomPaint(
          painter: const FundoLoginPainter(),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isDesktop ? 56 : 28,
              vertical: isDesktop ? 44 : 32,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const LogoLicitHub(
                  primaryColor: Colors.white,
                  subtitleColor: Color(0xFFD6E6FF),
                ),
                const SizedBox(height: 36),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Todas as licitações do\npaís, em um só lugar.',
                        style: TextStyle(
                          fontFamily: TemaApp.fonteSerifada,
                          fontFamilyFallback: TemaApp.fallbackSerifada,
                          fontSize: isDesktop ? 38 : 28,
                          fontWeight: FontWeight.w500,
                          color: Colors.white,
                          height: 1.22,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Integração direta com o PNCP, acompanhamento por empresa e gestão completa das suas propostas.',
                        style: TextStyle(
                          fontSize: 15,
                          color: Color(0xFFC4DBF7),
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 36),
                const Text(
                  '© 2026 LicitHub',
                  style: TextStyle(fontSize: 12, color: Color(0xFF8FB4E5)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAreaFormulario() {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 410),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _modoCadastro ? 'Criar conta empresarial' : 'Bem-vindo de volta',
            style: const TextStyle(
              fontFamily: TemaApp.fonteSerifada,
              fontFamilyFallback: TemaApp.fallbackSerifada,
              fontSize: 30,
              fontWeight: FontWeight.w500,
              color: Color(0xFF0B1F3A),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _modoCadastro
                ? 'Cadastre seu usuário e vincule sua empresa ao LicitHub.'
                : 'Entre com suas credenciais para acessar o painel.',
            style: const TextStyle(fontSize: 14, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 22),
          if (_avisoInformativo != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: Color(0xFF004CA3),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _avisoInformativo!,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF1E3A8A),
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
          ],
          if (!_modoCadastro) ...[
            SizedBox(
              width: double.infinity,
              height: 44,
              child: OutlinedButton(
                key: const Key('botao_login_google'),
                onPressed: _carregando ? null : _entrarComGoogle,
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF1E293B),
                  side: const BorderSide(color: Color(0xFFCBD5E1), width: 1),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                  elevation: 0,
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CustomPaint(
                      size: Size(18, 18),
                      painter: LogoGooglePainter(),
                    ),
                    SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        'Continuar com Gmail',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Row(
              children: [
                Expanded(
                  child: Divider(
                    color: Color(0xFFDCE4F0),
                    thickness: 1,
                    height: 1,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14),
                  child: Text(
                    'ou',
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFF94A3B8),
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
                Expanded(
                  child: Divider(
                    color: Color(0xFFDCE4F0),
                    thickness: 1,
                    height: 1,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
          ],
          if (_modoCadastro) ...[
            _buildCampo('Nome completo *', 'Seu nome', _nomeController),
            const SizedBox(height: 14),
            _buildCampo(
              'Razão Social da Empresa',
              'Ex: Tech Solutions LTDA',
              _razaoSocialController,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'CNPJ (14 caracteres)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 6),
                      CnpjInput(
                        key: const Key('campo_cnpj_cadastro'),
                        controller: _cnpjController,
                        obrigatorio: false,
                        decoration: InputDecoration(
                          hintText: '00.000.000/0000-00',
                          hintStyle: const TextStyle(
                            fontSize: 13.5,
                            color: Color(0xFF94A3B8),
                          ),
                          filled: true,
                          fillColor: const Color(0xFFEEF3FA),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 1,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Porte',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _porteSelecionado,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: const Color(0xFFEEF3FA),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        items: const ['MEI', 'ME', 'EPP', 'MEDIO', 'GRANDE']
                            .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                            .toList(),
                        onChanged: (v) =>
                            setState(() => _porteSelecionado = v ?? 'EPP'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
          ],
          _buildCampo(
            'E-mail *',
            'voce@empresa.com.br',
            _emailController,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 14),
          _buildCampo(
            'Senha *',
            'Mínimo 6 caracteres',
            _senhaController,
            obscure: true,
            onSubmitted: (_) => _submeterFormulario(),
          ),
          if (_mensagemFeedback != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Text(
                _mensagemFeedback!,
                style: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFFDC2626),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton(
              onPressed: _carregando ? null : _submeterFormulario,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF004CA3),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              child: _carregando
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      _modoCadastro ? 'Criar conta e entrar' : 'Entrar',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
          if (!_modoCadastro) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 42,
              child: OutlinedButton.icon(
                onPressed: _carregando ? null : _entrarComoAdmin,
                icon: const Icon(Icons.admin_panel_settings_outlined, size: 18),
                label: const Text(
                  'Acesso rápido Admin (admin@licithub.com)',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF004CA3),
                  side: const BorderSide(color: Color(0xFFBFD4F2)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          Center(
            child: TextButton(
              onPressed: _carregando ? null : _alternarModoLoginCadastro,
              child: Text(
                _modoCadastro
                    ? 'Já possui conta? Fazer login'
                    : 'Não tem uma conta? Cadastre sua empresa',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF16437E),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCampo(
    String label,
    String hint,
    TextEditingController controller, {
    bool obscure = false,
    TextInputType keyboardType = TextInputType.text,
    ValueChanged<String>? onSubmitted,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFF0F172A),
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          obscureText: obscure,
          keyboardType: keyboardType,
          onSubmitted: onSubmitted,
          style: const TextStyle(
            fontSize: 14,
            color: Color(0xFF0F172A),
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
              fontSize: 13.5,
              color: Color(0xFF64748B),
            ),
            filled: true,
            fillColor: const Color(0xFFEEF3FA),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 13,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: const BorderSide(color: Color(0xFFD6E0EE)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: const BorderSide(
                color: Color(0xFF004CA3),
                width: 1.4,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DialogoLoginGoogle extends StatefulWidget {
  final String emailInicial;

  const _DialogoLoginGoogle({required this.emailInicial});

  @override
  State<_DialogoLoginGoogle> createState() => _DialogoLoginGoogleState();
}

class _DialogoLoginGoogleState extends State<_DialogoLoginGoogle> {
  late final TextEditingController _ctrlDialog;
  String? _erroDialog;

  @override
  void initState() {
    super.initState();
    _ctrlDialog = TextEditingController(text: widget.emailInicial);
  }

  @override
  void dispose() {
    _ctrlDialog.dispose();
    super.dispose();
  }

  void _confirmar() {
    final digitado = _ctrlDialog.text.trim().toLowerCase();
    if (digitado.isEmpty) {
      setState(() {
        _erroDialog = 'Informe seu endereço Gmail para continuar.';
      });
      return;
    }
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(digitado)) {
      setState(() {
        _erroDialog = 'Informe um endereço de e-mail válido.';
      });
      return;
    }
    Navigator.of(context).pop(digitado);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const CustomPaint(
                    size: Size(22, 22),
                    painter: LogoGooglePainter(),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Entrar com o Google',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(null),
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: Color(0xFF64748B),
                    ),
                    tooltip: 'Fechar',
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Informe seu Gmail para acessar sua conta LicitHub. Se ainda não tiver cadastro, levaremos você para criar sua conta.',
                style: TextStyle(
                  fontSize: 13.5,
                  color: Color(0xFF64748B),
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Conta Gmail',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _ctrlDialog,
                autofocus: true,
                keyboardType: TextInputType.emailAddress,
                onSubmitted: (_) => _confirmar(),
                style: const TextStyle(
                  fontSize: 14,
                  color: Color(0xFF0F172A),
                ),
                decoration: InputDecoration(
                  hintText: 'seuemail@gmail.com',
                  hintStyle: const TextStyle(
                    fontSize: 13.5,
                    color: Color(0xFF94A3B8),
                  ),
                  errorText: _erroDialog,
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(
                      color: Color(0xFFD6E0EE),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(
                      color: Color(0xFF004CA3),
                      width: 1.4,
                    ),
                  ),
                  errorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(
                      color: Color(0xFFDC2626),
                    ),
                  ),
                  focusedErrorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(
                      color: Color(0xFFDC2626),
                      width: 1.4,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(null),
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF64748B),
                    ),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _confirmar,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF004CA3),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      'Continuar',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
