import 'dart:math' as math;

import 'package:flutter_scene/scene.dart' hide Material;
import 'package:material_ui/material_ui.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'autopsia.dart';
import 'caderno.dart';
import 'cenario.dart';
import 'desfecho.dart';
import 'estilo.dart';
import 'historia.dart';
import 'luta.dart';
import 'pecas.dart';
import 'progresso.dart';
import 'rivais.dart';
import 'ritmo.dart';
import 'robo.dart';
import 'robo3d.dart';
import 'som.dart';

// --- Poses que só existem na luta ------------------------------------------
const poseAtingido = Pose(
  tronco: -0.38,
  ombro: 0.25,
  cotovelo: -1.1,
  avanco: -26,
);
const poseDesvio = Pose(
  tronco: -0.55,
  ombro: -0.2,
  cotovelo: -2.0,
  avanco: -34,
);
const poseBloqueio = Pose(
  tronco: 0.16,
  ombro: -1.0,
  cotovelo: -2.15,
  avanco: -10,
  ombroEsq: -1.0,
  cotoveloEsq: -2.15,
);
const poseTravado = Pose(
  tronco: 0.42,
  ombro: -0.35,
  cotovelo: -0.25,
  avanco: 0,
);

// Quem levou a Martelada: a cabeça e o corpo descem de uma vez.
const poseEsmagado = Pose(
  tronco: 0.8,
  ombro: 0.35,
  cotovelo: -0.5,
  avanco: -8,
  ombroEsq: 0.3,
  cotoveloEsq: -0.5,
);

// Escolhe a pose certa para o que o lutador está fazendo.
Pose poseDe(Lutador lutador) {
  final t = lutador.tempoNoEstado;
  // Sobe rápido até 1 e volta devagar para 0.
  double pulso(double total) =>
      math.sin(math.pi * math.pow((t / total).clamp(0, 1), 0.6));

  return switch (lutador.estado) {
    Estado.guarda => guarda,
    Estado.socando => _poseDoSocando(lutador),
    Estado.atingido => Pose.misturar(
      guarda,
      poseAtingido,
      // Quanto mais forte a pancada, mais o corpo vai para trás.
      pulso(lutador.atordoado) * (0.55 + lutador.atordoado * 0.9),
    ),
    Estado.desviando => Pose.misturar(guarda, poseDesvio, pulso(duracaoDesvio)),
    Estado.bloqueando => poseBloqueio,
    Estado.travado || Estado.caido => poseTravado,
  };
}

// Cada golpe tem a sua animação.
Pose _poseDoSocando(Lutador lutador) {
  final golpe = lutador.golpe;
  final t = (lutador.tempoNoEstado / golpe.duracao).clamp(0.0, 1.0);
  final chega = golpe.impacto / golpe.duracao;
  return switch (golpe) {
    Golpe.direto => poseDoSoco(t),
    Golpe.jab when lutador.perdeuBraco => poseDoGolpe(
      jabDireitoArmado,
      jabDireitoImpacto,
      t,
      chega,
    ),
    Golpe.jab => poseDoGolpe(jabArmado, jabImpacto, t, chega),
    Golpe.gancho => poseDoGolpe(ganchoArmado, ganchoImpacto, t, chega),
    Golpe.upper => poseDoGolpe(upperArmado, upperImpacto, t, chega),
    Golpe.martelada => poseDoGolpe(marteladaArmada, marteladaImpacto, t, chega),
  };
}

// Junta o que a tela precisa saber de cada lutador.
class RoboNaArena {
  final Lutador lutador;
  final Robo3D robo;
  final lugar = Node(name: 'lugar');
  final double lado; // -1 = esquerda, 1 = direita
  final vm.Vector3 escala;
  Pose _pose = guarda;
  double _esmagado = 0; // 1 = acabou de levar uma Martelada
  double _longe = 1; // 0 = perto para bater, 1 = estudando o rival

  RoboNaArena(this.lutador, this.robo, this.lado, {vm.Vector3? escala})
    : escala = escala ?? vm.Vector3.all(1) {
    lugar.scale = this.escala;
    lugar.add(robo.raiz);
    mostrar(0, 0);
  }

  void esmagar() => _esmagado = 1;

  // "trocando" é quando algum dos dois está batendo: eles chegam perto.
  void mostrar(double tempo, double dt, {bool trocando = false}) {
    final t = lutador.tempoNoEstado;
    final alvo = poseDe(lutador);
    // O soco é exato; as outras poses chegam suavemente.
    // No começo do soco há uma mistura curta, para emendar sem dar um pulo.
    final suave = lutador.estado == Estado.socando && t > 0.08
        ? 1.0
        : math.min(1, dt * 16);
    _pose = Pose.misturar(_pose, alvo, suave.toDouble());
    // Dobra na hora e se levanta devagar.
    _esmagado = math.max(0, _esmagado - dt * 1.1);
    final dobra = lutador.estado == Estado.caido
        ? 0.0
        : Curves.easeInOut.transform(math.min(1, _esmagado * 1.6));
    robo.aplicarPose(
      Pose.misturar(_pose, poseEsmagado, dobra),
      (math.sin(tempo * 2.4 + lado) + 1) / 2,
    );

    // Quem perde cai de costas.
    final queda = lutador.estado == Estado.caido
        ? Curves.bounceOut.transform((t / 1.1).clamp(0, 1))
        : 0.0;
    // Entra rápido para bater e sai devagar. Travado, não sai do lugar.
    final parado =
        lutador.estado == Estado.travado || lutador.estado == Estado.caido;
    final antes = _longe;
    if (trocando) {
      _longe = math.max(0, _longe - dt * 6);
    } else if (!parado) {
      _longe = math.min(1, _longe + dt * 1.4);
    }
    final pressa = dt == 0 ? 0.0 : ((_longe - antes) / dt).abs().clamp(0, 1.5);
    robo.andar(tempo * 5 + lado, parado ? 0 : 0.45 + pressa * 0.5);
    lugar
      ..position = v(
        lado * (0.78 + _longe * 0.2 + queda * 0.25),
        queda * 0.3,
        0,
      )
      ..rotation =
          vm.Quaternion.axisAngle(v(0, 1, 0), -lado * math.pi / 2) *
          vm.Quaternion.axisAngle(v(1, 0, 0), -queda * math.pi / 2);

    final travado = lutador.estado == Estado.travado;
    robo
      ..amassar(1 - lutador.blindagem / lutador.ficha.blindagem)
      ..atualizar(
        tempo: tempo,
        calor: travado ? 1 : lutador.calor,
        carga: lutador.carga / lutador.ficha.carga,
        escolhido: null,
      );
    if (lutador.estado == Estado.caido) robo.desligar();
  }
}

// Uma peça arrancada: voa, bate no chão e para.
class Destroco {
  final Node no;
  final vm.Vector3 velocidade;
  final vm.Vector3 eixo;
  double _giro = 7;

  Destroco(this.no, this.velocidade, this.eixo);

  void mover(double dt) {
    if (_giro == 0) return;
    velocidade.y -= 9.8 * dt;
    var p = no.position + velocidade * dt;
    if (p.y < 0.09) {
      p = v(p.x, 0.09, p.z);
      velocidade
        ..y = velocidade.y.abs() * 0.35
        ..x *= 0.6
        ..z *= 0.6;
      _giro *= 0.5;
      if (velocidade.length < 0.35) _giro = 0;
    }
    no
      ..position = p
      ..rotation = vm.Quaternion.axisAngle(eixo, _giro * dt) * no.rotation;
  }
}

// ---------------------------------------------------------------------------
// A TELA DA ARENA
// ---------------------------------------------------------------------------
class Arena extends StatefulWidget {
  const Arena({super.key});

  @override
  State<Arena> createState() => _ArenaState();
}

class _ArenaState extends State<Arena> {
  final cenario = Cenario(arena: true);
  Ritmo get _ritmo => cenario.fundicao!.plateia.ritmo;
  final faiscas = Faiscas();
  final camera = OrbitCameraController(
    target: v(0, 1.4, 0),
    distance: 4.9,
    polar: 0.14,
    minDistance: 2.4,
    maxDistance: 5.4,
    minPolar: 0,
    maxPolar: 1.2,
  );

  // A lente abre mais no celular em pé, para caber os dois robôs.
  final lente = CameraComponent(activateOnMount: true);

  // Avisa o painel para se redesenhar a cada quadro.
  final quadro = ValueNotifier(0);

  late Luta luta;
  late RoboNaArena eu;
  late RoboNaArena rival;
  final List<Destroco> destrocos = [];

  // Os dois rodeiam o centro. Tudo o que é da luta gira junto com o ringue.
  final ringue = Node(name: 'ringue');
  double giro = 0;
  vm.Vector3 noRingue(double x, double y, double z) {
    final c = math.cos(giro), n = math.sin(giro);
    return v(x * c + z * n, y, z * c - x * n);
  }

  double tempo = 0;
  double preparacao = 0;
  double pausaDoGolpe = 0;
  double tremor = 0;

  // A Martelada tem câmera lenta e a lente fecha em cima dos dois.
  bool martelando = false;
  double foco = 0;
  double abertura = 0.785;
  // Com a tela em pé não sobra lado: a lente abre, para o punho caber.
  double get _aperto => abertura > 1 ? -0.18 : 0.1;
  void _ajustarLente() => lente.projection = PerspectiveProjection(
    fovRadiansY: abertura * (1 - _aperto * Curves.easeInOut.transform(foco)),
  );

  // O golpe especial que está no ar, se houver.
  Lutador? get _marteleiro {
    for (final l in [luta.eu, luta.rival]) {
      if (l.estado == Estado.socando &&
          l.golpe == Golpe.martelada &&
          l.tempoNoEstado < l.golpe.impacto + 0.15) {
        return l;
      }
    }
    return null;
  }

  String narracao = '';

  // A última peça que você acusou, e o nome dela.
  String? acusada;

  // O que esta vitória trouxe de novo.
  Fragmento? achado;
  Peca? premio;

  @override
  void initState() {
    super.initState();
    som.ambiente(null); // na luta, só golpes e plateia
    cenario.cena
      ..add(faiscas.no)
      ..add(ringue)
      ..add(
        Node(name: 'camera')
          ..addComponent(lente)
          ..addComponent(camera),
      );
    _montar();
  }

  void _montar() {
    final adversario = rivais[rivalAtual];
    achado = null;
    premio = null;
    luta = Luta(minha: montagemAtual.ficha, dele: adversario.ficha);
    eu = RoboNaArena(luta.eu, Robo3D(montagem: montagemAtual), -1);
    rival = RoboNaArena(
      luta.rival,
      Robo3D.doRival(adversario),
      1,
      escala: v(adversario.largura, adversario.altura, adversario.largura),
    );
    ringue
      ..add(eu.lugar)
      ..add(rival.lugar);
    preparacao = 2;
    _ritmo.mudar(Animo.quieta);
    narracao =
        '${luta.eu.ficha.nome} contra ${adversario.nome}\n${adversario.chegada}';
  }

  // Abre a mesa. Se você trocar uma peça, volta direto para uma nova luta.
  Future<void> _investigar() async {
    final culpado = await Navigator.of(context).push<(Grupo, int)>(
      MaterialPageRoute(builder: (_) => Autopsia(montagem: montagemAtual)),
    );
    if (!mounted) return;
    som.ambiente(null); // na luta, só golpes e plateia
    if (culpado == null) return;
    final (grupo, nova) = culpado;
    acusada = montagemAtual.peca(grupo).nome;
    montagemAtual = montagemAtual.trocar(grupo, nova);
    salvarProgresso();
    _recomecar();
  }

  // Venceu todos: falta só entender a primeira queda.
  bool saindo = false;

  Future<void> _ultimaAutopsia() async {
    final viu = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const Desfecho()));
    if (!mounted) return;
    if (viu != true) {
      som
        ..ambiente(null)
        ..musica(false);
      return;
    }
    setState(() => saindo = true);
    Navigator.of(context).pop();
  }

  void _proximoRival() {
    rivalAtual++;
    salvarProgresso();
    acusada = null;
    _recomecar();
  }

  void _pecasOriginais() {
    montagemAtual = const Montagem();
    salvarProgresso();
    acusada = null;
    _recomecar();
  }

  // Compara o seu palpite com o que a nova luta mostrou.
  String? get _veredito {
    if (acusada == null) return null;
    return luta.vencedor == luta.eu
        ? 'Caso resolvido! Sem a peça "$acusada", seu robô venceu.'
        : 'Tirar a peça "$acusada" não bastou. Investigue de novo.';
  }

  void _recomecar() {
    ringue
      ..remove(eu.lugar)
      ..remove(rival.lugar);
    for (final d in destrocos) {
      cenario.cena.remove(d.no);
    }
    destrocos.clear();
    setState(_montar);
  }

  @override
  void dispose() {
    quadro.dispose();
    super.dispose();
  }

  void _aCadaQuadro(double dt) {
    dt = math.min(dt, 0.05);
    tempo += dt;
    final acabouAntes = luta.acabou;

    if (preparacao > 0) {
      preparacao -= dt;
    } else if (pausaDoGolpe > 0) {
      // Congela por um instante na pancada: é isso que dá peso.
      pausaDoGolpe -= dt;
    } else {
      // Câmera lenta logo depois do nocaute.
      final caindo =
          luta.acabou && luta.outro(luta.vencedor!).tempoNoEstado < 0.6;
      final quem = _marteleiro;
      final descendo =
          quem != null &&
          quem.tempoNoEstado > quem.golpe.impacto - 0.45 &&
          quem.tempoNoEstado < quem.golpe.impacto;
      luta.avancar(caindo || descendo ? dt * 0.35 : dt);
    }

    // O punho subiu: a fábrica inteira prende a respiração.
    final agora = _marteleiro != null;
    if (agora && !martelando) {
      _ritmo.calar(2.6);
      som.tocar(Efeito.rangido, volume: 0.35, eco: 0.3);
    }
    martelando = agora;
    foco = (foco + dt * (agora ? 1.6 : -1.2)).clamp(0.0, 1.0);
    _ajustarLente();

    for (final n in luta.novidades) {
      _reagir(n);
    }
    luta.novidades.clear();

    final trocando =
        luta.acabou ||
        luta.eu.estado == Estado.socando ||
        luta.rival.estado == Estado.socando;
    eu.mostrar(tempo, dt, trocando: trocando);
    rival.mostrar(tempo, dt, trocando: trocando);

    // Rodeiam enquanto se estudam e quase param na hora do soco.
    final rodar = luta.acabou || preparacao > 0
        ? 0.0
        : dt * (trocando ? 0.05 : 0.22);
    giro += rodar;
    ringue.rotation = vm.Quaternion.axisAngle(v(0, 1, 0), giro);
    cenario.refletores.rotation = ringue.rotation;
    for (final d in destrocos) {
      d.mover(dt);
    }
    faiscas.atualizar(dt);
    // A plateia aperta o ritmo conforme alguém chega perto de cair.
    if (preparacao <= 0 && !luta.acabou) _ritmo.mudar(Animo.torcendo);
    double resta(Lutador l) => l.nucleo / l.ficha.nucleo;
    _ritmo.tensao = 1 - math.min(resta(luta.eu), resta(luta.rival));
    final batidas = cenario.fundicao!.viver(
      dt,
      calor: math.max(luta.eu.calor, luta.rival.calor),
    );
    for (final b in batidas) {
      som.baterJuntos(forca: b.forca, punho: b.punho);
    }

    // A câmera passeia devagar e treme nas pancadas.
    camera.orbitBy(math.sin(tempo * 0.25) * 0.045 * dt + rodar, 0);
    tremor = math.max(0, tremor - dt * 4);
    camera.target = v(
      math.sin(tempo * 61) * 0.035 * tremor,
      // Sobe um pouco na Martelada, para o punho erguido caber na tela.
      1.4 + 0.3 * foco + math.sin(tempo * 47) * 0.035 * tremor,
      0,
    );

    quadro.value++;
    if (luta.acabou && !acabouAntes) {
      final antes = fragmentos(caderno).length;
      final jaVencido = caderno.vencidos.contains(rivalAtual);
      caderno.anotar(montagemAtual, luta, rivalAtual);
      final agora = fragmentos(caderno);
      if (agora.length > antes) achado = agora.last;
      if (!jaVencido && caderno.vencidos.contains(rivalAtual)) {
        premio = [for (final opcoes in catalogo.values) ...opcoes]
            .firstWhere((p) => p.premioDe == rivalAtual);
      }
      salvarProgresso();
      setState(() {});
    }
  }

  // Transforma cada acontecimento em algo que se vê.
  void _reagir(Acontecimento n) {
    final alvo = n.quem == luta.eu ? eu : rival;
    final nome = n.quem.ficha.nome;
    // O som vem do lado de quem sofreu a ação.
    final lado = alvo.lado * 0.35;
    switch (n.tipo) {
      case Tipo.acertou:
        faiscas.estourar(noRingue(alvo.lado * 0.5, 1.68, 0));
        final golpe = luta.outro(n.quem).golpe;
        // Golpe mais forte congela e treme mais.
        pausaDoGolpe = 0.07 * golpe.dano;
        tremor = golpe.dano;
        cenario.fundicao!.golpe(golpe.dano);
        som.tocar(switch (golpe) {
          Golpe.jab => Efeito.jab,
          Golpe.direto => Efeito.direto,
          Golpe.gancho || Golpe.upper => Efeito.gancho,
          Golpe.martelada => Efeito.martelada,
        }, lado: lado);
        if (golpe == Golpe.martelada) alvo.esmagar();
        narracao = switch (golpe) {
          Golpe.martelada => 'MARTELADA! $nome quase vai ao chão',
          _ when n.quem.estado == Estado.travado =>
            '$nome está parado e leva um gancho em cheio!',
          _ when luta.outro(n.quem).emSequencia => 'Sequência! $nome recua',
          Golpe.upper => 'Upper! O queixo de $nome sobe',
          Golpe.jab => 'Jab rápido em $nome',
          Golpe.direto => 'Direto em $nome',
          Golpe.gancho => 'Contra-ataque! Gancho em $nome',
        };
      case Tipo.bloqueou:
        faiscas.estourar(noRingue(alvo.lado * 0.4, 1.6, 0));
        tremor = 0.25;
        som.tocar(Efeito.bloqueio, lado: lado, volume: 0.7);
        narracao = '$nome bloqueou!';
      case Tipo.desviou:
        som.tocar(Efeito.vento, lado: lado);
        narracao = martelando
            ? '$nome escapou da Martelada!'
            : '$nome desviou!';
      case Tipo.travou:
        cenario.fundicao!.plateia.prenderOFolego(1.8);
        narracao = '$nome superaqueceu: motor travado!';
      case Tipo.voltou:
        narracao = '$nome esfriou e voltou para a luta';
      case Tipo.placaCaiu:
        // Espera a placa voar e bater no chão.
        som.tocar(Efeito.placa, lado: lado * 2, volume: 0.6, atraso: 0.8);
        final placa = alvo.robo.proximaPlaca();
        if (placa != null) _arrancar(placa, alvo.lado);
        if (!martelando) narracao = '$nome perdeu uma placa da blindagem!';
      case Tipo.bracoCaiu:
        som.tocar(Efeito.braco, lado: lado * 2, volume: 0.8, atraso: 0.3);
        _arrancar(alvo.robo.soltarBraco(), alvo.lado);
        if (!martelando) narracao = 'O braço de $nome se soltou!';
      case Tipo.fim:
        cenario.fundicao!.nocaute();
        // Se o seu cai, ninguém comemora: três batidas lentas, e silêncio.
        _ritmo.mudar(luta.vencedor == luta.eu ? Animo.festa : Animo.luto);
        // A queda é em câmera lenta: o corpo só bate no chão depois.
        som.tocar(Efeito.queda, lado: lado, atraso: 1.1);
        narracao = '$nome caiu!';
    }
  }

  // Tira a peça do robô e deixa ela solta no mundo, no mesmo lugar.
  void _arrancar(Node peca, double lado) {
    final onde = peca.globalTransform.clone();
    peca.parent?.remove(peca);
    peca.localTransform = onde;
    cenario.cena.add(peca);
    final vez = destrocos.length.isEven ? 1.0 : -1.0;
    destrocos.add(
      Destroco(
        peca,
        noRingue(lado * 1.1, 2.4, vez * 1.3),
        v(vez, 0.3, lado)..normalize(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tela = MediaQuery.sizeOf(context);
    abertura = tela.width < tela.height ? 1.15 : 0.785;
    _ajustarLente();
    if (saindo) return const Scaffold(backgroundColor: Colors.black);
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
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  IgnorePointer(
                    child: ListenableBuilder(
                      listenable: quadro,
                      builder: (context, _) => _painel(),
                    ),
                  ),
                  const Align(
                    alignment: Alignment.centerRight,
                    child: BotaoSom(),
                  ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: luta.acabou
                          ? SingleChildScrollView(child: _resultado())
                          : null,
                    ),
                  ),
                  if (!luta.acabou)
                    Botao(
                      'Sair da arena',
                      aoTocar: () => Navigator.of(context).pop(),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _painel() {
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: PainelLutador(luta.eu, corEnergia)),
            const SizedBox(width: 16),
            Expanded(child: PainelLutador(luta.rival, const Color(0xFFFF5A3C))),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          narracao,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            shadows: [Shadow(blurRadius: 8), Shadow(blurRadius: 3)],
          ),
        ),
      ],
    );
  }

  Widget _resultado() {
    final ganhei = luta.vencedor == luta.eu;
    final temProximo = ganhei && rivalAtual + 1 < rivais.length;
    final temFinal =
        ganhei && finaisVistos == 0 && caderno.vencidos.length == rivais.length;
    return Painel(
      larguraMaxima: 480,
      cor: ganhei ? corEnergia : corPerigo,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Titulo(ganhei ? 'Vitória!' : 'Seu robô caiu', tamanho: 28),
          const SizedBox(height: 6),
          Text('${ganhei ? luta.rival.ficha.nome : 'Pista'}: ${luta.causa}'),
          if (_veredito != null) ...[
            const SizedBox(height: 8),
            Text(
              _veredito!,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
          if (premio != null) ...[
            const SizedBox(height: 8),
            Text(
              'Peça ganha: ${premio!.nome}. Instale na oficina, '
              'ou use na próxima autópsia.',
              style: const TextStyle(color: corEnergia),
            ),
          ],
          if (achado != null) CartaoFragmento(achado!),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (temFinal)
                Botao(
                  'A última autópsia',
                  forte: true,
                  aoTocar: _ultimaAutopsia,
                ),
              Botao(
                temProximo
                    ? 'Enfrentar ${rivais[rivalAtual + 1].nome}'
                    : ganhei
                    ? 'Lutar de novo'
                    : 'Abrir a autópsia',
                forte: !temFinal,
                aoTocar: temProximo
                    ? _proximoRival
                    : ganhei
                    ? _recomecar
                    : _investigar,
              ),
              if (temProximo) Botao('Lutar de novo', aoTocar: _recomecar),
              if (ganhei)
                Botao('Voltar às peças originais', aoTocar: _pecasOriginais),
              Botao('Caderno', aoTocar: () => abrirCaderno(context)),
              Botao(
                'Sair da arena',
                aoTocar: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// Nome e quatro barras de um lutador.
class PainelLutador extends StatelessWidget {
  final Lutador lutador;
  final Color cor;

  const PainelLutador(this.lutador, this.cor, {super.key});

  @override
  Widget build(BuildContext context) {
    final ficha = lutador.ficha;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          ficha.nome,
          style: TextStyle(
            color: cor,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        _barra(
          'Blindagem',
          lutador.blindagem / ficha.blindagem,
          Colors.white70,
        ),
        _barra('Núcleo', lutador.nucleo / ficha.nucleo, cor),
        _barra(
          'Calor',
          lutador.calor,
          Color.lerp(Colors.amber, Colors.red, lutador.calor)!,
        ),
        _barra('Carga', lutador.carga / ficha.carga, const Color(0xFF5CFF9D)),
      ],
    );
  }

  Widget _barra(String nome, double valor, Color cor) {
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        children: [
          SizedBox(
            width: 70,
            child: Text(nome, style: const TextStyle(fontSize: 12)),
          ),
          Expanded(
            child: LinearProgressIndicator(
              value: valor.clamp(0, 1),
              minHeight: 7,
              color: cor,
              backgroundColor: Colors.white12,
            ),
          ),
        ],
      ),
    );
  }
}
