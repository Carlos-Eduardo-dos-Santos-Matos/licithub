import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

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

/// Abre uma URL externa em nova aba no navegador via package:web.
void abrirUrlEmNovaAba(String url) {
  web.window.open(url, '_blank');
}

/// Inicia o download de [bytes] no navegador moderno via package:web.
void baixarBytesNoNavegador(Uint8List bytes, String nomeArquivo) {
  final partes = <web.BlobPart>[bytes.toJS].toJS;
  final blob = web.Blob(partes);
  final url = web.URL.createObjectURL(blob);
  final ancora = web.HTMLAnchorElement()
    ..href = url
    ..download = nomeArquivo;
  ancora.click();
  web.URL.revokeObjectURL(url);
}

/// Abre o seletor nativo de arquivos no navegador via package:web.
Future<ArquivoSelecionadoWeb?> selecionarArquivoNoNavegador({
  required String accept,
}) async {
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = accept;

  final changeCompleter = Completer<void>();
  input.onchange = ((web.Event _) {
    if (!changeCompleter.isCompleted) changeCompleter.complete();
  }).toJS;

  input.click();
  await changeCompleter.future;

  final files = input.files;
  if (files == null || files.length == 0) return null;
  final file = files.item(0);
  if (file == null) return null;

  final reader = web.FileReader();
  final loadCompleter = Completer<void>();
  reader.onloadend = ((web.ProgressEvent _) {
    if (!loadCompleter.isCompleted) loadCompleter.complete();
  }).toJS;
  reader.readAsDataURL(file);
  await loadCompleter.future;

  final dataUrl = (reader.result as JSString?)?.toDart ?? '';
  final idx = dataUrl.indexOf(',');
  if (idx == -1) return null;

  final decoded = base64Decode(dataUrl.substring(idx + 1));
  return ArquivoSelecionadoWeb(
    nome: file.name,
    tamanhoBytes: file.size,
    bytes: decoded,
  );
}
