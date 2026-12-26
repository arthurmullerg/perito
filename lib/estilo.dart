import 'package:material_ui/material_ui.dart';

import 'intro.dart' show letraAntiga;
import 'robo.dart' show corEnergia;

// O visual do jogo em um lugar só: título, painel e botão. Todas as telas usam
// estes três. Mudou aqui, mudou em todas.

const corLuar = Color(0xFFE3EDF5);
const corPerigo = Color(0xFFFF5A3C);
const _corFio = Color(0xFFB9D4EA);

final tema = ThemeData.dark(useMaterial3: true).copyWith(
  sliderTheme: const SliderThemeData(
    trackHeight: 2,
    activeTrackColor: corEnergia,
    inactiveTrackColor: Colors.white24,
    thumbColor: corLuar,
    overlayColor: Color(0x33FFA63D),
    thumbShape: RoundSliderThumbShape(enabledThumbRadius: 7),
  ),
  dividerTheme: const DividerThemeData(color: Color(0x40B9D4EA), thickness: 1),
);

// Título com a letra do filme.
class Titulo extends StatelessWidget {
  final String texto;
  final double tamanho;
  const Titulo(this.texto, {super.key, this.tamanho = 20});

  @override
  Widget build(BuildContext context) => Text(
    texto,
    style: TextStyle(
      fontFamily: letraAntiga,
      fontSize: tamanho,
      height: 1.2,
      letterSpacing: tamanho * 0.05,
      color: corLuar,
      shadows: const [Shadow(color: Color(0x66B9D4EA), blurRadius: 14)],
    ),
  );
}

// Fundo escuro entre dois fios de luz, com um losango no meio de cada um.
class Painel extends StatelessWidget {
  final Widget child;
  final double larguraMaxima;
  final Color cor;
  const Painel({
    super.key,
    required this.child,
    this.larguraMaxima = double.infinity,
    this.cor = _corFio,
  });

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxWidth: larguraMaxima),
    child: CustomPaint(
      painter: _Fios(cor),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        child: child,
      ),
    ),
  );
}

class _Fios extends CustomPainter {
  final Color cor;
  _Fios(this.cor);

  @override
  void paint(Canvas canvas, Size size) {
    // Os fios ficam um pouco para dentro, para o losango caber.
    final area = Rect.fromLTRB(0, 4, size.width, size.height - 4);
    canvas.drawRect(area, Paint()..color = const Color(0xE6060A0D));
    for (final y in [area.top, area.bottom]) {
      canvas.drawRect(
        Rect.fromLTWH(0, y - 0.6, size.width, 1.2),
        Paint()
          ..shader = LinearGradient(
            colors: [
              cor.withValues(alpha: 0.1),
              cor,
              cor.withValues(alpha: 0.1),
            ],
          ).createShader(area),
      );
      final x = size.width / 2;
      canvas.drawPath(
        Path()
          ..moveTo(x, y - 4)
          ..lineTo(x + 4, y)
          ..lineTo(x, y + 4)
          ..lineTo(x - 4, y)
          ..close(),
        Paint()..color = cor,
      );
    }
  }

  @override
  bool shouldRepaint(_Fios antigo) => antigo.cor != cor;
}

// O botão do jogo: letras sobre um fio, que acende como as linhas do menu.
class Botao extends StatefulWidget {
  final String texto;
  final VoidCallback? aoTocar; // null = apagado
  final Color cor;
  final IconData? icone;

  // A ação principal da tela: fica sempre acesa.
  final bool forte;

  // Para os que ligam e desligam. null = botão comum.
  final bool? ligado;

  const Botao(
    this.texto, {
    super.key,
    required this.aoTocar,
    this.cor = corEnergia,
    this.icone,
    this.forte = false,
    this.ligado,
  });

  @override
  State<Botao> createState() => _BotaoState();
}

class _BotaoState extends State<Botao> {
  bool emCima = false; // o mouse
  bool foco = false; // a tecla Tab

  @override
  Widget build(BuildContext context) {
    final pode = widget.aoTocar != null;
    final aceso = pode && (widget.forte || widget.ligado == true);
    final perto = pode && (emCima || foco);
    final brilho = (aceso ? 0.3 : 0.0) + (perto ? 0.16 : 0.0);
    final letra = !pode
        ? Colors.white30
        : aceso || perto
        ? Colors.white
        : Colors.white70;

    return Semantics(
      button: true,
      enabled: pode,
      toggled: widget.ligado,
      label: widget.texto,
      excludeSemantics: true,
      onTap: widget.aoTocar,
      child: FocusableActionDetector(
        enabled: pode,
        mouseCursor: SystemMouseCursors.click,
        onShowHoverHighlight: (sim) => setState(() => emCima = sim),
        onShowFocusHighlight: (sim) => setState(() => foco = sim),
        // Enter e espaço também apertam.
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => widget.aoTocar?.call(),
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.aoTocar,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  Color.alphaBlend(
                    widget.cor.withValues(alpha: brilho),
                    const Color(0xCC060A0D),
                  ),
                  const Color(0xB3060A0D),
                ],
              ),
              border: Border(
                bottom: BorderSide(
                  width: 2,
                  color: aceso || perto ? widget.cor : Colors.white24,
                ),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.icone != null) ...[
                  Icon(widget.icone, size: 16, color: letra),
                  const SizedBox(width: 7),
                ],
                Flexible(
                  child: Text(
                    widget.texto.toUpperCase(),
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.25,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w600,
                      color: letra,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
