import 'dart:js_interop';

import 'package:web/web.dart';

bool _fomosNos = false; // só saímos da tela cheia se fomos nós que entramos

// Pede a tela cheia ao navegador. Ele só aceita logo depois de um clique ou
// tecla, e pode recusar: nesse caso o filme passa na janela mesmo.
Future<void> telaCheia(bool sim) async {
  try {
    if (sim) {
      if (document.fullscreenElement != null) return;
      await document.documentElement!.requestFullscreen().toDart;
      _fomosNos = true;
    } else if (_fomosNos) {
      _fomosNos = false;
      if (document.fullscreenElement == null) return;
      await document.exitFullscreen().toDart;
    }
  } catch (_) {
    // Sem tela cheia, tudo continua funcionando.
  }
}

// A tela de espera fica em web/index.html e some quando o jogo avisa.
@JS('jogoPronto')
external JSFunction? get _jogoPronto;
@JS('jogoFalhou')
external JSFunction? get _jogoFalhou;

void avisarPronto() => _jogoPronto?.callAsFunction();
void avisarFalha() => _jogoFalhou?.callAsFunction();
