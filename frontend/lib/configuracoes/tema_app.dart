import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ControladorAcessibilidade extends ChangeNotifier {
  static const _kModoEscuro = 'licithub_modo_escuro';
  static const _kTemaModo = 'licithub_tema_modo';
  static const _kEscalaFonte = 'licithub_escala_fonte';
  static const _kOcultarSensiveis = 'licithub_ocultar_sensiveis';

  ThemeMode _themeMode = ThemeMode.light;
  double _escalaFonte = 1.0;
  bool _ocultarDadosSensiveis = true;

  bool get modoEscuro => _themeMode == ThemeMode.dark;
  ThemeMode get themeMode => _themeMode;
  double get escalaFonte => _escalaFonte;
  bool get ocultarDadosSensiveis => _ocultarDadosSensiveis;

  Future<void> carregarPreferencias() async {
    final prefs = await SharedPreferences.getInstance();
    final modoStr = prefs.getString(_kTemaModo);
    if (modoStr == 'dark') {
      _themeMode = ThemeMode.dark;
    } else if (modoStr == 'system') {
      _themeMode = ThemeMode.system;
    } else if (modoStr == 'light') {
      _themeMode = ThemeMode.light;
    } else {
      final escuroLegado = prefs.getBool(_kModoEscuro) ?? false;
      _themeMode = escuroLegado ? ThemeMode.dark : ThemeMode.light;
    }
    _escalaFonte = prefs.getDouble(_kEscalaFonte) ?? 1.0;
    _ocultarDadosSensiveis = prefs.getBool(_kOcultarSensiveis) ?? true;
    notifyListeners();
  }

  Future<void> definirModoTema(ThemeMode modo) async {
    _themeMode = modo;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    final valor = switch (modo) {
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
      ThemeMode.light => 'light',
    };
    await prefs.setString(_kTemaModo, valor);
    await prefs.setBool(_kModoEscuro, modo == ThemeMode.dark);
  }

  Future<void> alternarTema() async {
    await definirModoTema(
      _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark,
    );
  }

  Future<void> aumentarFonte() async {
    if (_escalaFonte >= 1.3) return;
    _escalaFonte = double.parse((_escalaFonte + 0.1).toStringAsFixed(1));
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_kEscalaFonte, _escalaFonte);
  }

  Future<void> diminuirFonte() async {
    if (_escalaFonte <= 0.9) return;
    _escalaFonte = double.parse((_escalaFonte - 0.1).toStringAsFixed(1));
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_kEscalaFonte, _escalaFonte);
  }

  Future<void> redefinirFonte() async {
    _escalaFonte = 1.0;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_kEscalaFonte, _escalaFonte);
  }

  Future<void> alternarProtecaoDados() async {
    _ocultarDadosSensiveis = !_ocultarDadosSensiveis;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kOcultarSensiveis, _ocultarDadosSensiveis);
  }

  String mascararEmail(String email) {
    if (!_ocultarDadosSensiveis || email.isEmpty) return email;
    final partes = email.split('@');
    if (partes.length != 2) return '***';
    final usuario = partes[0];
    final visivel = usuario.length <= 2 ? usuario : usuario.substring(0, 2);
    return '$visivel***@${partes[1]}';
  }

  String mascararCnpj(String cnpj) {
    final digitos = cnpj.replaceAll(RegExp(r'\D'), '');
    if (digitos.length != 14) {
      return _ocultarDadosSensiveis ? '**.***.***/****-**' : cnpj;
    }
    if (!_ocultarDadosSensiveis) {
      return '${digitos.substring(0, 2)}.${digitos.substring(2, 5)}.${digitos.substring(5, 8)}/${digitos.substring(8, 12)}-${digitos.substring(12)}';
    }
    return '${digitos.substring(0, 2)}.***.***/${digitos.substring(8, 12)}-**';
  }
}

final ControladorAcessibilidade acessibilidadeApp = ControladorAcessibilidade();

/// Paleta semântica do painel interno que se adapta ao modo claro/escuro.
class CoresPainel {
  final bool escuro;
  final Color superficie;
  final Color superficieElevada;
  final Color borda;
  final Color texto;
  final Color textoSecundario;
  final Color textoSutil;
  final Color destaque;
  final Color destaqueFundo;
  final Color sucesso;
  final Color alertaFundo;
  final Color alertaBorda;
  final Color alertaTexto;
  final Color alertaIcone;
  final Color sombra;

  const CoresPainel._({
    required this.escuro,
    required this.superficie,
    required this.superficieElevada,
    required this.borda,
    required this.texto,
    required this.textoSecundario,
    required this.textoSutil,
    required this.destaque,
    required this.destaqueFundo,
    required this.sucesso,
    required this.alertaFundo,
    required this.alertaBorda,
    required this.alertaTexto,
    required this.alertaIcone,
    required this.sombra,
  });

  static const CoresPainel claro = CoresPainel._(
    escuro: false,
    superficie: Colors.white,
    superficieElevada: Color(0xFFF8FAFC),
    borda: Color(0xFFE2E8F0),
    texto: Color(0xFF0F172A),
    textoSecundario: Color(0xFF475569),
    textoSutil: Color(0xFF94A3B8),
    destaque: Color(0xFF2563EB),
    destaqueFundo: Color(0x1A2563EB),
    sucesso: Color(0xFF059669),
    alertaFundo: Color(0xFFFEF9C3),
    alertaBorda: Color(0xFFFDE047),
    alertaTexto: Color(0xFF854D0E),
    alertaIcone: Color(0xFFCA8A04),
    sombra: Color(0x0A000000),
  );

  static const CoresPainel noturno = CoresPainel._(
    escuro: true,
    superficie: Color(0xFF131C2E),
    superficieElevada: Color(0xFF1A2540),
    borda: Color(0xFF243049),
    texto: Color(0xFFF1F5F9),
    textoSecundario: Color(0xFFA9B6CA),
    textoSutil: Color(0xFF64748B),
    destaque: Color(0xFF60A5FA),
    destaqueFundo: Color(0x263B82F6),
    sucesso: Color(0xFF34D399),
    alertaFundo: Color(0x1FF59E0B),
    alertaBorda: Color(0x59F59E0B),
    alertaTexto: Color(0xFFFCD34D),
    alertaIcone: Color(0xFFFBBF24),
    sombra: Color(0x33000000),
  );

  static CoresPainel of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? noturno : claro;
}

/// Configurações centralizadas de tema, cores e tipografia do LicitHub.
class TemaApp {
  const TemaApp._();

  // Paleta institucional oficial (GovTech / SaaS B2B)
  static const Color brancoPuro = Color(0xFFFFFFFF);
  static const Color geloClaro = Color(0xFFF8FAFC);
  static const Color geloSuave = Color(0xFFF1F5F9);
  static const Color bordaSutil = Color(0xFFE2E8F0);
  static const Color pretoProfundo = Color(0xFF0F172A);
  static const Color ardosiaTexto = Color(0xFF334155);
  static const Color azulMarinhoProfundo = Color(0xFF061B49);
  static const Color azulMarinho = Color(0xFF0A2547);
  static const Color azulRoyal = Color(0xFF004CA3);
  static const Color azulRoyalVivo = Color(0xFF2563EB);
  static const Color verdeStatusAtivo = Color(0xFF16A34A);

  static const String fonteSerifada = 'Libre Baskerville';
  static const String fonteSemSerifa = 'IBM Plex Sans';

  static const List<String> fallbackSerifada = [
    'Georgia',
    'Times New Roman',
    'serif',
  ];

  static const List<String> fallbackSemSerifa = [
    'Segoe UI',
    'Roboto',
    'sans-serif',
  ];

  static ThemeData obterTemaClaro() {
    return ThemeData(
      brightness: Brightness.light,
      fontFamily: fonteSemSerifa,
      fontFamilyFallback: fallbackSemSerifa,
      scaffoldBackgroundColor: geloClaro,
      cardColor: brancoPuro,
      dividerColor: bordaSutil,
      primaryColor: azulRoyal,
      colorScheme: const ColorScheme.light(
        primary: azulRoyal,
        secondary: azulMarinho,
        surface: brancoPuro,
        onSurface: pretoProfundo,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: brancoPuro,
        selectedColor: const Color(0xFFEFF6FF),
        checkmarkColor: azulRoyal,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        side: WidgetStateBorderSide.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const BorderSide(color: azulRoyal, width: 1.2);
          }
          return const BorderSide(color: bordaSutil, width: 1.0);
        }),
        labelStyle: const TextStyle(
          fontFamily: fonteSemSerifa,
          color: azulMarinho,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        shape: const StadiumBorder(),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontFamily: fonteSerifada,
          fontFamilyFallback: fallbackSerifada,
          fontSize: 26,
          fontWeight: FontWeight.bold,
          color: pretoProfundo,
        ),
        bodyLarge: TextStyle(
          fontFamily: fonteSemSerifa,
          color: pretoProfundo,
        ),
        bodyMedium: TextStyle(
          fontFamily: fonteSemSerifa,
          color: ardosiaTexto,
        ),
        labelLarge: TextStyle(
          fontFamily: fonteSemSerifa,
        ),
      ),
    );
  }

  static ThemeData obterTemaEscuro() {
    return ThemeData(
      brightness: Brightness.dark,
      fontFamily: fonteSemSerifa,
      fontFamilyFallback: fallbackSemSerifa,
      scaffoldBackgroundColor: const Color(0xFF0B1120),
      cardColor: const Color(0xFF131C2E),
      dividerColor: const Color(0xFF1E293B),
      primaryColor: const Color(0xFF3B82F6),
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFF3B82F6),
        secondary: Color(0xFF60A5FA),
        surface: Color(0xFF131C2E),
        onSurface: Color(0xFFF8FAFC),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: const Color(0xFF162136),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: Color(0xFF283548)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: const Color(0xFF17233B),
        selectedColor: const Color(0xFF2563EB),
        checkmarkColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        side: WidgetStateBorderSide.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const BorderSide(color: Color(0xFF60A5FA), width: 1.2);
          }
          return const BorderSide(color: Color(0xFF334155), width: 1.0);
        }),
        labelStyle: const TextStyle(
          fontFamily: fonteSemSerifa,
          color: Color(0xFFF1F5F9),
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        shape: const StadiumBorder(),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF93C5FD),
          side: const BorderSide(color: Color(0xFF334155)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: const Color(0xFF93C5FD)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: const Color(0xFF131C2E),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFF283548)),
        ),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontFamily: fonteSerifada,
          fontFamilyFallback: fallbackSerifada,
          fontSize: 26,
          fontWeight: FontWeight.bold,
          color: Color(0xFFF1F5F9),
        ),
        bodyLarge: TextStyle(
          fontFamily: fonteSemSerifa,
          color: Color(0xFFF1F5F9),
        ),
        bodyMedium: TextStyle(
          fontFamily: fonteSemSerifa,
          color: Color(0xFFCBD5E1),
        ),
        labelLarge: TextStyle(
          fontFamily: fonteSemSerifa,
        ),
      ),
    );
  }
}