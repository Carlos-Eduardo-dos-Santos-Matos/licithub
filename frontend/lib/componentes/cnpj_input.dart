import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../modelos/perfil_empresa_cofre.dart';

/// Formatter para CNPJ numérico ou alfanumérico (vigente desde jul/2026):
/// - Posições 1..12: aceita A-Z e 0-9 (convertido para maiúsculas)
/// - Posições 13..14 (DVs): aceita apenas 0-9
/// - Máscara automática: `00.000.000/0000-00`
/// - Normaliza texto colado com ou sem pontuação.
class CnpjInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final cursorBruto = newValue.selection.extentOffset.clamp(
      0,
      newValue.text.length,
    );

    // Conta quantos caracteres válidos existem antes do cursor no texto digitado/colado
    final prefixoBruto = newValue.text.substring(0, cursorBruto);
    final qtdValidosAntesCursor =
        ValidadorDocumentosBrasil.normalizarCnpjParcial(prefixoBruto).length;

    final formatado =
        ValidadorDocumentosBrasil.formatarCnpjParcial(newValue.text);

    // Mapeia a posição do cursor para o texto já mascarado
    var novoCursor = 0;
    var contados = 0;
    while (novoCursor < formatado.length && contados < qtdValidosAntesCursor) {
      final ch = formatado[novoCursor];
      if (ch != '.' && ch != '/' && ch != '-') {
        contados++;
      }
      novoCursor++;
    }

    return TextEditingValue(
      text: formatado,
      selection: TextSelection.collapsed(offset: novoCursor),
    );
  }
}

/// Componente único reutilizável para entrada, máscara e validação de CNPJ
/// (numérico e alfanumérico com algoritmo módulo 11 ASCII − 48).
class CnpjInput extends StatelessWidget {
  final TextEditingController? controller;
  final String? valorInicial;
  final ValueChanged<String>? onChanged;
  final String label;
  final String hint;
  final bool obrigatorio;
  final bool habilitado;
  final InputDecoration? decoration;
  final AutovalidateMode autovalidateMode;

  const CnpjInput({
    super.key,
    this.controller,
    this.valorInicial,
    this.onChanged,
    this.label = 'CNPJ *',
    this.hint = '00.000.000/0000-00',
    this.obrigatorio = true,
    this.habilitado = true,
    this.decoration,
    this.autovalidateMode = AutovalidateMode.onUserInteraction,
  });

  @override
  Widget build(BuildContext context) {
    final inicialFormatado = controller == null && valorInicial != null
        ? ValidadorDocumentosBrasil.formatarCnpjParcial(valorInicial!)
        : null;

    return TextFormField(
      controller: controller,
      initialValue: inicialFormatado,
      enabled: habilitado,
      keyboardType: TextInputType.text,
      textCapitalization: TextCapitalization.characters,
      autovalidateMode: autovalidateMode,
      inputFormatters: [CnpjInputFormatter()],
      onChanged: onChanged,
      validator: (v) => ValidadorDocumentosBrasil.validarCnpjComMensagem(
        v,
        obrigatorio: obrigatorio,
      ),
      decoration: decoration ??
          InputDecoration(
            labelText: label,
            hintText: hint,
            border: const OutlineInputBorder(),
            isDense: true,
          ),
    );
  }
}
