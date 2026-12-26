import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:material_ui/material_ui.dart' hide Material;
import 'package:vector_math/vector_math.dart' as vm;

import 'arena.dart' show Destroco, poseAtingido, poseDesvio, poseTravado;
import 'cenario.dart';
import 'ferro_velho.dart';
import 'fundicao.dart';
import 'pecas.dart';
import 'progresso.dart' show Momento;
import 'rivais.dart';
import 'ritmo.dart';
import 'robo.dart';
import 'robo3d.dart';
import 'roteiro.dart';

// Os cenários do filme de abertura. Cada palco é um lugar com a sua câmera, e
// sabe o que mostrar em cada segundo de cada tomada.

// Vai de 0 a 1 entre dois momentos, começando e terminando devagar.
double _entre(double t, double de, double ate) =>
    Curves.easeInOut.transform(((t - de) / (ate - de)).clamp(0.0, 1.0));

vm.Vector3 _meio(vm.Vector3 a, vm.Vector3 b, double t) => a + (b - a) * t;

vm.Quaternion _virar(double angulo) =>
    vm.Quaternion.axisAngle(v(0, 1, 0), angulo);

abstract class Palco {
  Scene get cena;
  final _camera = Node(name: 'camera do filme');
  final lente = CameraComponent(activateOnMount: true);
  bool emPe = false; // celular em pé: a câmera se afasta
  double tremor = 0;
  double clarao = 0; // a tela branca da pancada, de 0 a 1
  double chuva = 0; // quanto chove na frente da câmera, de 0 a 1
  double _tempo = 0;
  double _antes = -1;

  void _ligarCamera() => cena.add(_camera..addComponent(lente));

  // Chamada uma vez, quando a tomada começa.
  void entrar(Cena tomada) {
    _antes = -1;
    clarao = 0;
    tremor = 0;
    _preparar(tomada);
  }

  // t = segundos desde o começo da tomada; p = o mesmo, de 0 a 1.
  void passar(Cena tomada, double t, double p, double dt) {
    _tempo += dt;
    tremor = math.max(0, tremor - dt * 2.2);
    clarao = math.max(0, clarao - dt * 4);
    _filmar(tomada, t, p, dt);
    _antes = t;
  }

  void _preparar(Cena tomada);
  void _filmar(Cena tomada, double t, double p, double dt);

  // Verdade só no quadro em que o filme passa por este momento.
  bool _agora(double t, double hora) => _antes < hora && t >= hora;

  // Põe a câmera em um lugar, olhando para outro. Ela nunca fica totalmente
  // parada: balança um pouco, como se alguém a segurasse.
  void _olhar(vm.Vector3 olho, vm.Vector3 alvo, {double longeEmPe = 1.3}) {
    final mao = v(
      math.sin(_tempo * 0.9) * 0.012 + math.sin(_tempo * 61) * 0.05 * tremor,
      math.sin(_tempo * 1.3) * 0.01 + math.sin(_tempo * 47) * 0.05 * tremor,
      0,
    );
    final lugar = alvo + (olho - alvo) * (emPe ? longeEmPe : 1.0);
    _camera.lookAtFrom(lugar + mao, alvo + mao * 0.6);
  }
}

// ---------------------------------------------------------------------------
// A ARENA: a lenda, a queda e a volta
// ---------------------------------------------------------------------------
class _Golpe {
  final double comeca, dura, chega;
  final Pose armado, batida;
  final bool meu, acerta;
  const _Golpe(
    this.comeca,
    this.dura,
    this.chega,
    this.armado,
    this.batida, {
    required this.meu,
    this.acerta = true,
  });
  double get impacto => comeca + dura * chega;
}

// A coreografia do duelo, golpe por golpe.
const _coreografia = [
  _Golpe(0.5, 0.6, 0.4, jabArmado, jabImpacto, meu: true),
  _Golpe(1.5, 1.0, 0.45, recuo, impacto, meu: false, acerta: false),
  _Golpe(2.5, 0.9, 0.42, ganchoArmado, ganchoImpacto, meu: true),
  _Golpe(3.7, 0.6, 0.4, jabArmado, jabImpacto, meu: true),
  _Golpe(4.4, 1.1, 0.42, upperArmado, upperImpacto, meu: true),
];

class PalcoArena extends Palco {
  final _cenario = Cenario(arena: true);
  Fundicao get _fabrica => _cenario.fundicao!;
  final _faiscas = Faiscas();
  final _eu = Robo3D();
  final _rival = Robo3D.doRival(rivais[0]);
  // O robô da queda perde as peças de verdade; o da volta está inteiro.
  final _refeito = Robo3D();
  final _lugarEu = Node(name: 'eu');
  final _lugarRival = Node(name: 'rival');
  final _lugarRefeito = Node(name: 'refeito');
  final List<Destroco> _destrocos = [];
  final void Function(double impacto, bool acertou) aoBater;

  @override
  Scene get cena => _cenario.cena;

  PalcoArena({required this.aoBater}) {
    _lugarEu.add(_eu.raiz);
    _lugarRival.add(_rival.raiz);
    _lugarRefeito
      ..add(_refeito.raiz)
      ..visible = false;
    cena
      ..add(_lugarEu)
      ..add(_lugarRival)
      ..add(_lugarRefeito)
      ..add(_faiscas.no);
    _ligarCamera();
  }

  @override
  void _preparar(Cena tomada) {
    final depois = tomada == Cena.volta || tomada == Cena.titulo;
    _lugarEu.visible = !depois;
    _lugarRefeito.visible = depois;
    _lugarRival.visible = tomada != Cena.lenda && tomada != Cena.titulo;
    _fabrica.acesa(1);
    _fabrica.plateia.ritmo.mudar(Animo.quieta);
    for (final d in _destrocos) {
      d.no.visible = !depois;
    }

    // Os dois de frente um para o outro, com o rival um pouco maior.
    _lugarRival.scale = v(1.1, 1.1, 1.1);
    _porEm(_lugarEu, v(-0.8, 0, 0), math.pi / 2);
    _porEm(_lugarRival, v(0.8, 0, 0), -math.pi / 2);
    if (tomada == Cena.lenda) _porEm(_lugarEu, v(0, 0, 0), 0.2);
    if (tomada == Cena.volta) {
      // Daqui, o rival parece um gigante.
      _porEm(_lugarRefeito, v(-0.75, 0, 1.4), math.pi - 0.2);
      _porEm(_lugarRival, v(0.5, 0, -1.4), -0.1);
      _lugarRival.scale = v(1.4, 1.45, 1.4);
    }
    if (tomada == Cena.titulo) _porEm(_lugarRefeito, v(0, 0, 0), 0);
  }

  void _porEm(Node no, vm.Vector3 onde, double virado) => no
    ..position = onde
    ..rotation = _virar(virado);

  void _vida(
    Robo3D robo,
    Pose pose, {
    double calor = 0.3,
    double visor = 1,
    double passos = 0.3,
  }) => robo
    ..aplicarPose(pose, (math.sin(_tempo * 2.2) + 1) / 2)
    ..andar(_tempo * 4, passos)
    ..atualizar(tempo: _tempo, calor: calor, carga: 1, escolhido: null)
    ..brilhoDoVisor(visor);

  void _bater(vm.Vector3 onde, double forca) {
    _faiscas.estourar(onde);
    _fabrica.golpe(forca);
    tremor = forca;
  }

  @override
  void _filmar(Cena tomada, double t, double p, double dt) {
    _faiscas.atualizar(dt);
    _fabrica.viver(
      dt,
      calor: tomada == Cena.travou ? _entre(t, 0.2, 2.8) : 0.2,
    );
    for (final d in _destrocos) {
      d.mover(dt * 0.6);
    }
    switch (tomada) {
      case Cena.plateia:
        // Por cima dos ombros de quem assiste, até o ringue.
        _vida(_eu, guarda);
        _vida(_rival, guarda);
        _olhar(
          _meio(v(1.3, 3.1, 7.9), v(0.4, 2.05, 5.2), _entre(p, 0, 1)),
          v(0, 1.25, 0),
          longeEmPe: 1.1,
        );
      case Cena.lenda:
        // De baixo para cima: assim ele parece uma estátua.
        _vida(_eu, guarda, passos: 0.1);
        final a = -0.75 + p * 0.75;
        _olhar(
          v(math.sin(a) * 2.7, 0.45 + p * 0.25, math.cos(a) * 2.7),
          v(0, 1.45, 0),
        );
      case Cena.duelo:
        _duelo(t);
      case Cena.travou:
        // Perto do peito: o motor sobe até ficar branco e tudo para.
        final calor = _entre(t, 0.2, 2.8);
        final trava = _entre(t, 2.8, 3.3);
        _vida(
          _eu,
          Pose.misturar(guarda, poseTravado, trava),
          calor: calor,
          visor: trava == 0 ? 1 : 0.15 + 0.4 * (math.sin(t * 40) > 0.3 ? 1 : 0),
          passos: 0.3 * (1 - trava),
        );
        _vida(_rival, guarda);
        if (_agora(t, 2.8)) {
          tremor = 0.5;
          _fabrica.plateia.prenderOFolego(3);
        }
        _olhar(
          _meio(v(1.0, 1.45, 1.9), v(0.35, 1.5, 1.25), _entre(p, 0, 1)),
          v(-0.62, 1.5, 0),
        );
      case Cena.queda:
        _queda(t, dt);
      case Cena.volta:
        _vida(_refeito, guarda, passos: 0.15);
        _vida(_rival, guarda, passos: 0.15);
        _olhar(
          _meio(v(-0.2, 0.95, 5.9), v(-0.1, 0.8, 5.0), _entre(p, 0, 1)),
          v(-0.05, 1.7, -0.4),
          longeEmPe: 1.15,
        );
      case Cena.titulo:
        // O rosto. O visor cresce até o último instante.
        _vida(
          _refeito,
          guarda,
          visor: 0.3 + 1.6 * _entre(t, 0.8, 5.5),
          passos: 0,
        );
        _olhar(
          _meio(v(0.75, 1.75, 2.5), v(0.12, 2.02, 1.25), _entre(t, 0, 6)),
          v(-0.02, 2.02, 0.05),
          longeEmPe: 1.4,
        );
      default:
        break;
    }
  }

  void _duelo(double t) {
    var minha = guarda, dele = guarda;
    for (final g in _coreografia) {
      final t0 = (t - g.comeca) / g.dura;
      if (t0 > 0 && t0 < 1) {
        final pose = poseDoGolpe(g.armado, g.batida, t0, g.chega);
        g.meu ? minha = pose : dele = pose;
      }
      // Quem leva: vai para trás na pancada, ou sai antes dela chegar.
      final inicio = g.impacto - (g.acerta ? 0 : 0.18);
      final reage = ((t - inicio) / 0.55).clamp(0.0, 1.0);
      if (reage > 0 && reage < 1) {
        final forca = math.sin(math.pi * math.pow(reage, 0.6));
        final pose = Pose.misturar(
          guarda,
          g.acerta ? poseAtingido : poseDesvio,
          forca,
        );
        g.meu ? dele = pose : minha = pose;
      }
      if (_agora(t, g.impacto)) {
        if (g.acerta) _bater(v(g.meu ? 0.42 : -0.42, 1.7, 0), 0.5);
        aoBater(g.batida == jabImpacto ? 0.5 : 1, g.acerta);
      }
    }
    _vida(_eu, minha, calor: 0.35 + t * 0.05);
    _vida(_rival, dele);
    // Rodeia os dois, logo acima das correntes.
    final a = -0.5 + t * 0.13;
    _olhar(
      v(math.sin(a) * 4.5, 1.45, math.cos(a) * 4.5),
      v(0, 1.25, 0),
      longeEmPe: 1.25,
    );
  }

  void _queda(double t, double dt) {
    const bate = 0.9;
    // O golpe do rival chega em câmera lenta e fica estendido.
    final fase = t < bate ? t / bate * 0.47 : 0.47 + (t - bate) * 0.16;
    _vida(_rival, poseDoSoco(fase.clamp(0.0, 1.0)), passos: 0);

    if (_agora(t, bate)) {
      _fabrica.plateia.ritmo.mudar(Animo.luto);
      clarao = 1;
      _bater(v(-0.45, 1.75, 0), 1.2);
      if (_destrocos.isEmpty) {
        _arrancar(_eu.soltarBraco(), 1.1);
        for (var i = 0; i < 2; i++) {
          _arrancar(_eu.proximaPlaca()!, i == 0 ? -1.0 : 0.7);
        }
      }
    }
    final cai = Curves.bounceOut.transform(((t - bate) / 1.7).clamp(0.0, 1.0));
    _lugarEu
      ..position = v(-0.8 - cai * 0.35, cai * 0.3, 0)
      ..rotation =
          _virar(math.pi / 2) *
          vm.Quaternion.axisAngle(v(1, 0, 0), -cai * math.pi / 2);
    _vida(
      _eu,
      poseTravado,
      calor: t < bate ? 1 : 0.2,
      visor: t < bate ? 0.4 : 0,
      passos: 0,
    );
    if (t > bate) {
      _eu
        ..amassar(0.6)
        ..desligar();
    }

    // Os olhos da plateia se apagam e a fábrica adormece: acabou.
    _fabrica.acesa(1 - _entre(t, 4, 7));

    // De perto na pancada; depois sobe e deixa ele sozinho no ringue.
    final sobe = _entre(t, 2.4, 8.5);
    _olhar(
      _meio(v(0.2, 1.2, 4.2), v(-1.3, 5.2, 2.4), sobe),
      _meio(v(emPe ? -0.95 : -0.35, 1.2, 0), v(-1.5, -0.2, 0.3), sobe),
      longeEmPe: 1.2,
    );
  }

  // Igual à luta: a peça sai do robô e continua no mesmo ponto do mundo.
  void _arrancar(Node peca, double paraOnde) {
    final onde = peca.globalTransform.clone();
    peca.parent?.remove(peca);
    peca.localTransform = onde;
    cena.add(peca);
    _destrocos.add(
      Destroco(peca, v(-1.0, 2.2, paraOnde), v(paraOnde, 0.3, -1)..normalize()),
    );
  }
}

// ---------------------------------------------------------------------------
// O FERRO-VELHO: o mesmo do menu, com a sua lanterna
// ---------------------------------------------------------------------------
class PalcoSucata extends Palco {
  final _lugar = FerroVelho(Momento.inicio, const Montagem());
  final _lanterna = SpotLight(
    direction: v(0, 0, -1),
    intensity: 0,
    range: 14,
    innerConeAngle: 0.1,
    outerConeAngle: 0.24,
  );
  late final _componente = SpotLightComponent(_lanterna);
  static final _mao = v(-1.2, 1.7, 4.6);

  @override
  Scene get cena => _lugar.cena;

  PalcoSucata() {
    chuva = 1;
    _lanterna.setColor(const Color(0xFFFFF0D0).toRgba());
    cena.add(
      Node(name: 'lanterna')
        ..position = _mao
        ..addComponent(_componente),
    );
    _ligarCamera();
  }

  @override
  void _preparar(Cena tomada) {}

  void _apontar(vm.Vector3 alvo, double forca) => _lanterna
    ..direction = (alvo - _mao).normalized()
    ..intensity = forca;

  @override
  void _filmar(Cena tomada, double t, double p, double dt) {
    final acordou = tomada == Cena.acorda && t > 1.3;
    _lugar.atualizar(dt, acordou ? Reacao.olhar : Reacao.nenhuma);
    // Até acordar, os olhos dele ficam apagados.
    if (!acordou) _lugar.robo.brilhoDoVisor(0);

    switch (tomada) {
      case Cena.sucata:
        // Desce do guindaste até o monte onde ele foi jogado.
        _apontar(v(0, 0.6, 0), 0);
        _olhar(
          _meio(v(-2.4, 3.4, 7.0), v(-1.0, 1.5, 4.6), _entre(p, 0, 1)),
          _meio(v(0.6, 2.0, -3), v(0, 0.25, 0), _entre(p, 0, 0.8)),
          longeEmPe: 1.15,
        );
      case Cena.brasa:
        _apontar(v(0, 0.6, 0), 0);
        // Bate junto com o coração que se ouve.
        final batida = math.exp(-((t - 0.6) % 1.8) * 3.5);
        _lugar.robo.enfraquecerMotor(t < 0.6 ? 1.0 : 1.2 + batida * 5);
        _olhar(
          _meio(v(-0.55, 0.95, 2.1), v(-0.25, 0.75, 1.3), _entre(p, 0, 1)),
          v(-0.03, 0.55, 0.1),
        );
      case Cena.lanterna:
        // A luz procura no meio da sucata até encontrar.
        final acha = _entre(t, 2.6, 3.8);
        final procura = v(
          -2.0 + math.sin(t * 1.5) * 1.3,
          0.7 + math.sin(t * 2.1) * 0.4,
          -0.8,
        );
        final treme = v(math.sin(t * 2.3) * 0.03, math.sin(t * 3.1) * 0.03, 0);
        _apontar(
          _meio(procura, v(0, 0.75, 0), acha) + treme,
          t < 0.4 || (t > 0.55 && t < 0.65) ? 0 : 1100 - 840 * acha,
        );
        // São os olhos de quem chegou: a câmera anda como uma pessoa.
        _olhar(
          _meio(v(-1.4, 1.6, 5.2), v(-0.6, 1.35, 3.4), _entre(p, 0, 1)) +
              v(0, math.sin(t * 5).abs() * 0.03, 0),
          _meio(v(-0.7, 0.45, 0), v(0, 0.35, 0), acha),
          longeEmPe: 1.15,
        );
      case Cena.acorda:
        _apontar(v(0, 0.9, 0), 170);
        // O visor falha duas vezes antes de acender.
        if (t > 0.7 && t < 1.3) {
          _lugar.robo.brilhoDoVisor(math.sin(t * 45) > 0.2 ? 0.7 : 0);
        }
        _olhar(
          _meio(v(-0.75, 1.0, 1.75), v(-0.45, 1.05, 1.3), _entre(p, 0, 1)),
          v(-0.05, 0.98, 0),
          longeEmPe: 1.4,
        );
      default:
        break;
    }
  }
}

// ---------------------------------------------------------------------------
// A PARTIDA: o ferro-velho pela última vez, com o 08 e a 09
// ---------------------------------------------------------------------------
class PalcoPartida extends Palco {
  final _lugar = FerroVelho(
    Momento.venceu,
    const Montagem(),
    vencidos: const {0, 1},
    vazio: true,
  );
  final _oito = Robo3D(montagem: montagemAtual);
  final _nove = Robo3D.doRival(rivais[1]);
  final _lugarOito = Node(name: 'oito');
  final _lugarNove = Node(name: 'nove');

  static const _solto = Pose(
    tronco: 0.02,
    ombro: 0.05,
    cotovelo: -0.3,
    avanco: 0,
    giro: 0.12,
    ombroEsq: 0.05,
    cotoveloEsq: -0.3,
  );
  static const _maoEstendida = Pose(
    tronco: 0.12,
    ombro: -1.0,
    cotovelo: -0.5,
    avanco: 0,
    giro: 0.25,
    ombroEsq: 0.05,
    cotoveloEsq: -0.35,
  );
  static const _sentada = Pose(
    tronco: 0.08,
    ombro: -0.35,
    cotovelo: -0.6,
    avanco: 0,
    giro: 0.12,
    ombroEsq: -0.3,
    cotoveloEsq: -0.6,
  );
  static const _acendendo = Pose(
    tronco: 0.42,
    ombro: -0.95,
    cotovelo: -0.25,
    avanco: 0,
    giro: 0.3,
    ombroEsq: -0.3,
    cotoveloEsq: -0.6,
  );

  @override
  Scene get cena => _lugar.cena;

  PalcoPartida() {
    _lugarOito.add(_oito.raiz);
    _lugarNove
      ..add(_nove.raiz)
      ..scale = v(0.9, 1, 0.9);
    cena
      ..add(_lugarOito)
      ..add(_lugarNove);
    _ligarCamera();
  }

  @override
  void _preparar(Cena tomada) {
    final foram = tomada == Cena.vazio;
    _lugarOito.visible = !foram;
    _lugarNove.visible = tomada == Cena.vela || tomada == Cena.partida;
    _lugar.vela = foram || tomada == Cena.partida ? 1 : 0;
    chuva = foram ? 0 : 1;
    if (tomada == Cena.vela) {
      // Sentados, um de cada lado da vela.
      _porEm(_lugarOito, v(0.3, -0.87, 0.35), 0.55);
      _porEm(_lugarNove, v(1.85, -0.87, 0.3), -0.45);
    } else {
      _porEm(_lugarOito, v(0, 0, 0.35), 0);
    }
    _oito.abrirMao(0);
  }

  void _porEm(Node no, vm.Vector3 onde, double virado) => no
    ..position = onde
    ..rotation = _virar(virado);

  void _vida(
    Robo3D robo,
    Pose pose, {
    double visor = 1,
    double cima = 0,
    double lado = 0,
  }) => robo
    ..aplicarPose(pose, (math.sin(_tempo * 1.4) + 1) / 2)
    ..olhar(cima, lado)
    ..atualizar(tempo: _tempo, calor: 0.12, carga: 1, escolhido: null)
    ..brilhoDoVisor(visor);

  @override
  void _filmar(Cena tomada, double t, double p, double dt) {
    _lugar.atualizar(dt, Reacao.nenhuma);
    switch (tomada) {
      case Cena.silencio:
        // Ele escuta. No fim da frase, os olhos se apagam.
        _vida(
          _oito,
          _solto,
          visor: t < 2.6 ? 0.9 : (t < 2.9 && math.sin(t * 50) > 0 ? 0.5 : 0),
          cima: 0.3 * _entre(t, 2.4, 4.2),
        );
        _olhar(
          _meio(v(0.5, 1.85, 2.9), v(0.25, 1.95, 2.2), _entre(p, 0, 1)),
          v(0, 1.85, 0.35),
        );
      case Cena.mao:
        final abre = _entre(t, 2.6, 4.6);
        _vida(
          _oito,
          Pose.misturar(_solto, _maoEstendida, abre),
          visor: t < 0.9 ? 0 : 0.4 + 0.8 * _entre(t, 0.9, 2.4),
          cima: 0.3 - 0.36 * _entre(t, 1.2, 2.6),
        );
        _oito.abrirMao(_entre(t, 3.2, 4.6));
        _olhar(
          _meio(v(0.45, 1.85, 3.0), v(0.3, 2.1, 4.3), _entre(t, 1, 5)),
          _meio(v(0, 1.85, 0.35), v(-0.08, 1.32, 0.5), _entre(t, 1.5, 4.5)),
        );
      case Cena.fecha:
        _vida(_oito, _solto, visor: 0.9, cima: -0.05, lado: 0.12);
        _olhar(
          _meio(v(0.7, 1.75, 3.0), v(0.5, 1.8, 2.5), _entre(p, 0, 1)),
          v(0, 1.75, 0.35),
        );
      case Cena.olha:
        // Abaixa a cabeça para onde estariam as suas mãos.
        final baixa = _entre(t, 2.4, 3.8) - _entre(t, 6.4, 7.4) * 0.7;
        _vida(
          _oito,
          _solto,
          visor: 0.9 - baixa * 0.25,
          cima: -0.05 + baixa * 0.55,
          lado: 0.12 - baixa * 0.1,
        );
        _olhar(
          _meio(v(0.35, 1.7, 2.5), v(0.2, 1.6, 2.2), _entre(p, 0, 1)),
          v(0, 1.8, 0.35),
        );
      case Cena.vela:
        final acende = _entre(t, 1.8, 3.2);
        _lugar.vela = acende;
        chuva = 1 - 0.75 * _entre(t, 3, 8);
        final alcanca = _entre(t, 0.2, 1.7) * (1 - _entre(t, 3.4, 4.8));
        _oito.sentar();
        _nove.sentar();
        _vida(
          _oito,
          Pose.misturar(_sentada, _acendendo, alcanca),
          cima: 0.3,
          lado: 0.35,
        );
        // Ela acorda com a luz.
        _vida(
          _nove,
          _sentada,
          visor: 1.1 * _entre(t, 4.2, 5.2),
          cima: 0.45 - 0.2 * _entre(t, 4.2, 5.6),
          lado: -0.35,
        );
        _olhar(
          _meio(v(1.0, 0.95, 6.3), v(1.05, 1.0, 5.6), _entre(p, 0, 1)),
          v(1.05, 0.15, 0.4),
          longeEmPe: 1.0,
        );
      case Cena.partida:
        chuva = 0.25 * (1 - _entre(t, 0, 2.5));
        // Andam para o fundo, até a neblina ficar com eles.
        for (final (i, (lugar, robo)) in [
          (_lugarOito, _oito),
          (_lugarNove, _nove),
        ].indexed) {
          _porEm(
            lugar,
            v(-0.75 - i * 0.85 - t * 0.05, 0, 0.6 - i * 0.15 - t * 0.52),
            math.pi + 0.08,
          );
          final passo = _tempo * 4.2 + i * 1.3;
          final balanco = math.sin(passo) * 0.22;
          _vida(
            robo,
            Pose(
              tronco: 0.05,
              ombro: balanco,
              cotovelo: -0.35,
              avanco: 0,
              giro: 0.12,
              ombroEsq: -balanco,
              cotoveloEsq: -0.35,
            ),
          );
          robo.andar(passo, 1.7);
        }
        _olhar(
          _meio(v(0.7, 1.05, 5.8), v(0.6, 1.2, 5.2), _entre(p, 0, 1)),
          v(emPe ? -0.3 : 0, 0.6, -1),
          longeEmPe: 1.2,
        );
      case Cena.vazio:
        _olhar(
          _meio(v(0.6, 1.2, 5.2), v(1.0, 0.6, 2.7), _entre(t, 0, 9)),
          _meio(
            v(emPe ? -0.3 : 0, 0.6, -1),
            v(1.05, 0.08, 0.75),
            _entre(t, 0, 7),
          ),
          longeEmPe: 1.2,
        );
      default:
        break;
    }
  }
}

// ---------------------------------------------------------------------------
// A OFICINA: as peças se separam, são examinadas e voltam ao lugar
// ---------------------------------------------------------------------------
class PalcoOficina extends Palco {
  final _cenario = Cenario();
  final _robo = Robo3D();
  final _faiscas = Faiscas();

  @override
  Scene get cena => _cenario.cena;

  PalcoOficina() {
    cena
      ..add(_robo.raiz)
      ..add(_faiscas.no);
    _ligarCamera();
  }

  static const _dePe = Pose(
    tronco: 0.02,
    ombro: 0.05,
    cotovelo: -0.35,
    avanco: 0,
    giro: 0.12,
    ombroEsq: 0.05,
    cotoveloEsq: -0.35,
  );

  @override
  void _preparar(Cena tomada) {}

  @override
  void _filmar(Cena tomada, double t, double p, double dt) {
    _faiscas.atualizar(dt);
    final montando = tomada == Cena.montagem;
    // Uma peça de cada vez se acende, como na mesa de autópsia.
    final examinada = montando || t < 1.6
        ? null
        : Grupo.values[((t - 1.6) / 1.1).floor() % Grupo.values.length];
    _robo
      ..aplicarPose(
        montando ? Pose.misturar(_dePe, guarda, _entre(t, 3.6, 4.6)) : _dePe,
        0,
      )
      ..separar(montando ? 1 - _entre(t, 0.8, 3.1) : _entre(t, 0.4, 2.6))
      ..atualizar(
        tempo: _tempo,
        calor: montando ? 0.15 + 0.35 * _entre(t, 4, 5) : 0.1,
        carga: 1,
        escolhido: examinada,
      );
    if (montando) {
      // As faíscas da solda, e o tranco de quando tudo encaixa.
      for (final (hora, onde) in [
        (1.0, v(-0.45, 1.75, 0.2)),
        (2.0, v(0.45, 1.75, 0.2)),
        (3.0, v(0, 1.5, 0.3)),
      ]) {
        if (_agora(t, hora)) {
          _faiscas.estourar(onde);
          tremor = hora == 3.0 ? 0.35 : 0.12;
        }
      }
    }
    final a = montando ? 0.35 - p * 0.35 : 1.0 - p * 0.65;
    final longe = montando ? 5.4 - p * 1.3 : 5.2 - p * 0.4;
    _olhar(
      v(math.sin(a) * longe, montando ? 1.1 : 1.7, math.cos(a) * longe),
      v(0, montando ? 1.25 : 1.15, 0),
      longeEmPe: 1.45,
    );
  }
}
