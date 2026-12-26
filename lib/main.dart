import 'dart:math' as math;

import 'package:flutter_scene/scene.dart' hide Material;
import 'package:material_ui/material_ui.dart';

import 'arena.dart';
import 'caderno.dart';
import 'cenario.dart';
import 'estilo.dart';
import 'menu.dart';
import 'pecas.dart';
import 'progresso.dart';
import 'robo.dart' show corEnergia, poseDoSoco;
import 'robo3d.dart';
import 'som.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await carregarProgresso();
  runApp(const Jogo());
  som.preparar();
}

class Jogo extends StatelessWidget {
  const Jogo({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'O Perito',
    debugShowCheckedModeBanner: false,
    theme: tema,
    home: const Menu(),
  );
}

class Oficina extends StatefulWidget {
  const Oficina({super.key});

  @override
  State<Oficina> createState() => _OficinaState();
}

class _OficinaState extends State<Oficina> with SingleTickerProviderStateMixin {
  late final AnimationController soco = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  // A câmera que gira em volta do robô.
  final camera = OrbitCameraController(
    distance: 4.6,
    azimuth: 0.65,
    polar: 0.16,
    minDistance: 1.6,
    maxDistance: 7,
    minPolar: 0,
    maxPolar: 1.35,
  );

  Cenario? cenario;
  Robo3D? robo;

  // Medidores vão de 0 (vazio) até 1 (cheio). Só eles redesenham o painel.
  final calor = ValueNotifier(0.15);
  final carga = ValueNotifier(1.0);

  double tempo = 0;
  double separacao = 0;
  double separacaoAtual = 0;
  bool forcando = false;
  bool raioX = false;
  bool sensor = false;
  Grupo? escolhido;

  @override
  void initState() {
    super.initState();
    som.ambiente(Ambiente.oficina);
    _preparar();
  }

  Future<void> _preparar() async {
    await Scene.initializeStaticResources();
    if (!mounted) return;
    final novoCenario = Cenario();
    final novoRobo = Robo3D(montagem: montagemAtual);
    novoCenario.cena.add(novoRobo.raiz);
    camera.target = v(0, 1.12, 0);
    novoCenario.cena.add(
      Node(name: 'camera')
        ..addComponent(CameraComponent(activateOnMount: true))
        ..addComponent(camera),
    );
    setState(() {
      cenario = novoCenario;
      robo = novoRobo;
    });
  }

  // Vai para a arena e, na volta, mostra o robô com as peças novas.
  Future<void> _irParaArena() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const Arena()));
    if (!mounted) return;
    som.ambiente(Ambiente.oficina);
    cenario!.cena.remove(robo!.raiz);
    robo = Robo3D(montagem: montagemAtual)..raioX(raioX);
    cenario!.cena.add(robo!.raiz);
    setState(() {});
  }

  // Só as peças ganhas podem ser instaladas aqui. As outras trocas nascem de
  // uma investigação, na mesa de autópsia.
  List<int> _instalaveis(Grupo grupo) {
    bool premio(int i) => catalogo[grupo]![i].premioDe != null;
    final usandoPremio = premio(montagemAtual.opcao(grupo));
    return [
      for (final i in montagemAtual.alternativas(grupo, caderno.vencidos))
        if (usandoPremio || premio(i)) i,
    ];
  }

  void _instalar(Grupo grupo, int nova) {
    som.tocar(Efeito.confirmar);
    montagemAtual = montagemAtual.trocar(grupo, nova);
    salvarProgresso();
    cenario!.cena.remove(robo!.raiz);
    robo = Robo3D(montagem: montagemAtual)..raioX(raioX);
    cenario!.cena.add(robo!.raiz);
    setState(() {});
  }

  @override
  void dispose() {
    soco.dispose();
    calor.dispose();
    carga.dispose();
    super.dispose();
  }

  // Roda a cada quadro. "dt" é quanto tempo passou desde o anterior.
  void _aCadaQuadro(double dt) {
    dt = math.min(dt, 0.05);
    tempo += dt;

    // Forçar o motor esquenta e gasta. Parado, ele esfria e recarrega.
    calor.value = (calor.value + (forcando ? 0.2 : -0.09) * dt).clamp(0.12, 1);
    carga.value = (carga.value + (forcando ? -0.07 : 0.05) * dt).clamp(0, 1);
    if (carga.value == 0 && forcando) setState(() => forcando = false);

    // Chega aos poucos no valor do controle, em vez de pular.
    separacaoAtual += (separacao - separacaoAtual) * math.min(1, dt * 7);

    robo!
      ..aplicarPose(poseDoSoco(soco.value), (math.sin(tempo * 2.2) + 1) / 2)
      ..separar(separacaoAtual)
      ..atualizar(
        tempo: tempo,
        calor: calor.value,
        carga: carga.value,
        escolhido: escolhido,
      );
    cenario!.varrer(sensor, tempo);
  }

  // Cada soco esquenta um pouco e gasta carga.
  void _socar() {
    if (carga.value < 0.08) return;
    som.tocar(Efeito.vento, atraso: 0.28);
    soco.forward(from: 0);
    calor.value = math.min(1, calor.value + 0.12);
    carga.value -= 0.08;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF05080A),
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (cenario == null)
            const Center(child: CircularProgressIndicator(color: corEnergia))
          else
            CameraControls(
              controller: camera,
              child: SceneView(
                cenario!.cena,
                onTick: (_, dt) => _aCadaQuadro(dt),
              ),
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [_medidores(), const BotaoSom()],
                  ),
                  const Spacer(),
                  if (escolhido != null)
                    CartaoPeca(
                      montagemAtual.peca(escolhido!),
                      botoes: [
                        for (final i in _instalaveis(escolhido!))
                          Botao(
                            'Instalar ${catalogo[escolhido!]![i].nome}',
                            forte: true,
                            aoTocar: () => _instalar(escolhido!, i),
                          ),
                      ],
                    ),
                  const SizedBox(height: 12),
                  _controles(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _medidores() {
    return IgnorePointer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Medidor('CALOR', calor, corEnergia, const Color(0xFFFF3A12)),
          const SizedBox(height: 8),
          Medidor(
            'CARGA',
            carga,
            const Color(0xFFFF3030),
            const Color(0xFF5CFF9D),
          ),
          const SizedBox(height: 10),
          const Text(
            'Arraste para girar • role para aproximar',
            style: TextStyle(color: Colors.white54, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _controles() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final grupo in Grupo.values)
              Botao(
                montagemAtual.peca(grupo).nome,
                ligado: escolhido == grupo,
                aoTocar: () => setState(
                  () => escolhido = escolhido == grupo ? null : grupo,
                ),
              ),
          ],
        ),
        Row(
          children: [
            const Text('Separar peças'),
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Slider(
                  value: separacao,
                  onChanged: (valor) => setState(() => separacao = valor),
                ),
              ),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Botao(
              'Ir para a arena',
              forte: true,
              cor: corPerigo,
              aoTocar: cenario == null ? null : _irParaArena,
            ),
            Botao('Testar soco', aoTocar: _socar),
            Botao(
              'Forçar motor',
              ligado: forcando,
              aoTocar: () {
                if (!forcando) som.tocar(Efeito.motor);
                setState(() => forcando = !forcando);
              },
            ),
            Botao(
              'Raio X',
              ligado: raioX,
              aoTocar: () => setState(() {
                raioX = !raioX;
                robo?.raioX(raioX);
              }),
            ),
            Botao(
              'Sensor',
              ligado: sensor,
              aoTocar: () => setState(() => sensor = !sensor),
            ),
            Botao(
              'Caderno',
              icone: Icons.menu_book,
              aoTocar: () => abrirCaderno(context),
            ),
            Botao(
              'Menu',
              icone: Icons.arrow_back,
              aoTocar: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ],
    );
  }
}

// Uma barra que enche e muda de cor conforme o valor.
class Medidor extends StatelessWidget {
  final String nome;
  final ValueNotifier<double> valor;
  final Color corVazio;
  final Color corCheio;

  const Medidor(
    this.nome,
    this.valor,
    this.corVazio,
    this.corCheio, {
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: valor,
      builder: (context, agora, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(width: 58, child: Text(nome)),
          SizedBox(
            width: 150,
            child: LinearProgressIndicator(
              value: agora,
              minHeight: 8,
              color: Color.lerp(corVazio, corCheio, agora),
              backgroundColor: Colors.white12,
            ),
          ),
          const SizedBox(width: 10),
          Text('${(agora * 100).round()}%'),
        ],
      ),
    );
  }
}

// O cartão que explica a peça escolhida.
class CartaoPeca extends StatelessWidget {
  final Peca peca;
  final List<Widget> botoes;

  const CartaoPeca(this.peca, {super.key, this.botoes = const []});

  @override
  Widget build(BuildContext context) {
    return Painel(
      larguraMaxima: 350,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Titulo(peca.nome),
          const SizedBox(height: 4),
          Text(peca.funcao),
          const SizedBox(height: 8),
          Text(
            '+ ${peca.ganho}',
            style: const TextStyle(color: Color(0xFF5CFF9D)),
          ),
          Text(
            '- ${peca.custo}',
            style: const TextStyle(color: Color(0xFFFF8A6A)),
          ),
          if (botoes.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: botoes),
          ],
        ],
      ),
    );
  }
}
