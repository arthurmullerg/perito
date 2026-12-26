import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'intro.dart' show Moldura, letraAntiga;
import 'robo.dart' show corEnergia;
import 'som.dart';

// Uma pergunta de sim ou não, com a mesma moldura do filme de abertura.
// Devolve true só se você escolher o "sim".
Future<bool> perguntar(
  BuildContext context, {
  required String titulo,
  required String texto,
  required String sim,
  String nao = 'CANCELAR',
  // Uma escolha sem volta e sem lado certo: não dá para fechar, e nada vem
  // marcado.
  bool obrigatoria = false,
}) async {
  final resposta = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: !obrigatoria,
    barrierLabel: nao,
    barrierColor: const Color(0xC7020406),
    transitionDuration: const Duration(milliseconds: 450),
    // A moldura se desenha sozinha, do meio para as pontas.
    transitionBuilder: (_, _, _, filho) => filho,
    pageBuilder: (_, animacao, _) => Pergunta(
      abre: animacao,
      obrigatoria: obrigatoria,
      titulo: titulo,
      texto: texto,
      sim: sim,
      nao: nao,
    ),
  );
  return resposta ?? false;
}

class Pergunta extends StatefulWidget {
  final Animation<double> abre;
  final String titulo;
  final String texto;
  final String sim;
  final String nao;
  final bool obrigatoria;
  const Pergunta({
    super.key,
    required this.abre,
    required this.titulo,
    required this.texto,
    required this.sim,
    required this.nao,
    this.obrigatoria = false,
  });

  @override
  State<Pergunta> createState() => _PerguntaState();
}

class _PerguntaState extends State<Pergunta> {
  // Começa no "não": um Enter sem querer não apaga nada.
  late bool? marcouSim = widget.obrigatoria ? null : false;

  void _marcar(bool sim) {
    if (marcouSim == sim) return;
    som.tocar(Efeito.passar, volume: 0.16);
    setState(() => marcouSim = sim);
  }

  void _responder(bool sim) {
    som.tocar(Efeito.confirmar, volume: 0.35);
    Navigator.of(context).pop(sim);
  }

  KeyEventResult _tecla(FocusNode _, KeyEvent tecla) {
    if (tecla is! KeyDownEvent) return KeyEventResult.ignored;
    switch (tecla.logicalKey) {
      case LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowUp:
        _marcar(false);
      case LogicalKeyboardKey.arrowRight || LogicalKeyboardKey.arrowDown:
        _marcar(true);
      case LogicalKeyboardKey.enter:
        if (marcouSim case final sim?) _responder(sim);
      case LogicalKeyboardKey.escape:
        if (!widget.obrigatoria) _responder(false);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final tela = MediaQuery.sizeOf(context);
    final emPe = tela.width < tela.height;
    final escolhas = [
      _escolha(widget.nao, false, corEnergia),
      // Vermelho é só para o que apaga. Na escolha final, nenhuma é a errada.
      _escolha(
        widget.sim,
        true,
        widget.obrigatoria ? corEnergia : const Color(0xFFFF5A3C),
      ),
    ];
    final conteudo = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.titulo,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: letraAntiga,
            fontSize: emPe ? 22 : 30,
            height: 1.25,
            letterSpacing: emPe ? 1 : 3,
            color: const Color(0xFFE3EDF5),
            shadows: const [Shadow(color: Color(0x80B9D4EA), blurRadius: 18)],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          widget.texto,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 16,
            height: 1.5,
            color: Colors.white70,
          ),
        ),
        const SizedBox(height: 26),
        if (emPe)
          Column(children: escolhas)
        else
          Row(mainAxisSize: MainAxisSize.min, children: escolhas),
      ],
    );

    return PopScope(
      canPop: !widget.obrigatoria,
      child: Focus(
        autofocus: true,
        onKeyEvent: _tecla,
        child: SafeArea(
          child: Center(
            child: Material(
              type: MaterialType.transparency,
              child: ListenableBuilder(
                listenable: widget.abre,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: emPe ? 26 : 80,
                      vertical: emPe ? 42 : 46,
                    ),
                    child: conteudo,
                  ),
                ),
                builder: (_, filho) {
                  final abre = Curves.easeOutCubic.transform(widget.abre.value);
                  return Opacity(
                    opacity: abre,
                    child: CustomPaint(painter: Moldura(abre), child: filho),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Igual às linhas do menu: a marcada acende.
  Widget _escolha(String texto, bool sim, Color cor) {
    final ativa = marcouSim == sim;
    return Semantics(
      button: true,
      label: texto,
      excludeSemantics: true,
      onTap: () => _responder(sim),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => _marcar(sim),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _marcar(sim),
          onTap: () => _responder(sim),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            constraints: const BoxConstraints(minWidth: 190),
            margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  cor.withValues(alpha: ativa ? 0.24 : 0),
                  cor.withValues(alpha: 0),
                ],
              ),
              border: Border(
                bottom: BorderSide(
                  width: 2,
                  color: ativa ? cor : Colors.white12,
                ),
              ),
            ),
            child: Text(
              texto,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                letterSpacing: 1.5,
                fontWeight: FontWeight.w600,
                color: ativa ? Colors.white : Colors.white60,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
