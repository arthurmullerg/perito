import 'dart:math' as math;

import 'package:flutter_scene/scene.dart' hide Material;
import 'package:material_ui/material_ui.dart';

import 'arena.dart' show poseDe;
import 'caderno.dart';
import 'estilo.dart';
import 'cenario.dart';
import 'luta.dart';
import 'pecas.dart';
import 'rivais.dart';
import 'robo.dart' show Pose, corEnergia, guarda;
import 'robo3d.dart';
import 'som.dart';

// ---------------------------------------------------------------------------
// 1. O GRAVADOR: refaz a luta e anota tudo
//    Como não existe sorte, refazer dá exatamente a mesma luta.
// ---------------------------------------------------------------------------
class Gravacao {
  final Ficha ficha;
  final Ficha dele;
  late final Luta fim;

  static const intervalo = 0.1; // uma anotação a cada décimo de segundo
  final List<double> calor = [];
  final List<double> nucleo = [];
  final List<double> golpes = []; // quando o seu robô foi atingido
  final List<(double, Golpe)> meus = []; // cada golpe que o seu robô deu
  final List<(double, double)> travadas = []; // começo e fim de cada uma

  Gravacao(this.ficha, this.dele) {
    final luta = Luta(minha: ficha, dele: dele);
    double? inicioDaTravada;
    var proxima = 0.0;
    var dados = 0;
    while (!luta.acabou) {
      luta.avancar(Luta.passo);
      final total = luta.eu.usados.values.fold(0, (a, b) => a + b);
      if (total > dados) {
        dados = total;
        meus.add((luta.tempo, luta.eu.golpe));
      }
      for (final n in luta.novidades) {
        if (n.quem != luta.eu) continue;
        if (n.tipo == Tipo.acertou) golpes.add(luta.tempo);
        if (n.tipo == Tipo.travou) inicioDaTravada = luta.tempo;
        if (n.tipo == Tipo.voltou || n.tipo == Tipo.fim) {
          if (inicioDaTravada != null) {
            travadas.add((inicioDaTravada, luta.tempo));
            inicioDaTravada = null;
          }
        }
      }
      luta.novidades.clear();
      if (luta.tempo >= proxima) {
        calor.add(luta.eu.calor);
        nucleo.add(luta.eu.nucleo / ficha.nucleo);
        proxima += intervalo;
      }
    }
    fim = luta;
  }

  double get duracao => fim.tempo;

  // O golpe que o seu robô estava dando nesse instante, se havia algum.
  String? golpeEm(double tempo) {
    for (final (comeco, golpe) in meus) {
      if (tempo >= comeco && tempo < comeco + golpe.duracao) return golpe.name;
    }
    return null;
  }

  // Volta para qualquer instante: refaz a luta do começo até ali.
  Lutador em(double tempo) {
    if (tempo >= duracao) return fim.eu;
    return (Luta(minha: ficha, dele: dele)..avancar(tempo)).eu;
  }
}

// ---------------------------------------------------------------------------
// 2. AS PISTAS: contam o que se vê na peça, nunca quem é o culpado
// ---------------------------------------------------------------------------
String pista(Grupo grupo, Luta fim, Montagem montagem) {
  final eu = fim.eu;
  final travou = eu.vezesQueTravou;
  final vezes = travou == 1 ? '1 vez' : '$travou vezes';
  switch (grupo) {
    case Grupo.motor:
      return travou > 0
          ? 'Queimado por dentro. Passou do limite $vezes e parou de responder. '
                'Quente demais, o robô se poupou em ${eu.poupados} jabs.'
          : 'Sem marcas de queimado. Trabalhou dentro do limite.';
    case Grupo.bateria:
      final resto = (eu.carga / eu.ficha.carga * 100).round();
      return resto == 0
          ? 'Completamente vazia. Os últimos golpes saíram sem reserva.'
          : 'Ainda tem $resto% de carga guardada.';
    case Grupo.blindagem:
      final perdidas = '${eu.placasPerdidas} de 4 placas arrancadas.';
      return travou > 0 && montagem.opcao(Grupo.blindagem) == 0
          ? '$perdidas O lado de dentro está mais chamuscado que o de fora.'
          : '$perdidas Só há marcas de pancada, do lado de fora.';
    case Grupo.bracos:
      return 'Acertou ${eu.golpesCertos} de ${eu.golpesDados} golpes e causou '
          '${fim.rival.danoTotal.round()} de dano na ${fim.rival.ficha.nome}. '
          '${fim.rival.bloqueios > 0 ? 'Nos braços dela, ${fim.rival.bloqueios == 1 ? 'parou 1' : 'pararam ${fim.rival.bloqueios}'}. ' : ''}'
          'Diretos: ${eu.usados[Golpe.direto]}. Jabs: ${eu.usados[Golpe.jab]}. '
          'Ganchos: ${eu.usados[Golpe.gancho]}. '
          'Uppers: ${eu.usados[Golpe.upper]}.'
          '${eu.usados[Golpe.martelada]! > 0 ? ' Marteladas: '
                    '${eu.usados[Golpe.martelada]}.' : ''}';
    case Grupo.sensores:
      return travou > 0
          ? 'Inteiros. Viram os golpes chegando, mas o corpo não obedeceu.'
          : 'Inteiros. Avisaram a hora de se cobrir ${eu.bloqueios == 1 ? '1 vez' : '${eu.bloqueios} vezes'}.';
  }
}

// ---------------------------------------------------------------------------
// 3. A MESA
// ---------------------------------------------------------------------------
class Autopsia extends StatefulWidget {
  final Montagem montagem;

  const Autopsia({super.key, required this.montagem});

  @override
  State<Autopsia> createState() => _AutopsiaState();
}

class _AutopsiaState extends State<Autopsia> {
  final cenario = Cenario();
  late final robo = Robo3D(montagem: widget.montagem);
  late final gravacao = Gravacao(
    widget.montagem.ficha,
    rivais[rivalAtual].ficha,
  );
  final camera = OrbitCameraController(
    target: v(0, 0.75, 0),
    distance: 5.2,
    azimuth: 0.6,
    polar: 0.2,
    minDistance: 1.6,
    maxDistance: 7,
    minPolar: 0,
    maxPolar: 1.35,
  );

  // O instante da luta que está na mesa.
  late final instante = ValueNotifier(gravacao.duracao);
  late Lutador lutador = gravacao.fim.eu;

  double tempo = 0;
  double abertura = 0;
  Pose _pose = guarda;
  bool tocando = false;
  bool raioX = false;
  bool aberto = false;
  Grupo? escolhido;

  @override
  void initState() {
    super.initState();
    som.ambiente(Ambiente.oficina);
    cenario.cena
      ..add(robo.raiz)
      ..add(
        Node(name: 'camera')
          ..addComponent(CameraComponent(activateOnMount: true))
          ..addComponent(camera),
      );
  }

  @override
  void dispose() {
    instante.dispose();
    super.dispose();
  }

  void _irPara(double novo) {
    instante.value = novo.clamp(0, gravacao.duracao);
    lutador = gravacao.em(instante.value);
  }

  void _tocarOuPausar() {
    if (!tocando && instante.value >= gravacao.duracao) _irPara(0);
    setState(() => tocando = !tocando);
  }

  void _aCadaQuadro(double dt) {
    dt = math.min(dt, 0.05);
    tempo += dt;
    if (tocando) {
      _irPara(instante.value + dt);
      if (instante.value >= gravacao.duracao) setState(() => tocando = false);
    }

    abertura += ((aberto ? 0.7 : 0) - abertura) * math.min(1, dt * 6);
    _pose = Pose.misturar(_pose, poseDe(lutador), math.min(1, dt * 16));
    robo
      ..aplicarPose(_pose, 0)
      ..separar(abertura)
      ..amassar(1 - lutador.blindagem / lutador.ficha.blindagem)
      ..mostrarPerdas(
        placas: lutador.placasPerdidas,
        semBraco: lutador.perdeuBraco,
      )
      ..atualizar(
        tempo: tempo,
        calor: lutador.calor,
        carga: lutador.carga / lutador.ficha.carga,
        escolhido: escolhido,
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF05080A),
      body: Stack(
        fit: StackFit.expand,
        children: [
          CameraControls(
            controller: camera,
            child: SceneView(cenario.cena, onTick: (_, dt) => _aCadaQuadro(dt)),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const IgnorePointer(
                    child: Titulo('Mesa de autópsia', tamanho: 26),
                  ),
                  const SizedBox(height: 4),
                  if (escolhido == null)
                    const IgnorePointer(
                      child: Text(
                        'O que quebrou nem sempre é o que causou a derrota.\n'
                        'Volte no tempo e examine as peças.',
                        style: TextStyle(color: Colors.white70),
                      ),
                    )
                  else
                    const SizedBox(height: 4),
                  Expanded(
                    child: escolhido == null
                        ? const SizedBox()
                        : Align(
                            alignment: Alignment.topLeft,
                            child: SingleChildScrollView(
                              child: _cartao(escolhido!),
                            ),
                          ),
                  ),
                  _ferramentas(),
                  const SizedBox(height: 8),
                  ListenableBuilder(
                    listenable: instante,
                    builder: (context, _) => LinhaDoTempo(
                      gravacao: gravacao,
                      instante: instante.value,
                      aoMover: (novo) {
                        if (tocando) setState(() => tocando = false);
                        _irPara(novo);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ferramentas() {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        for (final grupo in Grupo.values)
          Botao(
            widget.montagem.peca(grupo).nome,
            ligado: escolhido == grupo,
            aoTocar: () =>
                setState(() => escolhido = escolhido == grupo ? null : grupo),
          ),
        Botao(
          'Abrir robô',
          ligado: aberto,
          aoTocar: () => setState(() => aberto = !aberto),
        ),
        Botao(
          'Raio X',
          ligado: raioX,
          aoTocar: () => setState(() {
            raioX = !raioX;
            robo.raioX(raioX);
          }),
        ),
        Botao(
          tocando ? 'Pausar' : 'Rever a luta',
          icone: tocando ? Icons.pause : Icons.play_arrow,
          aoTocar: _tocarOuPausar,
        ),
        Botao(
          'Caderno',
          icone: Icons.menu_book,
          aoTocar: () => abrirCaderno(context),
        ),
      ],
    );
  }

  // Mostra a pista da peça e deixa acusar.
  Widget _cartao(Grupo grupo) {
    final outras = widget.montagem.alternativas(grupo, caderno.vencidos);
    return Painel(
      larguraMaxima: 360,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Titulo(widget.montagem.peca(grupo).nome),
          const SizedBox(height: 4),
          Text(pista(grupo, gravacao.fim, widget.montagem)),
          const Divider(height: 22),
          if (outras.isEmpty)
            const Text(
              'Ainda não há outra peça para pôr no lugar.',
              style: TextStyle(color: Colors.white70),
            )
          else
            for (final nova in outras) _troca(grupo, nova),
        ],
      ),
    );
  }

  // Uma peça que pode entrar no lugar, com o botão de acusar.
  Widget _troca(Grupo grupo, int nova) {
    final peca = catalogo[grupo]![nova];
    final repetida = caderno.jaTestou(
      widget.montagem.trocar(grupo, nova),
      rivalAtual,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('No lugar entra: ${peca.nome}'),
          Text(
            '+ ${peca.ganho}',
            style: const TextStyle(color: Color(0xFF5CFF9D)),
          ),
          Text(
            '- ${peca.custo}',
            style: const TextStyle(color: Color(0xFFFF8A6A)),
          ),
          if (repetida != null)
            Text(
              'No caderno: essa montagem já '
              '${repetida.venceu ? 'venceu' : 'perdeu'} '
              'na luta ${repetida.numero}.',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          const SizedBox(height: 8),
          Botao(
            'Foi esta! Trocar e lutar',
            forte: true,
            aoTocar: () => Navigator.of(context).pop((grupo, nova)),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 4. A LINHA DO TEMPO: calor e núcleo, um embaixo do outro
// ---------------------------------------------------------------------------
class LinhaDoTempo extends StatelessWidget {
  final Gravacao gravacao;
  final double instante;
  final ValueChanged<double> aoMover;

  const LinhaDoTempo({
    super.key,
    required this.gravacao,
    required this.instante,
    required this.aoMover,
  });

  static const margem = 58.0; // espaço para os nomes, à esquerda

  @override
  Widget build(BuildContext context) {
    final i = (instante / Gravacao.intervalo).floor().clamp(
      0,
      gravacao.calor.length - 1,
    );
    final calor = (gravacao.calor[i] * 100).round();
    final nucleo = instante >= gravacao.duracao
        ? 0
        : (gravacao.nucleo[i] * 100).round();

    final golpe = gravacao.golpeEm(instante);

    return Painel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${instante.toStringAsFixed(1).replaceAll('.', ',')} s  •  '
            'calor $calor%  •  núcleo $nucleo%'
            '${golpe == null ? '' : '  •  $golpe'}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, espaco) {
              final largura = espaco.maxWidth - margem;
              void mover(Offset ponto) =>
                  aoMover((ponto.dx - margem) / largura * gravacao.duracao);
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => mover(d.localPosition),
                onHorizontalDragUpdate: (d) => mover(d.localPosition),
                child: CustomPaint(
                  size: Size(espaco.maxWidth, 104),
                  painter: _GraficoPainter(gravacao, instante),
                ),
              );
            },
          ),
          const SizedBox(height: 4),
          const Wrap(
            spacing: 14,
            children: [
              _Legenda(cor: _corTravado, texto: 'motor travado'),
              _Legenda(cor: Colors.white, texto: 'golpe recebido', fina: true),
              Text(
                'Arraste para voltar no tempo',
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

const _corTravado = Color(0x66E5484D);

class _Legenda extends StatelessWidget {
  final Color cor;
  final String texto;
  final bool fina;

  const _Legenda({required this.cor, required this.texto, this.fina = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: fina ? 2 : 12, height: 10, color: cor),
        const SizedBox(width: 6),
        Text(
          texto,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ],
    );
  }
}

class _GraficoPainter extends CustomPainter {
  final Gravacao gravacao;
  final double instante;

  _GraficoPainter(this.gravacao, this.instante);

  static const alturaFaixa = 38.0;
  static const topoCalor = 2.0;
  static const topoNucleo = 48.0;

  @override
  void paint(Canvas canvas, Size size) {
    const margem = LinhaDoTempo.margem;
    final largura = size.width - margem;
    double x(double tempo) => margem + tempo / gravacao.duracao * largura;

    // Faixas vermelhas: o motor estava travado.
    for (final (comeco, fim) in gravacao.travadas) {
      canvas.drawRect(
        Rect.fromLTRB(x(comeco), topoCalor, x(fim), topoNucleo + alturaFaixa),
        Paint()..color = _corTravado,
      );
    }

    _faixa(canvas, size, 'Calor', gravacao.calor, topoCalor, corEnergia, x);
    _faixa(
      canvas,
      size,
      'Núcleo',
      gravacao.nucleo,
      topoNucleo,
      const Color(0xFF4FB8E8),
      x,
    );

    // Tracinhos: cada golpe que o seu robô levou.
    final traco = Paint()
      ..color = Colors.white
      ..strokeWidth = 2;
    for (final golpe in gravacao.golpes) {
      canvas.drawLine(Offset(x(golpe), 92), Offset(x(golpe), 102), traco);
    }

    // O cursor do instante escolhido.
    final cursor = x(instante);
    canvas.drawLine(
      Offset(cursor, 0),
      Offset(cursor, size.height),
      Paint()
        ..color = Colors.white70
        ..strokeWidth = 1,
    );
    canvas.drawCircle(Offset(cursor, 0), 5, Paint()..color = Colors.white);
  }

  void _faixa(
    Canvas canvas,
    Size size,
    String nome,
    List<double> valores,
    double topo,
    Color cor,
    double Function(double) x,
  ) {
    final grade = Paint()..color = Colors.white12;
    for (final y in [topo, topo + alturaFaixa]) {
      canvas.drawLine(
        Offset(LinhaDoTempo.margem, y),
        Offset(size.width, y),
        grade,
      );
    }
    TextPainter(
        text: TextSpan(
          text: nome,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
        textDirection: TextDirection.ltr,
      )
      ..layout()
      ..paint(canvas, Offset(0, topo + alturaFaixa / 2 - 8));

    final linha = Path();
    for (var i = 0; i < valores.length; i++) {
      final ponto = Offset(
        x(math.min(i * Gravacao.intervalo, gravacao.duracao)),
        topo + alturaFaixa * (1 - valores[i].clamp(0, 1)),
      );
      i == 0
          ? linha.moveTo(ponto.dx, ponto.dy)
          : linha.lineTo(ponto.dx, ponto.dy);
    }
    canvas.drawPath(
      linha,
      Paint()
        ..color = cor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _GraficoPainter antigo) =>
      antigo.instante != instante || antigo.gravacao != gravacao;
}
