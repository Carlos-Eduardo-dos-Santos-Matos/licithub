import 'dart:js_interop';
import 'package:web/web.dart' as web;

JSFunction? _beforeUnloadHandler;

void configurarProtecaoBeforeUnload(bool Function() deveConfirmarSaida) {
  removerProtecaoBeforeUnload();
  _beforeUnloadHandler = ((web.BeforeUnloadEvent event) {
    if (deveConfirmarSaida()) {
      event.preventDefault();
      event.returnValue =
          'Seus dados ainda não foram salvos. Deseja sair mesmo assim?';
    }
  }).toJS;
  web.window.addEventListener('beforeunload', _beforeUnloadHandler);
}

void removerProtecaoBeforeUnload() {
  if (_beforeUnloadHandler != null) {
    web.window.removeEventListener('beforeunload', _beforeUnloadHandler);
    _beforeUnloadHandler = null;
  }
}
