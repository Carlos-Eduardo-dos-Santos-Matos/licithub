import 'package:flutter/material.dart';
import '../configuracoes/tema_app.dart';

/// Cabeçalho padrão das telas internas do painel.
/// Usa `Theme.of(context).textTheme` para manter fonte, tamanho, peso e cor
/// idênticos em toda a aplicação (modos claro e escuro).
class PageHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? badge;
  final List<Widget> actions;

  const PageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.badge,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = CoresPainel.of(context);
    final isCompact = MediaQuery.of(context).size.width < 760;

    final baseTitleStyle = theme.textTheme.headlineMedium;
    final titleStyle = isCompact
        ? baseTitleStyle?.copyWith(fontSize: 22)
        : baseTitleStyle;
    final subtitleStyle = theme.textTheme.bodyMedium?.copyWith(
      fontSize: 13.5,
      color: c.textoSecundario,
    );

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 12,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: titleStyle),
                if (badge != null) ...[
                  const SizedBox(width: 10),
                  badge!,
                ],
              ],
            ),
            const SizedBox(height: 4),
            Text(subtitle, style: subtitleStyle),
          ],
        ),
        if (actions.isNotEmpty)
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: actions,
          ),
      ],
    );
  }
}
