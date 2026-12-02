import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const Set<String> _preposicoesPtBr = {
  'de',
  'da',
  'do',
  'das',
  'dos',
  'e',
  'em',
  'para',
  'por',
  'com',
  'a',
  'o',
  'as',
  'os',
  'na',
  'no',
  'nas',
  'nos',
  'à',
  'ao',
  'aos',
  'às',
};

const Set<String> _siglasConhecidas = {
  'AC', 'AL', 'AP', 'AM', 'BA', 'CE', 'DF', 'ES', 'GO',
  'MA', 'MT', 'MS', 'MG', 'PA', 'PB', 'PR', 'PE', 'PI',
  'RJ', 'RN', 'RS', 'RO', 'RR', 'SC', 'SP', 'SE', 'TO',
  'TI', 'SRP', 'PNCP', 'LGPD', 'API', 'ERP', 'CRM', 'ME', 'EPP',
  'LTDA', 'SA', 'S/A', 'EIRELI', 'CNPJ', 'CPF', 'SICAF', 'UF', 'UFS',
  'UFRB', 'USP', 'UNESP', 'UNICAMP', 'UFRJ', 'UFMG', 'UFBA', 'UFSC',
  'UFRGS', 'UFPR', 'UFPE', 'UFC', 'UFG', 'UFES', 'UNB', 'IFSP', 'IFBA',
  'INSS', 'SUS', 'MEC', 'MGI', 'MCTI', 'IBAMA', 'FUNAI', 'DNIT', 'PRF',
  'PF', 'PM', 'SEFAZ', 'SEGES', 'TCU', 'CGU', 'MPF', 'TRF', 'TRT',
  'TCE', 'TJ', 'LED', 'UPS', 'USB', 'HDMI', 'SSD', 'CPU', 'RAM',
  'PDF', 'CFTV', 'IP', 'VOIP', 'VPN', 'WIFI', 'WI-FI', '4G', '5G',
  'SESC', 'SENAI', 'SENAC', 'SESI', 'BNDES', 'CNPQ', 'CAPES',
};

/// Normaliza a modalidade/título vindo do PNCP (ex.: `"Pregão - Eletrônico"` -> `"Pregão Eletrônico"`).
String formatarModalidadeEdital(String titulo) {
  return titulo.replaceAllMapped(
    RegExp(
      r'(Preg[ãa]o|Concorr[êe]ncia|Dispensa|Inexigibilidade|Di[áa]logo)\s*-\s*(Eletr[ôo]nic[oa]|Presencial)',
      caseSensitive: false,
    ),
    (m) => '${m.group(1)} ${m.group(2)}',
  );
}

bool _ehSigla(String tokenLimpo) {
  if (tokenLimpo.isEmpty) return false;
  final upper = tokenLimpo.toUpperCase();
  if (_siglasConhecidas.contains(upper)) return true;
  if (upper.length >= 2 &&
      upper.length <= 5 &&
      RegExp(r'^[A-Z]+$').hasMatch(upper) &&
      !RegExp(r'[AEIOUÁÉÍÓÚÂÊÔÃÕ]').hasMatch(upper)) {
    return true;
  }
  return false;
}

/// Converte nome do órgão para Title Case pt-BR, preservando siglas em maiúsculas
/// e preposições em minúsculas.
String formatarOrgaoPtBr(String orgao) {
  final texto = orgao.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (texto.isEmpty) return texto;

  final tokens = texto.split(' ');
  final resultado = <String>[];

  for (var i = 0; i < tokens.length; i++) {
    final token = tokens[i];
    if (token == '-' || token == '•' || token == '/') {
      resultado.add(token);
      continue;
    }

    final match = RegExp(r'^([^A-Za-zÀ-ÖØ-öø-ÿ0-9]*)(.*?)([^A-Za-zÀ-ÖØ-öø-ÿ0-9]*)$')
        .firstMatch(token);
    if (match == null) {
      resultado.add(token);
      continue;
    }

    final prefixo = match.group(1) ?? '';
    final miolo = match.group(2) ?? '';
    final sufixo = match.group(3) ?? '';

    if (miolo.isEmpty) {
      resultado.add(token);
      continue;
    }

    final lower = miolo.toLowerCase();
    final upper = miolo.toUpperCase();

    if (_ehSigla(miolo)) {
      resultado.add('$prefixo$upper$sufixo');
    } else if (i > 0 && _preposicoesPtBr.contains(lower)) {
      resultado.add('$prefixo$lower$sufixo');
    } else {
      final cap = lower[0].toUpperCase() + lower.substring(1);
      resultado.add('$prefixo$cap$sufixo');
    }
  }

  return resultado.join(' ');
}

/// Converte o objeto do edital para sentence case, mantendo siglas em maiúsculas.
String formatarObjetoPtBr(String objeto) {
  final texto = objeto.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (texto.isEmpty) return texto;

  final tokens = texto.split(' ');
  final resultado = <String>[];
  var inicioSentenca = true;

  for (final token in tokens) {
    final match = RegExp(r'^([^A-Za-zÀ-ÖØ-öø-ÿ0-9]*)(.*?)([^A-Za-zÀ-ÖØ-öø-ÿ0-9]*)$')
        .firstMatch(token);
    if (match == null) {
      resultado.add(token);
      continue;
    }

    final prefixo = match.group(1) ?? '';
    final miolo = match.group(2) ?? '';
    final sufixo = match.group(3) ?? '';

    if (miolo.isEmpty) {
      resultado.add(token);
      if (token.endsWith('.') || token.endsWith('!') || token.endsWith('?')) {
        inicioSentenca = true;
      }
      continue;
    }

    final lower = miolo.toLowerCase();
    final upper = miolo.toUpperCase();

    String formatado;
    if (_ehSigla(miolo)) {
      formatado = upper;
    } else if (inicioSentenca) {
      formatado = lower[0].toUpperCase() + lower.substring(1);
    } else {
      formatado = lower;
    }

    resultado.add('$prefixo$formatado$sufixo');
    inicioSentenca =
        sufixo.contains('.') || sufixo.contains('!') || sufixo.contains('?');
  }

  return resultado.join(' ');
}

/// Formata um double em moeda pt-BR sem prefixo (ex.: `3.844.604,72`).
String formatarValorPtBrSemSimbolo(double valor) {
  final negativo = valor < 0;
  final absValor = valor.abs();
  final fixo = absValor.toStringAsFixed(2);
  final partes = fixo.split('.');
  final inteiro = partes[0];
  final decimal = partes[1];

  final sb = StringBuffer();
  for (var i = 0; i < inteiro.length; i++) {
    final restante = inteiro.length - i;
    if (i > 0 && restante % 3 == 0) {
      sb.write('.');
    }
    sb.write(inteiro[i]);
  }
  return '${negativo ? '-' : ''}$sb,$decimal';
}

/// Faz o parse de um valor pt-BR (ex.: `"3.844.604,72"`) para `double`.
double? parseValorPtBr(String texto) {
  final limpo = texto
      .replaceAll('R\$', '')
      .replaceAll('.', '')
      .replaceAll(' ', '')
      .replaceAll(',', '.')
      .trim();
  if (limpo.isEmpty) return null;
  return double.tryParse(limpo);
}

/// Máscara monetária pt-BR dinâmica (ex.: `3.844.604,72`), suportando milhões e bilhões.
class MoedaPtBrInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digitos = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitos.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    // Limita a 13 dígitos (até R$ 99.999.999.999,99)
    final limitado =
        digitos.length > 13 ? digitos.substring(0, 13) : digitos;
    final centavos = int.parse(limitado);
    final formatado = formatarValorPtBrSemSimbolo(centavos / 100.0);

    return TextEditingValue(
      text: formatado,
      selection: TextSelection.collapsed(offset: formatado.length),
    );
  }
}

/// Exibe o objeto do edital limitado a 3 linhas com link "Ver mais / Ver menos" quando necessário.
class TextoObjetoExpandivel extends StatefulWidget {
  final String texto;
  final TextStyle style;
  final int maxLinhasColapsado;

  const TextoObjetoExpandivel({
    super.key,
    required this.texto,
    required this.style,
    this.maxLinhasColapsado = 3,
  });

  @override
  State<TextoObjetoExpandivel> createState() => _TextoObjetoExpandivelState();
}

class _TextoObjetoExpandivelState extends State<TextoObjetoExpandivel> {
  bool _expandido = false;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.texto, style: widget.style),
          maxLines: widget.maxLinhasColapsado,
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: constraints.maxWidth);

        final excedeu = painter.didExceedMaxLines;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.texto,
              maxLines: _expandido ? null : widget.maxLinhasColapsado,
              overflow:
                  _expandido ? TextOverflow.visible : TextOverflow.ellipsis,
              style: widget.style,
            ),
            if (excedeu || _expandido)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: InkWell(
                  onTap: () => setState(() => _expandido = !_expandido),
                  child: Text(
                    _expandido ? 'Ver menos' : 'Ver mais',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2563EB),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
