import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart' hide Material;
import 'package:material_ui/material_ui.dart';

import 'abertura.dart';
import 'arena.dart';
import 'caderno.dart';
import 'desfecho.dart';
import 'ferro_velho.dart';
import 'intro.dart';
import 'main.dart' show Oficina;
import 'pecas.dart';
import 'pergunta.dart';
import 'progresso.dart';
import 'rivais.dart';
import 'robo.dart' show corEnergia;
import 'robo3d.dart' show v;
import 'som.dart';
import 'tela_muda.dart' if (dart.library.js_interop) 'tela_web.dart';

// Uma linha do menu: o texto, como o robô reage e o que ela faz.
class Opcao {
  final String texto;
  final Reacao reacao;
  final VoidCallback acao;
  const Opcao(this.texto, this.reacao, this.acao);
}

class Menu extends StatefulWidget {
  const Menu({super.key});

  @override
  State<Menu> createState() => _MenuState();
}

class _MenuState extends State<Menu> {
  FerroVelho? lugar;
  // Cada cenário precisa da sua própria câmera.
  late OrbitCameraController camera;
  late CameraComponent lente;

  // Avisa a chuva para se redesenhar a cada quadro.
  final tempo = ValueNotifier(0.0);

  int marcada = 0;
  bool mexeu = false; // o robô só reage depois que você mexe no menu
  bool emPe = false; // celular em pé
  late Abertura abertura; // os sons soltos do ferro-velho
  bool coberto = false; // outra tela está por cima do menu

  @override
  void initState() {
    super.initState();
    _preparar();
  }

  Future<void> _preparar() async {
    try {
      await Scene.initializeStaticResources();
      if (!mounted) return;
      setState(_montar);
      // A tela de espera sai só depois que o menu foi desenhado.
      WidgetsBinding.instance.addPostFrameCallback((_) => avisarPronto());
    } catch (erro) {
      debugPrint('O 3D não abriu: $erro');
      avisarFalha();
    }
  }

  // Monta o ferro-velho conforme o momento da sua história.
  void _montar() {
    marcada = 0;
    mexeu = false;
    coberto = false;
    som.musica(true);
    abertura = Abertura(chovendo: momentoAtual != Momento.venceu);
    // Depois da vitória a chuva para, e fica só o vento.
    som.ambiente(
      momentoAtual == Momento.venceu ? Ambiente.noite : Ambiente.chuva,
    );
    camera = OrbitCameraController(distance: 4.3, polar: 0.09, minPolar: 0);
    lente = CameraComponent(activateOnMount: true);
    lugar =
        FerroVelho(
            momentoAtual,
            montagemAtual,
            vencidos: caderno.vencidos,
            vazio: finaisVistos != 0,
            // No lugar onde ele ficava, para aparecer também no celular.
            ondeVela: finaisVistos != 0 ? (0.5, 0.2) : (1.05, 0.75),
          )
          ..cena.add(
            Node(name: 'camera')
              ..addComponent(lente)
              ..addComponent(camera),
          );
  }

  @override
  void dispose() {
    tempo.dispose();
    super.dispose();
  }

  // O navegador só deixa tocar som depois de um clique ou tecla. Por isso o
  // jogo abre com um "toque para começar".
  void _acordar() {
    if (som.acordado) return;
    som
      ..acordar()
      ..tocar(Efeito.confirmar, volume: 0.2, atraso: 0.1);
    setState(() {});
    if (!filmeVisto) _verFilme();
  }

  // O filme de abertura. No fim, ou se você pular, volta para o menu.
  Future<void> _verFilme() {
    filmeVisto = true;
    salvarProgresso();
    return _abrir(const Intro(), comMusica: true);
  }

  void _escolher(Opcao opcao) {
    som.tocar(Efeito.confirmar, volume: 0.35);
    opcao.acao();
  }

  // --- As opções -----------------------------------------------------------
  bool get _venceuEste => caderno.vencidos.contains(rivalAtual);
  bool get _venceuTodos => caderno.vencidos.length == rivais.length;

  List<Opcao> get opcoes => [
    if (_venceuTodos)
      Opcao(
        switch (finaisVistos) {
          0 => 'A ÚLTIMA AUTÓPSIA',
          3 => 'REVER O FINAL',
          _ => 'VER O OUTRO FINAL',
        },
        Reacao.olhar,
        () => _abrir(Desfecho(naPagina: finaisVistos != 0), comMusica: true),
      ),
    if (_venceuEste && !_venceuTodos)
      Opcao('ENFRENTAR ${_proximo.nome.toUpperCase()}', Reacao.olhar, () {
        rivalAtual = rivais.indexOf(_proximo);
        salvarProgresso();
        _abrir(const Arena());
      })
    else
      Opcao(
        switch (momentoAtual) {
          Momento.inicio => 'COMEÇAR O CASO',
          Momento.investigando => 'CONTINUAR O CASO',
          Momento.venceu =>
            'ENFRENTAR ${rivais[rivalAtual].nome.toUpperCase()}',
        },
        Reacao.olhar,
        () => _abrir(const Arena()),
      ),
    if (_venceuTodos) Opcao('TROCAR DE RIVAL', Reacao.olhar, _trocarRival),
    if (momentoAtual != Momento.inicio)
      Opcao('NOVO CASO', Reacao.apagar, _novoCaso),
    Opcao('OFICINA', Reacao.motor, () => _abrir(const Oficina())),
    Opcao('CADERNO', Reacao.braco, () => abrirCaderno(context)),
    Opcao('VER A HISTÓRIA', Reacao.olhar, _verFilme),
  ];

  // O primeiro que você ainda não venceu.
  Rival get _proximo =>
      rivais[[for (var i = 0; i < rivais.length; i++) i]
          .firstWhere((i) => !caderno.vencidos.contains(i))];

  // Depois de vencer todos, dá para repetir qualquer luta.
  void _trocarRival() {
    setState(() => rivalAtual = (rivalAtual + 1) % rivais.length);
    salvarProgresso();
  }

  // O que o ferro-velho sussurra em cada momento da história.
  String get _frase {
    if (finaisVistos != 0) {
      return 'Eles foram embora.\nA vela continua acesa.';
    }
    if (_venceuTodos) return 'Dois caíram.\nNinguém disse quem é o 08.';
    if (rivalAtual == 1) {
      return momentoAtual == Momento.venceu
          ? 'Alguém acendeu uma vela aqui.'
          : 'Ela some da frente do soco.\nO que ela está protegendo?';
    }
    return _venceuEste
        ? 'Você descobriu por que ele caía.\nAlguém acendeu uma vela aqui.'
        : 'Todo mundo viu ele cair.\nNinguém viu por quê.';
  }

  // Abre a tela escurecendo. Na volta, o lugar pode ter mudado.
  Future<void> _abrir(Widget tela, {bool comMusica = false}) async {
    // O menu continua vivo por baixo da outra tela: precisa se calar.
    coberto = true;
    if (!comMusica) som.musica(false);
    await Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 700),
        pageBuilder: (_, _, _) => tela,
        transitionsBuilder: (_, animacao, _, filho) =>
            FadeTransition(opacity: animacao, child: filho),
      ),
    );
    if (mounted) setState(_montar);
  }

  // Apagar o caderno não tem volta, então o jogo pergunta antes.
  Future<void> _novoCaso() async {
    final sim = await perguntar(
      context,
      titulo: 'Começar um novo caso?',
      texto:
          'O caderno, as peças ganhas e a história serão apagados.\n'
          'O robô volta às peças originais.',
      sim: 'APAGAR E COMEÇAR',
    );
    if (!sim) return;
    await novoCaso();
    // Caso novo, história do começo.
    if (mounted) await _verFilme();
  }

  void _marcar(int qual) {
    if (mexeu && marcada == qual) return;
    // Só a Oficina liga o motor; as outras fazem um clique leve.
    final motor = opcoes[qual].reacao == Reacao.motor;
    som.tocar(motor ? Efeito.motor : Efeito.passar, volume: 0.16);
    setState(() {
      marcada = qual;
      mexeu = true;
    });
  }

  // Setas e Enter também funcionam.
  KeyEventResult _tecla(FocusNode _, KeyEvent tecla) {
    if (tecla is! KeyDownEvent) return KeyEventResult.ignored;
    if (!som.acordado) {
      _acordar();
      return KeyEventResult.handled;
    }
    final total = opcoes.length;
    switch (tecla.logicalKey) {
      case LogicalKeyboardKey.arrowDown:
        _marcar((marcada + 1) % total);
      case LogicalKeyboardKey.arrowUp:
        _marcar((marcada - 1 + total) % total);
      case LogicalKeyboardKey.enter:
        _escolher(opcoes[marcada]);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _aCadaQuadro(double dt) {
    dt = math.min(dt, 0.05);
    tempo.value += dt;
    // De tempos em tempos, algo se mexe no escuro.
    if (som.acordado && !coberto) {
      if (abertura.passar(dt) case (som: final solto, :final lado)) {
        som.tocar(
          solto.efeito,
          volume: solto.volume,
          lado: lado,
          eco: solto.eco,
        );
      }
    }
    lugar!.atualizar(dt, mexeu ? opcoes[marcada].reacao : Reacao.nenhuma);

    // A câmera respira devagar. O robô fica à direita, longe do texto.
    final altura = lugar!.momento == Momento.venceu ? 1.05 : 0.8;
    camera.target = v(
      (emPe ? 0 : -0.95) + math.sin(tempo.value * 0.22) * 0.07,
      (emPe ? altura - 0.55 : altura) + math.sin(tempo.value * 0.31) * 0.03,
      0,
    );
  }

  // --- A tela --------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final tela = MediaQuery.sizeOf(context);
    emPe = tela.width < tela.height;
    if (lugar != null) {
      lente.projection = PerspectiveProjection(fovRadiansY: emPe ? 1.05 : 0.75);
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: lugar == null
          ? null
          : Focus(
              autofocus: true,
              onKeyEvent: _tecla,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  SceneView(lugar!.cena, onTick: (_, dt) => _aCadaQuadro(dt)),
                  if (lugar!.momento != Momento.venceu)
                    IgnorePointer(child: CustomPaint(painter: Chuva(tempo))),
                  IgnorePointer(child: CustomPaint(painter: Nevoa(tempo))),
                  IgnorePointer(child: _sombra()),
                  SafeArea(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: emPe ? 22 : tela.width * 0.07,
                        vertical: emPe ? 26 : tela.height * 0.08,
                      ),
                      child: _conteudo(),
                    ),
                  ),
                  const SafeArea(
                    child: Align(
                      alignment: Alignment.topRight,
                      child: Padding(
                        padding: EdgeInsets.all(14),
                        child: BotaoSom(),
                      ),
                    ),
                  ),
                  if (!som.acordado)
                    Semantics(
                      button: true,
                      label: 'Toque para começar',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _acordar,
                      ),
                    ),
                  // Começa no preto e clareia.
                  IgnorePointer(
                    child: TweenAnimationBuilder(
                      tween: Tween(begin: 1.0, end: 0.0),
                      duration: const Duration(milliseconds: 4500),
                      curve: Curves.easeIn,
                      builder: (_, escuro, _) => ColoredBox(
                        color: Colors.black.withValues(alpha: escuro),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  // Escurece o lado do texto, para dar leitura.
  Widget _sombra() => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: emPe ? Alignment.bottomCenter : Alignment.centerLeft,
        end: emPe ? Alignment.topCenter : Alignment.centerRight,
        colors: const [Color(0xE6030507), Color(0x00030507)],
        stops: const [0.1, 0.62],
      ),
    ),
  );

  Widget _conteudo() {
    final lista = opcoes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'O PERITO',
          style: TextStyle(
            fontFamily: letraAntiga,
            fontSize: emPe ? 38 : 58,
            height: 1,
            letterSpacing: emPe ? 4 : 12,
            fontWeight: FontWeight.w400,
            color: const Color(0xFFE9EEF2),
          ),
        ),
        // Um fio de luz que some para os lados.
        Container(
          width: emPe ? 290 : 430,
          height: 1,
          margin: const EdgeInsets.symmetric(vertical: 18),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xCCB9D4EA), Color(0x00B9D4EA)],
            ),
          ),
        ),
        Text(
          _frase,
          style: const TextStyle(fontSize: 17, color: Colors.white70),
        ),
        const SizedBox(height: 12),
        // Em telas baixas, as opções rolam em vez de sair da tela.
        Expanded(
          child: Align(
            alignment: Alignment.bottomLeft,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (som.acordado)
                    for (final (i, opcao) in lista.indexed) _linha(opcao, i)
                  else
                    _convite(),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // Pisca devagar até você tocar na tela.
  Widget _convite() => ListenableBuilder(
    listenable: tempo,
    builder: (_, _) => Opacity(
      opacity: 0.6 + 0.4 * math.sin(tempo.value * 2.6),
      child: const Text(
        'TOQUE PARA COMEÇAR',
        style: TextStyle(
          fontSize: 19,
          letterSpacing: 3,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );

  Widget _linha(Opcao opcao, int i) {
    final ativa = i == marcada;
    return Semantics(
      button: true,
      label: opcao.texto,
      excludeSemantics: true,
      onTap: () => _escolher(opcao),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => _marcar(i),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _marcar(i),
          onTap: () => _escolher(opcao),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 320,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: ativa ? Colors.white.withValues(alpha: 0.13) : null,
              border: Border(
                left: BorderSide(
                  width: 4,
                  color: ativa ? corEnergia : Colors.transparent,
                ),
              ),
            ),
            child: Text(
              opcao.texto,
              style: TextStyle(
                fontSize: 19,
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

// Chuva desenhada por cima do 3D: riscos longe (finos) e perto (grossos).
class Chuva extends CustomPainter {
  final ValueNotifier<double> tempo;
  Chuva(this.tempo) : super(repaint: tempo);

  // Cada gota: posição x, posição y e o quanto está perto.
  static final _sorteio = math.Random(5);
  static final _gotas = List.generate(
    55,
    (_) =>
        (_sorteio.nextDouble(), _sorteio.nextDouble(), _sorteio.nextDouble()),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final pincel = Paint()..strokeCap = StrokeCap.round;
    for (final (x, y, perto) in _gotas) {
      final tamanho = 12 + perto * 26;
      final queda = (y + tempo.value * (0.45 + perto * 0.45)) % 1.0;
      final topo = queda * (size.height + 80) - 60;
      final lado = x * (size.width + 80) - topo * 0.09;
      pincel
        ..strokeWidth = 0.5 + perto * 0.5
        ..color = const Color(0xFFB9D4EA)
            .withValues(alpha: 0.03 + perto * 0.07);
      canvas.drawLine(
        Offset(lado, topo),
        Offset(lado - tamanho * 0.09, topo + tamanho),
        pincel,
      );
    }
  }

  @override
  bool shouldRepaint(covariant Chuva antiga) => antiga.tempo != tempo;
}

// Um facho de luar e pontinhos de luz flutuando: silêncio que se vê.
class Nevoa extends CustomPainter {
  final ValueNotifier<double> tempo;
  Nevoa(this.tempo) : super(repaint: tempo);

  static final _sorteio = math.Random(9);
  static final _pontos = List.generate(
    34,
    (_) =>
        (_sorteio.nextDouble(), _sorteio.nextDouble(), _sorteio.nextDouble()),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final t = tempo.value;

    // O luar desce do canto e respira bem devagar.
    final forca = 0.085 + 0.025 * math.sin(t * 0.35);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(
          center: const Alignment(0.55, -0.55),
          radius: 0.95,
          colors: [
            const Color(0xFF8FBCE0).withValues(alpha: forca * 2),
            const Color(0xFF5E8FB8).withValues(alpha: forca * 0.6),
            const Color(0x005E8FB8),
          ],
          stops: const [0, 0.4, 1],
        ).createShader(Offset.zero & size),
    );

    // Cada ponto sobe em ziguezague e pisca no seu próprio tempo.
    for (final (x, y, perto) in _pontos) {
      final sobe = 1 - (y + t * (0.008 + perto * 0.014)) % 1.0;
      final lugar = Offset(
        (x + math.sin(t * 0.25 + y * 20) * 0.018) * size.width,
        sobe * size.height,
      );
      final brilho =
          (0.5 + 0.5 * math.sin(t * (0.4 + perto) + x * 30)) *
          math.sin(math.pi * sobe);
      final raio = 1.0 + perto * 1.6;
      final cor = const Color(0xFFCFE6F7);
      canvas
        ..drawCircle(
          lugar,
          raio * 4,
          Paint()..color = cor.withValues(alpha: brilho * 0.07),
        )
        ..drawCircle(
          lugar,
          raio,
          Paint()..color = cor.withValues(alpha: brilho * 0.55),
        );
    }
  }

  @override
  bool shouldRepaint(covariant Nevoa antiga) => antiga.tempo != tempo;
}
