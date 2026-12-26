import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart' hide Material;
import 'package:material_ui/material_ui.dart';

import 'menu.dart' show Chuva, Nevoa;
import 'palcos.dart';
import 'roteiro.dart';
import 'som.dart';
import 'tela_muda.dart' if (dart.library.js_interop) 'tela_web.dart';

// O filme de abertura. Não é um vídeo gravado: é o próprio jogo, em 3D, com a
// câmera e os robôs seguindo o que está em roteiro.dart.

const _luar = Color(0xFFE3EDF5);

// A letra do título e do filme. Nela, as minúsculas são maiúsculas menores.
const letraAntiga = 'Cinzel';

class Intro extends StatefulWidget {
  // Sem nada, passa a abertura. O final manda as próprias tomadas.
  final List<Tomada>? tomadas;
  const Intro({super.key, this.tomadas});

  @override
  State<Intro> createState() => _IntroState();
}

class _IntroState extends State<Intro> {
  final Map<Lugar, Palco> palcos = {};
  // Avisa o texto e as cortinas para se redesenharem a cada quadro.
  final quadro = ValueNotifier(0.0);

  int atual = 0;
  double t = 0;
  bool saindo = false;

  late final fita = widget.tomadas ?? roteiro;
  bool get _final => widget.tomadas != null;
  Tomada get tomada => fita[atual];
  Palco get palco => palcos[tomada.lugar]!;

  @override
  void initState() {
    super.initState();
    telaCheia(true);
    som.ambiente(null);
    _preparar();
  }

  // Monta um cenário de cada vez, para a tela não travar de uma vez só.
  Future<void> _preparar() async {
    await Scene.initializeStaticResources();
    final prontos = <Lugar, Palco>{};
    for (final (lugar, criar) in <(Lugar, Palco Function())>[
      if (_final)
        (Lugar.partida, PalcoPartida.new)
      else ...[
        (Lugar.arena, () => PalcoArena(aoBater: _bateu)),
        (Lugar.sucata, PalcoSucata.new),
        (Lugar.oficina, PalcoOficina.new),
      ],
    ]) {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      if (!mounted) return;
      prontos[lugar] = criar();
    }
    setState(() {
      palcos.addAll(prontos);
      _comecar(0);
    });
  }

  @override
  void dispose() {
    telaCheia(false);
    quadro.dispose();
    super.dispose();
  }

  void _comecar(int qual) {
    atual = qual;
    t = 0;
    palco.entrar(tomada.cena);
    som
      ..ambiente(tomada.ambiente ?? ambienteDe(tomada.lugar))
      ..musica(tomada.musica, lenta: _final);
  }

  void _bateu(double forca, bool acertou) => som.tocar(
    !acertou
        ? Efeito.vento
        : forca < 1
        ? Efeito.jab
        : Efeito.gancho,
    volume: 0.45,
  );

  void _aCadaQuadro(double dt) {
    if (saindo) return;
    dt = math.min(dt, 0.1);
    final antes = t;
    t += dt;
    for (final s in tomada.sons) {
      if (s.quando >= antes && s.quando < t) {
        som.tocar(s.efeito, volume: s.volume, lado: s.lado, eco: s.eco);
      }
    }
    if (t >= tomada.dura) {
      _proxima();
      return;
    }
    palco.passar(tomada.cena, t, t / tomada.dura, dt);
    quadro.value += dt;
  }

  void _proxima() {
    if (atual == fita.length - 1) {
      _sair();
    } else {
      setState(() => _comecar(atual + 1));
    }
  }

  // Um toque completa o texto; o seguinte vai para a próxima cena.
  void _avancar() {
    if (palcos.isEmpty || saindo) return;
    if (t < tomada.escrita) {
      _pularPara(tomada.escrita);
    } else if (tomada.cena == Cena.vazio && t < horaDosCreditos) {
      _pularPara(horaDosCreditos);
    } else {
      _proxima();
    }
  }

  // Adianta a cena em passos curtos, para nenhum golpe ficar de fora.
  void _pularPara(double hora) {
    while (t < hora) {
      t = math.min(hora, t + 0.05);
      palco.passar(tomada.cena, t, t / tomada.dura, 0.05);
    }
  }

  void _sair() {
    if (saindo) return;
    saindo = true;
    Navigator.of(context).pop();
  }

  KeyEventResult _tecla(FocusNode _, KeyEvent tecla) {
    if (tecla is! KeyDownEvent) return KeyEventResult.ignored;
    switch (tecla.logicalKey) {
      case LogicalKeyboardKey.escape:
        _sair();
      case LogicalKeyboardKey.enter ||
          LogicalKeyboardKey.space ||
          LogicalKeyboardKey.arrowRight:
        _avancar();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // Quanto a tela está preta: escurece na troca de cena, mais devagar quando
  // o lugar também muda.
  double get _escuro {
    final chega = atual == 0
        ? 2.0
        : fita[atual - 1].lugar != tomada.lugar
        ? 1.1
        : 0.35;
    final fim = atual == fita.length - 1;
    final sai = !fim && fita[atual + 1].lugar == tomada.lugar ? 0.3 : 0.8;
    final entrada = 1 - t / chega;
    final saida = 1 - (tomada.dura - t) / sai;
    return math.max(entrada, saida).clamp(0.0, 1.0);
  }

  // Quando o texto dá lugar ao nome do jogo ou aos créditos.
  double get _horaDoLetreiro => switch (tomada.cena) {
    Cena.titulo => horaDoTitulo,
    Cena.vazio => horaDosCreditos,
    _ => double.infinity,
  };
  bool get _noLetreiro => t >= _horaDoLetreiro;

  @override
  Widget build(BuildContext context) {
    final tela = MediaQuery.sizeOf(context);
    final emPe = tela.width < tela.height;
    for (final p in palcos.values) {
      p
        ..emPe = emPe
        ..lente.projection = PerspectiveProjection(
          fovRadiansY: emPe ? 1.05 : 0.7,
        );
    }
    // As faixas pretas de cinema.
    final faixa = tela.height * (emPe ? 0.09 : 0.1);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Focus(
        autofocus: true,
        onKeyEvent: _tecla,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (palcos.isNotEmpty) ...[
              SceneView(
                palco.cena,
                key: ValueKey(tomada.lugar),
                onTick: (_, dt) => _aCadaQuadro(dt),
              ),
              if (tomada.lugar == Lugar.sucata ||
                  tomada.lugar == Lugar.partida) ...[
                IgnorePointer(
                  child: ListenableBuilder(
                    listenable: quadro,
                    child: CustomPaint(painter: Chuva(quadro)),
                    builder: (_, chuva) =>
                        Opacity(opacity: palco.chuva, child: chuva),
                  ),
                ),
                IgnorePointer(child: CustomPaint(painter: Nevoa(quadro))),
              ],
              IgnorePointer(
                child: ListenableBuilder(
                  listenable: quadro,
                  builder: (_, _) => _cortinas(faixa, emPe),
                ),
              ),
            ],
            // A tela inteira avança o filme.
            Semantics(
              button: true,
              label: 'Avançar',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _avancar,
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      onPressed: _sair,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white54,
                      ),
                      child: const Text(
                        'PULAR',
                        style: TextStyle(letterSpacing: 3, fontSize: 13),
                      ),
                    ),
                    const BotaoSom(),
                    const SizedBox(width: 8),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Tudo o que fica por cima do 3D: clarão, escuro, faixas e texto.
  Widget _cortinas(double faixa, bool emPe) {
    final titulo = _noLetreiro;
    final nosCreditos = titulo && tomada.cena == Cena.vazio;
    // Nos créditos, a vela continua acesa atrás das letras.
    final escuro = nosCreditos
        ? math.max(_escuro, 0.72 * ((t - horaDosCreditos) / 1.5).clamp(0, 1))
        : titulo
        ? 1.0
        : _escuro;
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(
          color: const Color(0xFFFFF1DC).withValues(alpha: palco.clarao * 0.85),
        ),
        ColoredBox(color: Colors.black.withValues(alpha: escuro)),
        for (final lado in [Alignment.topCenter, Alignment.bottomCenter])
          Align(
            alignment: lado,
            child: ColoredBox(
              color: Colors.black,
              child: SizedBox(width: double.infinity, height: faixa),
            ),
          ),
        if (nosCreditos)
          Center(child: _creditos(emPe))
        else if (titulo)
          Center(child: _titulo(emPe))
        else
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, faixa + (emPe ? 26 : 14)),
              child: CaixaDeFala(
                texto: tomada.fala,
                tempo: t - tomada.entra,
                resta: math.min(tomada.dura - t, _horaDoLetreiro - t),
                emPe: emPe,
              ),
            ),
          ),
      ],
    );
  }

  Widget _creditos(bool emPe) {
    final depois = t - horaDosCreditos;
    final some = ((tomada.dura - t) / 1.2).clamp(0.0, 1.0);
    double surge(int i) =>
        Curves.easeOut.transform(((depois - 0.6 - i * 1.3) / 1.4).clamp(0, 1));
    Widget linha(String texto, double tamanho, {Color cor = _luar}) => Text(
      texto,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: letraAntiga,
        fontSize: tamanho,
        height: 1.3,
        letterSpacing: tamanho * 0.08,
        color: cor,
        shadows: const [Shadow(color: Color(0x99B9D4EA), blurRadius: 20)],
      ),
    );
    return Opacity(
      opacity: some,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: CustomPaint(
            painter: Moldura(
              Curves.easeOut.transform((depois / 1.6).clamp(0.0, 1.0)),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: emPe ? 34 : 110,
                vertical: 50,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Opacity(
                    opacity: surge(0),
                    child: linha('O PERITO', emPe ? 34 : 48),
                  ),
                  for (final (i, (antes, nome)) in creditos.indexed)
                    Opacity(
                      opacity: surge(i + 1),
                      child: Padding(
                        padding: const EdgeInsets.only(top: 22),
                        child: Column(
                          children: [
                            if (antes.isNotEmpty)
                              linha(antes, 13, cor: const Color(0xB3E3EDF5)),
                            linha(nome, emPe ? 20 : 23),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _titulo(bool emPe) {
    final depois = t - horaDoTitulo;
    final surge = Curves.easeOut.transform((depois / 2).clamp(0.0, 1.0));
    final some = ((tomada.dura - t) / 1.0).clamp(0.0, 1.0);
    return Opacity(
      opacity: surge * some,
      child: CustomPaint(
        painter: Moldura(surge, brilho: 1),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: emPe ? 26 : 90,
            vertical: 58,
          ),
          child: Text(
            'O PERITO',
            style: TextStyle(
              fontFamily: letraAntiga,
              fontSize: emPe ? 34 : 76,
              height: 1,
              // As letras se afastam devagar, como em um letreiro de cinema.
              letterSpacing: (emPe ? 3 : 14) + depois * (emPe ? 0.4 : 1.6),
              fontWeight: FontWeight.w400,
              color: _luar,
              shadows: const [Shadow(color: Color(0x99B9D4EA), blurRadius: 26)],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// A CAIXA DE TEXTO
// ---------------------------------------------------------------------------
class CaixaDeFala extends StatelessWidget {
  final String texto;
  final double tempo; // segundos desde que a caixa começou a abrir
  final double resta; // segundos até a cena acabar
  final bool emPe;
  const CaixaDeFala({
    super.key,
    required this.texto,
    required this.tempo,
    required this.resta,
    required this.emPe,
  });

  @override
  Widget build(BuildContext context) {
    // A moldura se desenha um pouco antes de as letras chegarem.
    final abre = Curves.easeOutCubic.transform(
      ((tempo + 0.5) / 0.9).clamp(0.0, 1.0),
    );
    final some = (resta / 0.45).clamp(0.0, 1.0);
    if (abre == 0) return const SizedBox.shrink();
    return Semantics(
      label: texto,
      excludeSemantics: true,
      child: Opacity(
        opacity: abre * some,
        child: CustomPaint(
          painter: Moldura(abre),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 760),
            padding: EdgeInsets.symmetric(
              horizontal: emPe ? 22 : 64,
              vertical: emPe ? 34 : 32,
            ),
            child: Text.rich(
              TextSpan(
                children: [
                  // Todas as letras já ocupam o seu lugar, invisíveis. Assim
                  // a linha não pula enquanto o texto aparece.
                  for (final (i, letra) in texto.characters.indexed)
                    TextSpan(
                      text: letra,
                      style: TextStyle(
                        color: _luar.withValues(
                          alpha: ((tempo * letrasPorSegundo - i) / 7).clamp(
                            0.0,
                            1.0,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: letraAntiga,
                fontSize: emPe ? 17 : 23,
                height: 1.55,
                letterSpacing: 0.6,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Moldura escura com arabescos. No meio, em cima, o rosto de um robô; nas
// pontas, engrenagens. "abre" vai de 0 (fechada) a 1 (inteira).
class Moldura extends CustomPainter {
  final double abre;
  final double brilho;
  Moldura(this.abre, {this.brilho = 0.6});

  @override
  void paint(Canvas canvas, Size size) {
    final meio = size.width / 2;
    final area = Offset.zero & size;

    // O fundo é mais escuro no centro e some nas bordas.
    canvas.drawRect(
      area,
      Paint()
        ..shader = const LinearGradient(
          colors: [
            Color(0x00000000),
            Color(0xD9030608),
            Color(0xD9030608),
            Color(0x00000000),
          ],
          stops: [0, 0.18, 0.82, 1],
        ).createShader(area),
    );

    final traco = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.5
      ..color = _luar;
    final aura = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = const Color(0xFFB9D4EA).withValues(alpha: 0.35 * brilho)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);

    void desenhar(Path forma) {
      canvas
        ..drawPath(forma, aura)
        ..drawPath(forma, traco);
    }

    final alcance = (meio - 14) * abre;
    // Em cima e embaixo, espelhados. O desenho de baixo é menor.
    for (final (y, cima) in [(4.0, true), (size.height - 4, false)]) {
      final sentido = cima ? 1.0 : -1.0;
      for (final lado in [-1.0, 1.0]) {
        canvas
          ..save()
          ..translate(meio, y)
          ..scale(lado, sentido);
        final inicio = cima ? 30.0 : 14.0;
        if (alcance > inicio + 40) {
          desenhar(_arabesco(inicio, alcance, cima));
          _engrenagem(canvas, Offset(alcance, 0), cima ? 6 : 4.5, traco);
        }
        canvas.restore();
      }
    }

    // Um losango embaixo e o rosto em cima.
    final baixo = Offset(meio, size.height - 4);
    final r = 6 * abre;
    desenhar(
      Path()
        ..moveTo(baixo.dx, baixo.dy - r)
        ..lineTo(baixo.dx + r, baixo.dy)
        ..lineTo(baixo.dx, baixo.dy + r)
        ..lineTo(baixo.dx - r, baixo.dy)
        ..close(),
    );
    _rosto(canvas, Offset(meio, 2), abre);
  }

  // Uma linha que ondula, com caracóis e folhas que saem dela.
  Path _arabesco(double de, double ate, bool grande) {
    final k = grande ? 1.0 : 0.62;
    final p = Path()
      ..moveTo(de, 0)
      ..cubicTo(de + 14, -9 * k, de + 26, 8 * k, de + 44, 0)
      ..lineTo(ate - 8, 0);

    // Caracol: sai da linha e vai se fechando em espiral. "vira" escolhe se
    // ele fica para fora (-1) ou para dentro (1) da caixa.
    void caracol(double x, double raio, double vira, double gira) {
      p.moveTo(x, 0);
      for (var i = 1; i <= 44; i++) {
        final quanto = i / 44;
        final a = -vira * math.pi / 2 + gira * quanto * 9.6;
        final r = raio * (1 - quanto * 0.82);
        p.lineTo(x + math.cos(a) * r, vira * raio + math.sin(a) * r);
      }
    }

    // Folha: uma curva fina que termina em ponta.
    void folha(double x, double tamanho, double vira) => p
      ..moveTo(x, 0)
      ..quadraticBezierTo(
        x + tamanho * 0.7,
        vira * tamanho * 0.15,
        x + tamanho,
        vira * tamanho * 0.75,
      )
      ..quadraticBezierTo(x + tamanho * 0.35, vira * tamanho * 0.7, x, 0);

    final cabe = ate - de;
    if (cabe > 60) caracol(de + 24, 11 * k, -1, 1);
    if (cabe > 80) caracol(de + 50, 7 * k, -1, -1);
    if (cabe > 105) folha(de + 64, 17 * k, -1);
    if (cabe > 130) caracol(de + 92, 5 * k, -1, 1);
    if (cabe > 150) folha(de + 100, 11 * k, 1);
    return p;
  }

  void _engrenagem(Canvas canvas, Offset onde, double raio, Paint traco) {
    canvas.drawCircle(onde, raio * 0.62, traco);
    for (var i = 0; i < 8; i++) {
      final ponta = Offset.fromDirection(i * math.pi / 4);
      canvas.drawLine(
        onde + ponta * (raio * 0.72),
        onde + ponta * (raio * 1.15),
        traco,
      );
    }
  }

  // Uma máscara pálida com duas antenas e um visor aceso.
  void _rosto(Canvas canvas, Offset onde, double tamanho) {
    canvas
      ..save()
      ..translate(onde.dx, onde.dy)
      ..scale(tamanho);
    final osso = Paint()..color = _luar;
    canvas
      ..drawCircle(
        Offset.zero,
        24,
        Paint()
          ..color = const Color(0xFFB9D4EA).withValues(alpha: 0.3 * brilho)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      )
      ..drawPath(
        Path()
          ..moveTo(-11, -8)
          ..cubicTo(-18, -14, -17, -23, -11, -27)
          ..cubicTo(-13, -20, -10, -15, -4, -11)
          ..lineTo(4, -11)
          ..cubicTo(10, -15, 13, -20, 11, -27)
          ..cubicTo(17, -23, 18, -14, 11, -8)
          ..cubicTo(14, 0, 10, 9, 5, 13)
          ..lineTo(-5, 13)
          ..cubicTo(-10, 9, -14, 0, -11, -8)
          ..close(),
        osso,
      );
    final escuro = Paint()..color = const Color(0xFF05080B);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-8.5, -4, 8.5, 2),
        const Radius.circular(3),
      ),
      escuro,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-6, -2, 6, 0),
        const Radius.circular(1),
      ),
      Paint()..color = const Color(0xFF4FE3FF),
    );
    for (final x in [-2.5, 0.0, 2.5]) {
      canvas.drawLine(
        Offset(x, 6),
        Offset(x, 10),
        Paint()
          ..color = const Color(0xFF05080B)
          ..strokeWidth = 1,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(Moldura antiga) =>
      antiga.abre != abre || antiga.brilho != brilho;
}
