import 'dart:math' as math;

import 'package:flutter_scene/scene.dart' hide Material;
import 'package:material_ui/material_ui.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'arena.dart' show poseTravado;
import 'cenario.dart';
import 'estilo.dart';
import 'intro.dart';
import 'pecas.dart';
import 'pergunta.dart';
import 'progresso.dart';
import 'robo3d.dart';
import 'roteiro.dart';
import 'som.dart';

// O FIM DA HISTÓRIA: a última autópsia, a página arrancada e a escolha.
// As cenas que vêm depois da escolha estão em roteiro.dart e palcos.dart.

// As três marcas da noite em que ele caiu. Mude os textos à vontade.
enum Marca {
  motor('Motor', 'Não falhou.\nFicou sem ar.'),
  blindagem(
    'Blindagem',
    'Os parafusos foram apertados por fora,\num a um. Sem pressa.',
  ),
  nuca('Nuca', 'Você conhece esse jeito de fazer o oito.');

  final String nome;
  final String texto;
  const Marca(this.nome, this.texto);
}

const _pagina = [
  'Os três são meus.',
  'O 08 nunca vai parar de lutar.\nA cidade não vai deixar.',
  'Se ele cair uma vez, esquecem dele.',
  'Hoje eu fecho a blindagem.',
];

class Desfecho extends StatefulWidget {
  // Quem já viu um final pode ir direto para a página.
  final bool naPagina;
  const Desfecho({super.key, this.naPagina = false});

  @override
  State<Desfecho> createState() => _DesfechoState();
}

class _DesfechoState extends State<Desfecho> {
  Cenario? cenario;
  final robo = Robo3D();
  final _camera = Node(name: 'camera do fim');
  final lente = CameraComponent(activateOnMount: true);

  final Set<Marca> vistas = {};
  Marca? marca;
  late bool lendo = widget.naPagina;
  bool escuro = false; // as cenas finais estão passando, ou já passaram

  // A câmera gira em volta do robô: ângulo, distância, altura e alvo.
  List<double> _agora = const [0.4, 5.4, 1.7, 1.05];
  double tempo = 0;

  @override
  void initState() {
    super.initState();
    som
      ..ambiente(Ambiente.oficina)
      ..musica(lendo, lenta: true);
    _preparar();
  }

  Future<void> _preparar() async {
    await Scene.initializeStaticResources();
    if (!mounted) return;
    final novo = Cenario();
    robo
      ..riscarNuca()
      ..amassar(0.6)
      ..mostrarPerdas(placas: 2, semBraco: true);
    novo.cena
      ..add(robo.raiz)
      ..add(_camera..addComponent(lente));
    setState(() => cenario = novo);
  }

  void _aCadaQuadro(double dt) {
    dt = math.min(dt, 0.05);
    tempo += dt;
    final destino = switch (marca) {
      null => const [0.4, 5.4, 1.7, 1.05],
      Marca.motor => const [0.2, 2.1, 1.55, 1.4],
      Marca.blindagem => const [-0.6, 2.2, 1.7, 1.45],
      Marca.nuca => const [3.5, 1.7, 2.35, 1.95],
    };
    final passo = 1 - math.exp(-dt * 2.6);
    _agora = [
      for (var i = 0; i < 4; i++) _agora[i] + (destino[i] - _agora[i]) * passo,
    ];
    final [giro, longe, altura, alvo] = _agora;
    _camera.lookAtFrom(
      v(math.sin(giro) * longe, altura, math.cos(giro) * longe),
      vm.Vector3(0, alvo + math.sin(tempo * 0.7) * 0.008, 0),
    );

    robo
      ..aplicarPose(poseTravado, 0)
      ..atualizar(
        tempo: tempo,
        calor: 0.1,
        carga: 0,
        escolhido: switch (marca) {
          Marca.motor => Grupo.motor,
          Marca.blindagem => Grupo.blindagem,
          _ => null,
        },
      )
      // Só uma brasa: é assim que ele estava quando você chegou.
      ..enfraquecerMotor(0.35 + 0.15 * math.sin(tempo * 1.6))
      ..brilhoDoVisor(0);
  }

  void _examinar(Marca qual) {
    som.tocar(Efeito.estalo, volume: 0.16, eco: 0.3);
    setState(() {
      marca = qual;
      vistas.add(qual);
    });
  }

  void _abrirPagina() {
    som
      ..tocar(Efeito.sino, volume: 0.2, eco: 0.9)
      ..musica(true, lenta: true);
    setState(() => lendo = true);
  }

  Future<void> _escolher() async {
    final contou = await perguntar(
      context,
      titulo: 'Ele está olhando para você.',
      texto: 'Ele não lembra de nada. Você, agora, lembra.',
      nao: 'DEIXAR ELE ESQUECER',
      sim: 'CONTAR A VERDADE',
      obrigatoria: true,
    );
    if (!mounted) return;
    finaisVistos |= contou ? finalContar : finalEsquecer;
    salvarProgresso();
    setState(() => escuro = true);
    await Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 900),
        pageBuilder: (_, _, _) =>
            Intro(tomadas: contou ? roteiroContar : roteiroEsquecer),
        transitionsBuilder: (_, animacao, _, filho) =>
            FadeTransition(opacity: animacao, child: filho),
      ),
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final tela = MediaQuery.sizeOf(context);
    final emPe = tela.width < tela.height;
    lente.projection = PerspectiveProjection(fovRadiansY: emPe ? 1.0 : 0.7);
    if (escuro) return const Scaffold(backgroundColor: Colors.black);
    return Scaffold(
      backgroundColor: const Color(0xFF05080A),
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (cenario != null)
            SceneView(cenario!.cena, onTick: (_, dt) => _aCadaQuadro(dt)),
          if (!lendo) SafeArea(child: _mesa()),
          if (lendo) ...[
            const ColoredBox(color: Color(0xD9020406)),
            SafeArea(
              child: Center(
                // Em telas baixas a página encolhe, e o botão aparece sempre.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: SizedBox(
                      width: math.min(460, tela.width - 40),
                      child: PaginaArrancada(aoContinuar: _escolher),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _mesa() => Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Titulo('A última autópsia', tamanho: 26),
        const SizedBox(height: 4),
        const Text(
          'A noite em que ele caiu.',
          style: TextStyle(color: Colors.white70),
        ),
        const SizedBox(height: 14),
        if (marca case final m?)
          Painel(
            larguraMaxima: 350,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Titulo(m.nome),
                const SizedBox(height: 6),
                if (m == Marca.nuca) ...[
                  const Rabisco('08', altura: 46, cor: corLuar),
                  const SizedBox(height: 8),
                ],
                Text(m.texto, style: const TextStyle(height: 1.45)),
              ],
            ),
          ),
        const Spacer(),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final m in Marca.values)
              Botao(
                m.nome,
                icone: vistas.contains(m) ? Icons.check : null,
                ligado: marca == m,
                aoTocar: () => _examinar(m),
              ),
            if (vistas.length == Marca.values.length)
              Botao('Comparar a letra', forte: true, aoTocar: _abrirPagina),
            Botao('Voltar', aoTocar: () => Navigator.of(context).pop()),
          ],
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// A PÁGINA ARRANCADA
// ---------------------------------------------------------------------------
class PaginaArrancada extends StatefulWidget {
  final VoidCallback aoContinuar;
  const PaginaArrancada({super.key, required this.aoContinuar});

  @override
  State<PaginaArrancada> createState() => _PaginaArrancadaState();
}

class _PaginaArrancadaState extends State<PaginaArrancada>
    with SingleTickerProviderStateMixin {
  // Cada linha espera a anterior. Um toque na página mostra tudo.
  static const _porLinha = 1.7;
  late final _leitura = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: ((_pagina.length + 2) * 1700).round()),
  )..forward();

  @override
  void dispose() {
    _leitura.dispose();
    super.dispose();
  }

  double _surge(int linha) =>
      ((_leitura.value * (_pagina.length + 2) * 1.7 - linha * _porLinha) / 0.9)
          .clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    const tinta = Color(0xFF2A2019);
    return ListenableBuilder(
      listenable: _leitura,
      builder: (context, _) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'A mesma letra, no seu caderno.\n'
              'Uma página que você não lembrava de ter arrancado.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, height: 1.5),
            ),
            const SizedBox(height: 18),
            GestureDetector(
              onTap: () => _leitura.value = 1,
              child: Transform.rotate(
                angle: -0.018,
                child: CustomPaint(
                  painter: _Papel(),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(46, 28, 28, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Opacity(
                          opacity: _surge(0),
                          child: const Rabisco(
                            '07 08 09',
                            altura: 42,
                            cor: tinta,
                          ),
                        ),
                        for (final (i, linha) in _pagina.indexed)
                          Padding(
                            padding: const EdgeInsets.only(top: 16),
                            child: Opacity(
                              opacity: _surge(i + 1),
                              child: Text(
                                linha,
                                style: const TextStyle(
                                  color: tinta,
                                  fontSize: 18,
                                  height: 1.45,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 26),
            Opacity(
              opacity: _surge(_pagina.length + 1),
              child: Botao(
                'Olhar para ele',
                forte: true,
                aoTocar: _surge(_pagina.length + 1) > 0.3
                    ? widget.aoContinuar
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Papel velho, rasgado do lado em que saiu do caderno.
class _Papel extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final sorteio = math.Random(8);
    final folha = Path()..moveTo(12, 0);
    folha
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(10, size.height);
    for (var y = size.height; y > 0; y -= 7) {
      folha.lineTo(4 + sorteio.nextDouble() * 13, y);
    }
    folha.close();
    canvas
      ..drawPath(
        folha.shift(const Offset(3, 7)),
        Paint()
          ..color = Colors.black
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      )
      ..drawPath(
        folha,
        Paint()
          ..shader = const RadialGradient(
            radius: 0.95,
            colors: [Color(0xFFDDCFAE), Color(0xFFC9B68D), Color(0xFF9C8458)],
            stops: [0, 0.65, 1],
          ).createShader(Offset.zero & size),
      )
      ..save()
      ..clipPath(folha);
    final pauta = Paint()..color = const Color(0x1F2A2019);
    for (var y = 40.0; y < size.height; y += 27) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), pauta);
    }
    canvas
      ..drawLine(
        const Offset(36, 0),
        Offset(36, size.height),
        Paint()..color = const Color(0x40A03A2A),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_Papel antigo) => false;
}

// Números feitos à mão. É a mesma "letra" na nuca e no caderno.
class Rabisco extends StatelessWidget {
  final String numeros;
  final double altura;
  final Color cor;
  const Rabisco(
    this.numeros, {
    super.key,
    required this.altura,
    required this.cor,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    label: numeros,
    child: CustomPaint(
      size: Size(altura * 0.62 * numeros.length, altura),
      painter: _Tracos(numeros, cor),
    ),
  );
}

class _Tracos extends CustomPainter {
  final String numeros;
  final Color cor;
  _Tracos(this.numeros, this.cor);

  @override
  void paint(Canvas canvas, Size size) {
    final caneta = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = size.height * 0.075
      ..color = cor;
    final largura = size.height * 0.62;
    for (final (i, letra) in numeros.characters.indexed) {
      canvas
        ..save()
        ..translate(i * largura, 0)
        ..scale(size.height)
        ..skew(-0.12, 0);
      final forma = _numero(letra);
      if (forma != null) {
        canvas.drawPath(forma, caneta..strokeWidth = 0.075);
      }
      canvas.restore();
    }
  }

  // Cada número cabe em uma caixa de 0,5 por 1.
  Path? _numero(String letra) => switch (letra) {
    '0' =>
      Path()
        ..moveTo(0.38, 0.12)
        ..cubicTo(0.14, 0.0, 0.08, 0.92, 0.32, 0.92)
        ..cubicTo(0.62, 0.92, 0.6, 0.08, 0.3, 0.1),
    '7' =>
      Path()
        ..moveTo(0.14, 0.14)
        ..lineTo(0.56, 0.1)
        ..quadraticBezierTo(0.36, 0.5, 0.32, 0.93)
        ..moveTo(0.24, 0.52)
        ..lineTo(0.52, 0.48),
    // O oito que não fecha em cima: é por ele que se reconhece a letra.
    '8' =>
      Path()
        ..moveTo(0.54, 0.14)
        ..cubicTo(0.3, 0.0, 0.08, 0.3, 0.34, 0.47)
        ..cubicTo(0.66, 0.68, 0.46, 0.96, 0.3, 0.92)
        ..cubicTo(0.06, 0.88, 0.16, 0.6, 0.36, 0.47)
        ..quadraticBezierTo(0.52, 0.36, 0.5, 0.24),
    '9' =>
      Path()
        ..moveTo(0.52, 0.18)
        ..cubicTo(0.3, 0.0, 0.1, 0.24, 0.2, 0.42)
        ..cubicTo(0.3, 0.58, 0.54, 0.42, 0.53, 0.16)
        ..quadraticBezierTo(0.54, 0.6, 0.38, 0.94),
    _ => null,
  };

  @override
  bool shouldRepaint(_Tracos antigo) =>
      antigo.numeros != numeros || antigo.cor != cor;
}
