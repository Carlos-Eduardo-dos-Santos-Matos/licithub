import 'package:flutter/material.dart';
import '../configuracoes/tema_app.dart';
import '../util/format_edital.dart';

/// Padrão unificado de modal (`AppDialog`) para o LicitHub:
/// - Título sempre acompanhado de ícone
/// - Dividers sutis entre cabeçalho, conteúdo e ações
/// - Adaptação automática aos modos claro e escuro.
class AppDialog extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget content;
  final List<Widget> actions;
  final double maxWidth;
  final Color? iconColor;

  const AppDialog({
    super.key,
    required this.icon,
    required this.title,
    required this.content,
    required this.actions,
    this.maxWidth = 520,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = CoresPainel.of(context);
    final hc = acessibilidadeApp.altoContraste;

    return AlertDialog(
      backgroundColor: c.superficie,
      surfaceTintColor: Colors.transparent,
      shadowColor: hc ? Colors.transparent : null,
      elevation: hc ? 0 : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: c.borda, width: hc ? 2 : 1),
      ),
      titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 14),
      contentPadding: EdgeInsets.zero,
      actionsPadding: const EdgeInsets.fromLTRB(24, 14, 24, 18),
      title: Row(
        children: [
          Icon(icon, size: 22, color: iconColor ?? c.destaque),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: c.texto,
              ),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: SizedBox(
          width: maxWidth,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Divider(height: 1, color: c.borda),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: content,
                ),
              ),
              Divider(height: 1, color: c.borda),
            ],
          ),
        ),
      ),
      actions: actions,
    );
  }
}

/// Seção padronizada dentro de um `AppDialog`.
class DialogSection extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;

  const DialogSection({
    super.key,
    required this.title,
    this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final c = CoresPainel.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: c.texto,
          ),
        ),
        if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            subtitle!,
            style: TextStyle(fontSize: 12.2, color: c.textoSecundario),
          ),
        ],
        const SizedBox(height: 10),
        child,
      ],
    );
  }
}

/// Campo monetário pt-BR padronizado (`R$ 100.000,00`).
class CurrencyField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final ValueChanged<String>? onChanged;

  const CurrencyField({
    super.key,
    required this.controller,
    required this.label,
    this.hint = '0,00',
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [MoedaPtBrInputFormatter()],
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixText: 'R\$ ',
        border: const OutlineInputBorder(),
        isDense: true,
      ),
    );
  }
}

/// Switch padronizado no estilo MUI para todos os modais.
class SwitchPadrao extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const SwitchPadrao({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final c = CoresPainel.of(context);
    final hc = acessibilidadeApp.altoContraste;
    return Switch(
      value: value,
      onChanged: onChanged,
      activeThumbColor: hc ? const Color(0xFF000000) : Colors.white,
      activeTrackColor: c.destaque,
      inactiveThumbColor: hc ? Colors.white : c.textoSutil,
      inactiveTrackColor: hc ? const Color(0xFF000000) : c.borda,
      trackOutlineColor:
          hc ? const WidgetStatePropertyAll(Color(0xFFFFFF00)) : null,
      trackOutlineWidth: hc ? const WidgetStatePropertyAll(2) : null,
    );
  }
}
