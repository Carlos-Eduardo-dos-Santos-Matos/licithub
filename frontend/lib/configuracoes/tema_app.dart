import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ControladorAcessibilidade extends ChangeNotifier {
  static const _kModoEscuro = 'licithub_modo_escuro';
  static const _kTemaModo = 'licithub_tema_modo';
  static const _kEscalaFonte = 'licithub_escala_fonte';
  static const _kOcultarSensiveis = 'licithub_ocultar_sensiveis';
  static const _kAltoContraste = 'licithub_alto_contraste';

  ThemeMode _themeMode = ThemeMode.light;
  double _escalaFonte = 1.0;
  bool _ocultarDadosSensiveis = true;
  bool _altoContraste = false;

  bool get modoEscuro => _themeMode == ThemeMode.dark;
  ThemeMode get themeMode => _themeMode;
  double get escalaFonte => _escalaFonte;
  bool get ocultarDadosSensiveis => _ocultarDadosSensiveis;
  bool get altoContraste => _altoContraste;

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
    _altoContraste = prefs.getBool(_kAltoContraste) ?? false;
    notifyListeners();
  }

  Future<void> definirAltoContraste(bool ativo) async {
    if (_altoContraste == ativo) return;
    _altoContraste = ativo;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAltoContraste, _altoContraste);
  }

  Future<void> alternarAltoContraste() async {
    await definirAltoContraste(!_altoContraste);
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

  static const CoresPainel altoContraste = CoresPainel._(
    escuro: true,
    superficie: Color(0xFF000000),
    superficieElevada: Color(0xFF000000),
    borda: Color(0xFFFFFF00),
    texto: Color(0xFFFFFFFF),
    textoSecundario: Color(0xFFFFFFFF),
    textoSutil: Color(0xFFFFFF00),
    destaque: Color(0xFFFFFF00),
    destaqueFundo: Color(0xFF000000),
    sucesso: Color(0xFFFFFF00),
    alertaFundo: Color(0xFF000000),
    alertaBorda: Color(0xFFFFFF00),
    alertaTexto: Color(0xFFFFFF00),
    alertaIcone: Color(0xFFFFFF00),
    sombra: Colors.transparent,
  );

  static CoresPainel of(BuildContext context) {
    if (acessibilidadeApp.altoContraste) return altoContraste;
    return Theme.of(context).brightness == Brightness.dark ? noturno : claro;
  }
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
      focusColor: azulRoyalVivo.withValues(alpha: 0.22),
      colorScheme: const ColorScheme.light(
        primary: azulRoyal,
        secondary: azulMarinho,
        surface: brancoPuro,
        onSurface: pretoProfundo,
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return const BorderSide(color: azulRoyalVivo, width: 2);
            }
            return BorderSide.none;
          }),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return const BorderSide(color: pretoProfundo, width: 2);
            }
            return BorderSide.none;
          }),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return const BorderSide(color: azulRoyalVivo, width: 2);
            }
            return null;
          }),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return const BorderSide(color: azulRoyalVivo, width: 2);
            }
            return BorderSide.none;
          }),
        ),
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
        ).copyWith(
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return const BorderSide(color: Color(0xFF93C5FD), width: 2);
            }
            return const BorderSide(color: Color(0xFF334155));
          }),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: const Color(0xFF93C5FD))
            .copyWith(
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return const BorderSide(color: Color(0xFF93C5FD), width: 2);
            }
            return BorderSide.none;
          }),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return const BorderSide(color: Color(0xFF93C5FD), width: 2);
            }
            return BorderSide.none;
          }),
        ),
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

  /// Tema opcional de Alto Contraste (WCAG 2.1 AAA / eMAG — razão 21:1):
  /// fundo e superfícies em preto puro (#000000), textos em branco puro (#FFFFFF),
  /// bordas de 2px, foco e destaques em amarelo puro (#FFFF00), sem sombras ou transparências.
  static ThemeData obterTemaAltoContraste() {
    const preto = Color(0xFF000000);
    const branco = Color(0xFFFFFFFF);
    const amarelo = Color(0xFFFFFF00);

    return ThemeData(
      brightness: Brightness.dark,
      fontFamily: fonteSemSerifa,
      fontFamilyFallback: fallbackSemSerifa,
      scaffoldBackgroundColor: preto,
      canvasColor: preto,
      cardColor: preto,
      dividerColor: amarelo,
      primaryColor: amarelo,
      shadowColor: Colors.transparent,
      focusColor: amarelo,
      hoverColor: preto,
      splashColor: preto,
      highlightColor: preto,
      colorScheme: const ColorScheme.dark(
        primary: amarelo,
        onPrimary: preto,
        secondary: amarelo,
        onSecondary: preto,
        surface: preto,
        onSurface: branco,
        outline: amarelo,
      ),
      dividerTheme: const DividerThemeData(
        color: amarelo,
        thickness: 2,
      ),
      iconTheme: const IconThemeData(color: amarelo),
      cardTheme: CardThemeData(
        color: preto,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: amarelo, width: 2),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: preto,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: amarelo, width: 2),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: preto,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: amarelo, width: 2),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: preto,
        labelStyle: const TextStyle(color: branco, fontWeight: FontWeight.w600),
        hintStyle: const TextStyle(color: branco),
        prefixIconColor: amarelo,
        suffixIconColor: amarelo,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: amarelo, width: 2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: amarelo, width: 2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: amarelo, width: 3),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: preto,
        selectedColor: amarelo,
        checkmarkColor: preto,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        side: const BorderSide(color: amarelo, width: 2),
        labelStyle: const TextStyle(
          fontFamily: fonteSemSerifa,
          color: branco,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
        secondaryLabelStyle: const TextStyle(
          fontFamily: fonteSemSerifa,
          color: preto,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
        shape: const StadiumBorder(),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: const WidgetStatePropertyAll(amarelo),
          foregroundColor: const WidgetStatePropertyAll(preto),
          elevation: const WidgetStatePropertyAll(0),
          shadowColor: const WidgetStatePropertyAll(Colors.transparent),
          minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return const BorderSide(color: branco, width: 3);
            }
            return const BorderSide(color: amarelo, width: 2);
          }),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(
              fontFamily: fonteSemSerifa,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: const WidgetStatePropertyAll(preto),
          foregroundColor: const WidgetStatePropertyAll(amarelo),
          elevation: const WidgetStatePropertyAll(0),
          minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return const BorderSide(color: branco, width: 3);
            }
            return const BorderSide(color: amarelo, width: 2);
          }),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: const WidgetStatePropertyAll(amarelo),
          minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return const BorderSide(color: amarelo, width: 2);
            }
            return BorderSide.none;
          }),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          foregroundColor: const WidgetStatePropertyAll(amarelo),
          minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return const BorderSide(color: amarelo, width: 2);
            }
            return BorderSide.none;
          }),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected) ? preto : branco;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected) ? amarelo : preto;
        }),
        trackOutlineColor: const WidgetStatePropertyAll(amarelo),
        trackOutlineWidth: const WidgetStatePropertyAll(2),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.selected) ? amarelo : preto;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.selected) ? preto : branco;
          }),
          side: const WidgetStatePropertyAll(
            BorderSide(color: amarelo, width: 2),
          ),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: preto,
        contentTextStyle: TextStyle(
          fontFamily: fonteSemSerifa,
          color: amarelo,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(
          side: BorderSide(color: amarelo, width: 2),
        ),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontFamily: fonteSerifada,
          fontFamilyFallback: fallbackSerifada,
          fontSize: 26,
          fontWeight: FontWeight.bold,
          color: branco,
        ),
        bodyLarge: TextStyle(
          fontFamily: fonteSemSerifa,
          color: branco,
        ),
        bodyMedium: TextStyle(
          fontFamily: fonteSemSerifa,
          color: branco,
        ),
        labelLarge: TextStyle(
          fontFamily: fonteSemSerifa,
          color: branco,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}