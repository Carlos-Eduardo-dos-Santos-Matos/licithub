import 'dart:typed_data';

class ArquivoSelecionadoWeb {
  final String nome;
  final int tamanhoBytes;
  final Uint8List bytes;

  const ArquivoSelecionadoWeb({
    required this.nome,
    required this.tamanhoBytes,
    required this.bytes,
  });
}

/// Stub para ambientes não-web (ex.: testes unitários de VM).
void abrirUrlEmNovaAba(String url) {}

void baixarBytesNoNavegador(Uint8List bytes, String nomeArquivo) {}

Future<ArquivoSelecionadoWeb?> selecionarArquivoNoNavegador({
  required String accept,
}) async =>
    null;
