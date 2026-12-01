import 'package:flutter/material.dart';
import '../configuracoes/tema_app.dart';

/// Marca oficial padronizada do LicitHub ("LicitHub" + subtítulo "LICITAÇÕES").
/// Aplica compensação óptica de peso tipográfico quando renderizada em cor clara
/// sobre fundo escuro (evitando o efeito de irradiação/engrossamento do branco no escuro),
/// mantendo exatamente a mesma espessura visual, tamanho e proporção da versão escura.
class LogoLicitHub extends StatelessWidget {
  static const double tamanhoTituloPadrao = 26.0;
  static const double tamanhoSubtituloPadrao = 9.5;

  final Color primaryColor;
  final Color subtitleColor;

  const LogoLicitHub({
    super.key,
    required this.primaryColor,
    required this.subtitleColor,
  });

  @override
  Widget build(BuildContext context) {
    final bool textoClaro = primaryColor.computeLuminance() > 0.5;
    final bool subtituloClaro = subtitleColor.computeLuminance() > 0.5;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'LicitHub',
          style: TextStyle(
            fontFamily: TemaApp.fonteSemSerifa,
            fontFamilyFallback: TemaApp.fallbackSemSerifa,
            fontSize: tamanhoTituloPadrao,
            fontWeight: textoClaro ? FontWeight.w500 : FontWeight.w600,
            color: primaryColor,
            height: 1.05,
            letterSpacing: textoClaro ? -0.06 : -0.3,
          ),
        ),
        const SizedBox(height: 3),
        Padding(
          padding: const EdgeInsets.only(left: 1.0),
          child: Text(
            'LICITAÇÕES',
            style: TextStyle(
              fontFamily: TemaApp.fonteSemSerifa,
              fontFamilyFallback: TemaApp.fallbackSemSerifa,
              fontSize: tamanhoSubtituloPadrao,
              fontWeight: subtituloClaro ? FontWeight.w300 : FontWeight.w400,
              color: subtitleColor,
              letterSpacing: subtituloClaro ? 3.55 : 3.4,
              height: 1.1,
            ),
          ),
        ),
      ],
    );
  }
}
