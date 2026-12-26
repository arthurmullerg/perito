import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:material_ui/material_ui.dart' hide Material;
import 'package:vector_math/vector_math.dart' as vm;

import 'cenario.dart';
import 'pecas.dart';
import 'rivais.dart';
import 'robo.dart' show Pose, corBlindagem, corEnergia, guarda;

// No 3D existem três direções:
//   x = para os lados, y = para cima, z = para a frente do robô.
vm.Vector3 v(double x, double y, double z) => vm.Vector3(x, y, z);

// Uma peça que sabe onde fica montada e para onde vai quando se separa.
class PecaSolta {
  final Node no;
  final vm.Vector3 montada;
  final vm.Vector3 direcao;

  PecaSolta(this.no, this.montada, this.direcao);

  // quanto = 0 é montada, quanto = 1 é totalmente separada.
  void separar(double quanto) => no.position = montada + direcao * quanto;
}

class Robo3D {
  // O que muda de um robô para outro.
  final Color cor;
  final Color corVisor;
  final Montagem montagem;
  final double tamanhoPunho;

  final raiz = Node(name: 'robo');
  final _tronco = Node(name: 'tronco');
  final _cabeca = Node(name: 'cabeca');
  final _ombroDir = Node(name: 'ombro direito');
  final _cotoveloDir = Node(name: 'cotovelo direito');
  final _ombroEsq = Node(name: 'ombro esquerdo');
  final _cotoveloEsq = Node(name: 'cotovelo esquerdo');
  final _radar = Node(name: 'radar');

  // De cada perna: quadril, joelho e pé.
  final List<(Node, Node, Node)> _pernas = [];
  final List<(double, double)> _angulosDasPernas = []; // coxa e canela

  final List<PecaSolta> _soltas = [];
  final Map<Grupo, List<PhysicallyBasedMaterial>> _materiais = {
    for (final g in Grupo.values) g: [],
  };

  final List<Fumaca> _fumacas = [];

  // Placas que a luta pode arrancar, na ordem em que caem.
  final List<Node> _placas = [];
  final _luzMotor = PointLight(intensity: 1, range: 3);

  // --- Materiais -----------------------------------------------------------
  late final TextureSource _desgaste = texturaDeDesgaste();
  late final _blindagem = _metal(cor, 0.55, 0.42, Grupo.blindagem);
  late final _acoBraco = _metal(
    // O braço tirado da Bigorna continua vermelho.
    montagem.opcao(Grupo.bracos) == 2
        ? const Color(0xFF9C3A32)
        : const Color(0xFFA9B4BD),
    0.95,
    0.34,
    Grupo.bracos,
  );
  late final _acoMotor = _metal(
    const Color(0xFFC9A27A),
    0.95,
    0.3,
    Grupo.motor,
  );
  late final _caixaBateria = _metal(
    const Color(0xFF2F4A57),
    0.6,
    0.45,
    Grupo.bateria,
  );
  late final _acoSensor = _metal(
    const Color(0xFF8E99A3),
    0.9,
    0.35,
    Grupo.sensores,
  );
  late final _estrutura = _metal(const Color(0xFF59636C), 0.95, 0.4, null);
  late final _escuro = _metal(const Color(0xFF23292E), 0.8, 0.5, null);
  late final _brilhoMotor = _luminoso(corEnergia);
  late final _brilhoVisor = _luminoso(
    montagem.opcao(Grupo.sensores) == 1 ? const Color(0xFFFFD45E) : corVisor,
  );
  late final _brilhoBateria = _luminoso(const Color(0xFF5CFF9D));

  PhysicallyBasedMaterial _metal(
    Color cor,
    double metalico,
    double aspereza,
    Grupo? grupo,
  ) {
    final material = PhysicallyBasedMaterial()
      ..setBaseColor(cor.toRgba())
      ..baseColorTexture = _desgaste
      ..metallicFactor = metalico
      ..roughnessFactor = aspereza;
    if (grupo != null) _materiais[grupo]!.add(material);
    return material;
  }

  PhysicallyBasedMaterial _luminoso(Color cor) => PhysicallyBasedMaterial()
    ..setBaseColor(Colors.black.toRgba())
    ..setEmissiveColor(cor.toRgba())
    ..emissiveStrength = 4
    ..roughnessFactor = 1
    ..metallicFactor = 0;

  // --- Ferramentas para criar formas ---------------------------------------
  Node _por(
    Node pai,
    Geometry forma,
    Material material,
    vm.Vector3 lugar, {
    double girarX = 0,
    double girarY = 0,
    double girarZ = 0,
    vm.Vector3? separa,
  }) {
    final no = Node(mesh: Mesh(forma, material))
      ..position = lugar
      ..rotation =
          vm.Quaternion.axisAngle(v(0, 1, 0), girarY) *
          vm.Quaternion.axisAngle(v(1, 0, 0), girarX) *
          vm.Quaternion.axisAngle(v(0, 0, 1), girarZ);
    pai.add(no);
    if (separa != null) _soltas.add(PecaSolta(no, lugar.clone(), separa));
    return no;
  }

  Geometry _caixa(double x, double y, double z, [double canto = 0.03]) =>
      RoundedBoxGeometry(v(x, y, z), radius: canto, segments: 3);

  Geometry _cilindro(double raio, double altura, [double? raioTopo]) =>
      CylinderGeometry(
        bottomRadius: raio,
        topRadius: raioTopo ?? raio,
        height: altura,
        radialSegments: 28,
      );

  Geometry _bola(double raio) =>
      SphereGeometry(radius: raio, segments: 28, rings: 16);

  Geometry _anel(double raio, double grossura) => TorusGeometry(
    radius: raio,
    tubeRadius: grossura,
    radialSegments: 40,
    tubularSegments: 10,
  );

  void _parafusos(Node pai, List<vm.Vector3> lugares) {
    for (final lugar in lugares) {
      _por(
        pai,
        _cilindro(0.014, 0.016),
        _escuro,
        lugar,
        girarX: math.pi / 2,
      ).shadowCastingMode = ShadowCastingMode.off;
    }
  }

  // --- Montagem ------------------------------------------------------------
  Robo3D({
    this.cor = corBlindagem,
    this.corVisor = const Color(0xFF4FE3FF),
    this.montagem = const Montagem(),
    double? tamanhoPunho,
  }) : tamanhoPunho =
           tamanhoPunho ?? const [1.0, 1.5, 1.4][montagem.opcao(Grupo.bracos)] {
    _tronco.position = v(0, 1.08, 0);
    raiz.add(_tronco);

    _montarEstrutura();
    _montarMotor();
    _montarBateria();
    _montarBlindagem();
    _montarCabeca();
    _montarBraco(_ombroDir, _cotoveloDir, lado: -1);
    _montarBraco(_ombroEsq, _cotoveloEsq, lado: 1);
    _montarPerna(lado: -1, coxa: 0.1, canela: 0.42);
    _montarPerna(lado: 1, coxa: -0.42, canela: 0.1);

    aplicarPose(guarda, 0);
  }

  // O corpo de um rival.
  factory Robo3D.doRival(Rival rival) => Robo3D(
    cor: Color(rival.cor),
    corVisor: Color(rival.corVisor),
    montagem: rival.corpo,
    tamanhoPunho: rival.punho,
  );

  void _montarEstrutura() {
    _por(raiz, _caixa(0.44, 0.16, 0.26, 0.05), _escuro, v(0, 1.03, 0));
    _por(_tronco, _cilindro(0.15, 0.2, 0.12), _escuro, v(0, 0.1, 0));
    _por(_tronco, _caixa(0.12, 0.62, 0.1), _estrutura, v(0, 0.42, -0.04));
    for (final y in [0.3, 0.46, 0.62]) {
      _por(_tronco, _caixa(0.52, 0.035, 0.22, 0.015), _estrutura, v(0, y, 0));
    }
    // Eixo que liga os dois ombros
    _por(
      _tronco,
      _cilindro(0.05, 0.8),
      _estrutura,
      v(0, 0.66, 0),
      girarZ: math.pi / 2,
    );
    // Pistões da barriga
    for (final x in [-0.13, 0.13]) {
      _por(_tronco, _cilindro(0.025, 0.2), _acoSensor, v(x, 0.15, 0.09));
    }
  }

  void _montarMotor() {
    // O econômico é menor; a bateria pequena também.
    final motor = Node(name: 'motor')
      ..position = v(0, 0.47, 0.13)
      ..scale = vm.Vector3.all(montagem.opcao(Grupo.motor) == 1 ? 0.76 : 1);
    _tronco.add(motor);
    _soltas.add(PecaSolta(motor, v(0, 0.47, 0.13), v(0, 0.02, 0.62)));

    const deitado = math.pi / 2;
    _por(motor, _cilindro(0.125, 0.16), _acoMotor, v(0, 0, 0), girarX: deitado);
    _por(motor, _anel(0.118, 0.022), _escuro, v(0, 0, 0.085), girarX: deitado);
    _por(
      motor,
      _cilindro(0.085, 0.02),
      _brilhoMotor,
      v(0, 0, 0.085),
      girarX: deitado,
    );
    // Hélice na frente do núcleo
    for (var i = 0; i < 3; i++) {
      _por(
        motor,
        _caixa(0.17, 0.018, 0.012, 0.005),
        _escuro,
        v(0, 0, 0.1),
        girarZ: i * math.pi / 3,
      );
    }
    // Quatro cilindros em V
    for (final x in [-1.0, 1.0]) {
      for (final y in [-0.055, 0.055]) {
        _por(
          motor,
          _cilindro(0.04, 0.13),
          _acoMotor,
          v(x * 0.15, y + 0.03, -0.01),
          girarZ: -x * 0.9,
        );
      }
    }
    motor.addComponent(PointLightComponent(_luzMotor));
  }

  void _montarBateria() {
    final bateria = Node(name: 'bateria')
      ..position = v(0, 0.43, -0.17)
      ..scale = vm.Vector3.all(montagem.opcao(Grupo.bateria) == 1 ? 0.66 : 1);
    _tronco.add(bateria);
    _soltas.add(PecaSolta(bateria, v(0, 0.43, -0.17), v(0, 0, -0.5)));

    _por(bateria, _caixa(0.32, 0.34, 0.12), _caixaBateria, v(0, 0, 0));
    for (final x in [-0.09, 0.0, 0.09]) {
      _por(
        bateria,
        _caixa(0.045, 0.22, 0.012, 0.005),
        _brilhoBateria,
        v(x, -0.02, -0.061),
      );
    }
    for (final x in [-0.08, 0.08]) {
      _por(bateria, _cilindro(0.022, 0.05), _acoMotor, v(x, 0.18, 0));
    }
  }

  void _montarBlindagem() {
    // A aberta não tem laterais nem barriga, e as costas são estreitas.
    final aberta = montagem.opcao(Grupo.blindagem) == 1;
    for (final lado in [-1.0, 1.0]) {
      // Placas do peito: deixam o motor aparecer no meio.
      final peito = _por(
        _tronco,
        _caixa(0.25, 0.44, 0.1, 0.045),
        _blindagem,
        v(lado * 0.235, 0.5, 0.2),
        girarY: lado * 0.32,
        separa: v(lado * 0.42, 0.08, 0.34),
      );
      _placas.add(peito);
      _parafusos(peito, [
        v(-0.09, 0.17, 0.052),
        v(0.09, 0.17, 0.052),
        v(-0.09, -0.17, 0.052),
        v(0.09, -0.17, 0.052),
      ]);
      // Frisos do peito
      for (final y in [-0.05, 0.0, 0.05]) {
        _por(peito, _caixa(0.12, 0.014, 0.012, 0.004), _escuro, v(0, y, 0.05));
      }
      // Lateral
      if (!aberta) {
        _por(
          _tronco,
          _caixa(0.07, 0.36, 0.26),
          _blindagem,
          v(lado * 0.32, 0.42, -0.01),
          separa: v(lado * 0.34, -0.06, 0),
        );
      }
      // Escapamento, de onde sai a fumaça
      _por(
        _tronco,
        _cilindro(0.045, 0.34, 0.055),
        _escuro,
        v(lado * 0.2, 0.78, -0.27),
        girarX: -0.25,
      );
      final fumaca = Fumaca();
      fumaca.no.position = v(lado * 0.2, 0.96, -0.32);
      _tronco.add(fumaca.no);
      _fumacas.add(fumaca);
    }
    if (!aberta) {
      _por(
        _tronco,
        _caixa(0.3, 0.17, 0.1, 0.04),
        _blindagem,
        v(0, 0.2, 0.19),
        separa: v(0, -0.12, 0.48),
      );
    }
    _por(
      _tronco,
      _caixa(0.32, 0.09, 0.09, 0.035),
      _blindagem,
      v(0, 0.72, 0.18),
      separa: v(0, 0.14, 0.42),
    );
    final costas = _por(
      _tronco,
      _caixa(aberta ? 0.34 : 0.52, aberta ? 0.3 : 0.5, 0.07, 0.04),
      _blindagem,
      v(0, 0.44, -0.27),
      separa: v(0, 0.02, -0.72),
    );
    for (final y in [-0.12, -0.06, 0.0, 0.06]) {
      _por(costas, _caixa(0.3, 0.02, 0.012, 0.004), _escuro, v(0, y, -0.036));
    }
  }

  void _montarCabeca() {
    _cabeca.position = v(0, 0.86, 0.02);
    _tronco.add(_cabeca);
    _soltas.add(PecaSolta(_cabeca, v(0, 0.86, 0.02), v(0, 0.34, 0)));

    _por(_cabeca, _cilindro(0.07, 0.16), _escuro, v(0, -0.04, 0));
    _por(_cabeca, _caixa(0.27, 0.26, 0.29, 0.07), _acoSensor, v(0, 0.16, 0));
    _por(
      _cabeca,
      _caixa(0.29, 0.09, 0.3, 0.04),
      _blindagem,
      v(0, 0.265, -0.005),
      separa: v(0, 0.22, 0),
    );
    _por(_cabeca, _caixa(0.24, 0.075, 0.03, 0.02), _escuro, v(0, 0.175, 0.145));
    _por(
      _cabeca,
      _caixa(0.19, 0.026, 0.02, 0.01),
      _brilhoVisor,
      v(0, 0.175, 0.157),
    );
    // Queixo com grade
    _por(_cabeca, _caixa(0.17, 0.08, 0.06), _escuro, v(0, 0.07, 0.13));
    for (final x in [-0.05, 0.0, 0.05]) {
      _por(
        _cabeca,
        _caixa(0.014, 0.055, 0.012, 0.004),
        _acoSensor,
        v(x, 0.07, 0.162),
      );
    }
    for (final lado in [-1.0, 1.0]) {
      _por(
        _cabeca,
        _cilindro(0.055, 0.05),
        _escuro,
        v(lado * 0.15, 0.16, 0),
        girarZ: math.pi / 2,
      );
    }
    _por(_cabeca, _cilindro(0.008, 0.24), _acoSensor, v(0.15, 0.32, -0.03));
    _por(_cabeca, _bola(0.017), _brilhoVisor, v(0.15, 0.44, -0.03));

    // Radar que gira em cima da cabeça
    _radar.position = v(-0.04, 0.34, -0.03);
    _cabeca.add(_radar);
    _por(_radar, _cilindro(0.045, 0.05), _escuro, v(0, 0, 0));
    _por(
      _radar,
      _caixa(0.05, 0.016, 0.012, 0.005),
      _brilhoVisor,
      v(0, 0, 0.043),
    );
  }

  void _montarBraco(Node ombro, Node cotovelo, {required double lado}) {
    final lugar = v(lado * 0.44, 0.66, 0);
    ombro.position = lugar;
    _tronco.add(ombro);
    _soltas.add(PecaSolta(ombro, lugar, v(lado * 0.5, 0, 0)));

    const deitado = math.pi / 2;
    _por(ombro, _bola(0.115), _acoBraco, v(0, 0, 0));
    final ombreira = _por(
      ombro,
      _caixa(0.24, 0.2, 0.3, 0.07),
      _blindagem,
      v(lado * 0.05, 0.07, 0),
      girarZ: -lado * 0.2,
      separa: v(lado * 0.12, 0.3, 0),
    );
    _placas.add(ombreira);
    _por(ombro, _cilindro(0.06, 0.32), _acoBraco, v(0, -0.2, 0));
    for (final z in [-0.065, 0.065]) {
      _por(ombro, _cilindro(0.018, 0.28), _escuro, v(0, -0.2, z));
    }

    cotovelo.position = v(0, -0.38, 0);
    ombro.add(cotovelo);
    _soltas.add(PecaSolta(cotovelo, v(0, -0.38, 0), v(0, -0.16, 0)));
    _por(
      cotovelo,
      _cilindro(0.08, 0.17),
      _acoBraco,
      v(0, 0, 0),
      girarZ: deitado,
    );
    _por(cotovelo, _cilindro(0.05, 0.36), _acoBraco, v(0, -0.18, 0));
    final antebraco = _por(
      cotovelo,
      _caixa(0.19, 0.26, 0.2, 0.05),
      _blindagem,
      v(0, -0.21, 0),
      separa: v(lado * 0.26, 0, 0),
    );
    _por(
      antebraco,
      _caixa(0.012, 0.16, 0.05, 0.004),
      _escuro,
      v(lado * 0.095, 0, 0),
    );

    final punho = Node(name: 'punho')
      ..position = v(0, -0.44, 0)
      ..scale = vm.Vector3.all(tamanhoPunho);
    cotovelo.add(punho);
    _soltas.add(PecaSolta(punho, v(0, -0.44, 0), v(0, -0.18, 0)));
    _por(punho, _cilindro(0.07, 0.06), _escuro, v(0, 0.06, 0));
    _por(punho, _caixa(0.2, 0.15, 0.17, 0.045), _acoBraco, v(0, -0.02, 0));
    for (final x in [-0.069, -0.023, 0.023, 0.069]) {
      final dedo = _por(
        punho,
        _caixa(0.041, 0.09, 0.15, 0.018),
        _acoBraco,
        v(x, -0.09, 0.012),
      );
      if (lado < 0) _dedos.add(dedo);
    }
    final polegar = _por(
      punho,
      _caixa(0.05, 0.12, 0.05, 0.02),
      _acoBraco,
      v(-lado * 0.1, -0.04, 0.07),
      girarX: 0.4,
    );
    if (lado < 0) _polegar = polegar;
  }

  // Os dedos da mão direita: 0 é o punho fechado, 1 é a mão aberta.
  final List<Node> _dedos = [];
  late final Node _polegar;

  void abrirMao(double quanto) {
    for (final dedo in _dedos) {
      dedo
        ..position = v(
          dedo.position.x,
          -0.09 - 0.09 * quanto,
          0.012 - 0.045 * quanto,
        )
        ..scale = v(1, 1 + 0.9 * quanto, 1 - 0.66 * quanto);
    }
    _polegar
      ..position = v(0.1 + 0.035 * quanto, -0.04, 0.07 - 0.07 * quanto)
      ..rotation =
          vm.Quaternion.axisAngle(v(0, 0, 1), 0.65 * quanto) *
          vm.Quaternion.axisAngle(v(1, 0, 0), 0.4 * (1 - quanto));
  }

  void _montarPerna({
    required double lado,
    required double coxa,
    required double canela,
  }) {
    const deitado = math.pi / 2;
    final quadril = Node(name: 'perna')
      ..position = v(lado * 0.17, 1.03, 0)
      ..rotation = vm.Quaternion.axisAngle(v(1, 0, 0), coxa);
    raiz.add(quadril);
    _soltas.add(PecaSolta(quadril, quadril.position, v(lado * 0.2, 0, 0)));

    _por(quadril, _bola(0.1), _estrutura, v(0, 0, 0));
    _por(quadril, _cilindro(0.065, 0.44), _estrutura, v(0, -0.24, 0));
    _por(
      quadril,
      _caixa(0.2, 0.3, 0.2, 0.06),
      _blindagem,
      v(lado * 0.01, -0.22, 0.015),
      separa: v(lado * 0.22, 0, 0.1),
    );

    final joelho = Node(name: 'joelho')
      ..position = v(0, -0.48, 0)
      ..rotation = vm.Quaternion.axisAngle(v(1, 0, 0), canela - coxa);
    quadril.add(joelho);
    _por(
      joelho,
      _cilindro(0.085, 0.2),
      _estrutura,
      v(0, 0, 0),
      girarZ: deitado,
    );
    _por(joelho, _cilindro(0.055, 0.44), _estrutura, v(0, -0.22, 0));
    _por(
      joelho,
      _caixa(0.21, 0.32, 0.22, 0.06),
      _blindagem,
      v(0, -0.24, 0.02),
      separa: v(lado * 0.24, 0, 0.12),
    );
    _por(joelho, _caixa(0.13, 0.12, 0.07, 0.03), _acoSensor, v(0, 0.01, 0.1));

    final pe = Node(name: 'pe')
      ..position = v(0, -0.494, 0)
      ..rotation = vm.Quaternion.axisAngle(v(1, 0, 0), -canela);
    joelho.add(pe);
    _pernas.add((quadril, joelho, pe));
    _angulosDasPernas.add((coxa, canela));
    _por(pe, _caixa(0.23, 0.11, 0.38, 0.04), _escuro, v(0, -0.045, 0.07));
    _por(pe, _caixa(0.21, 0.08, 0.14, 0.035), _blindagem, v(0, 0.0, 0.2));
  }

  // --- O que a oficina pode pedir ao robô ----------------------------------

  // Mesma pose do desenho 2D, agora girando em volta do eixo x.
  void aplicarPose(Pose pose, double respiracao) {
    vm.Quaternion dobra(double a) => vm.Quaternion.axisAngle(v(1, 0, 0), a);

    raiz.position = v(0, 0, pose.avanco * 0.005);
    _tronco.position = v(0, 1.08 + respiracao * 0.008, 0);
    // Vira os ombros junto com o golpe, para dar peso.
    _tronco.rotation =
        vm.Quaternion.axisAngle(
          v(0, 1, 0),
          pose.avanco * 0.014 - 0.12 + pose.giro,
        ) *
        dobra(pose.tronco);
    _ombroDir.rotation =
        vm.Quaternion.axisAngle(v(0, 1, 0), pose.abertura) *
        dobra(pose.ombro + respiracao * 0.04) *
        vm.Quaternion.axisAngle(v(0, 1, 0), pose.torcao);
    _cotoveloDir.rotation = dobra(pose.cotovelo);
    if (_bracoPreso) {
      _ombroEsq.rotation = dobra(pose.ombroEsq - respiracao * 0.04);
      _cotoveloEsq.rotation = dobra(pose.cotoveloEsq);
    }
  }

  // Troca o peso de uma perna para a outra. quanto = 0 é parado.
  void andar(double fase, double quanto) {
    vm.Quaternion dobra(double a) => vm.Quaternion.axisAngle(v(1, 0, 0), a);
    for (final (i, (quadril, joelho, pe)) in _pernas.indexed) {
      final f = fase + i * math.pi;
      final coxa =
          _angulosDasPernas[i].$1 +
          (math.sin(f) * 0.16 - math.max(0, math.cos(f)) * 0.12) * quanto;
      final canela =
          _angulosDasPernas[i].$2 + math.max(0, math.cos(f)) * 0.3 * quanto;
      quadril.rotation = dobra(coxa);
      joelho.rotation = dobra(canela - coxa);
      pe.rotation = dobra(-canela);
    }
  }

  // --- O que o menu pode pedir ao robô --------------------------------------

  // Senta no chão: uma perna dobrada e a outra esticada.
  void sentar() {
    const angulos = [(-2.1, -0.45, 0.45), (-1.52, -1.45, 0.15)];
    for (final (i, (quadril, joelho, pe)) in _pernas.indexed) {
      final (coxa, canela, ponta) = angulos[i];
      vm.Quaternion dobra(double a) => vm.Quaternion.axisAngle(v(1, 0, 0), a);
      quadril.rotation = dobra(coxa);
      joelho.rotation = dobra(canela - coxa);
      pe.rotation = dobra(ponta);
    }
  }

  // O 08 riscado à mão atrás da cabeça. Só aparece na última autópsia.
  void riscarNuca() {
    final giz = _luminoso(const Color(0xFFDCE6EC))..emissiveStrength = 0.55;
    // De trás, a esquerda de quem olha é o lado positivo.
    for (final (x, y, raio, alto) in [
      (0.045, 0.15, 0.03, 1.6),
      (-0.045, 0.176, 0.021, 1.0),
      (-0.047, 0.127, 0.026, 1.05),
    ]) {
      _por(
        _cabeca,
        _anel(raio, 0.0055),
        giz,
        v(x, y, -0.147),
        girarX: math.pi / 2,
      ).scale = v(
        1,
        1,
        alto,
      );
    }
  }

  // Vira a cabeça: cima negativo levanta, positivo abaixa.
  void olhar(double cima, double lado) => _cabeca.rotation =
      vm.Quaternion.axisAngle(v(0, 1, 0), lado) *
      vm.Quaternion.axisAngle(v(1, 0, 0), cima);

  // Chamar depois de "atualizar": diminui a luz que o motor teria.
  void enfraquecerMotor(double quanto) {
    _brilhoMotor.emissiveStrength *= quanto;
    _luzMotor.intensity *= quanto;
  }

  // 0 = apagado, 1 = brilho normal.
  void brilhoDoVisor(double quanto) =>
      _brilhoVisor.emissiveStrength = quanto * 4;

  // --- O que a luta pode fazer com o robô ----------------------------------

  // Entrega a próxima placa a cair, ou nada se já acabaram.
  Node? proximaPlaca() => _placas.isEmpty ? null : _placas.removeAt(0);

  // O braço que não soca é o que se solta.
  Node soltarBraco() {
    _bracoPreso = false;
    return _ombroEsq;
  }

  bool _bracoPreso = true;

  // Amassa e escurece a blindagem: 0 = nova, 1 = destruída.
  void amassar(double quanto) {
    if (!_raioXLigado) {
      _blindagem.setBaseColor(
        Color.lerp(cor, const Color(0xFF1E1A18), quanto * 0.65)!.toRgba(),
      );
    }
    _blindagem.roughnessFactor = 0.42 + quanto * 0.45;
    for (var i = 0; i < _placas.length; i++) {
      final lado = i.isEven ? 1.0 : -1.0;
      _placas[i].scale = v(1, 1 - quanto * 0.08, 1 - quanto * 0.35);
      _placas[i].rotation =
          _rotacaoOriginal.putIfAbsent(_placas[i], () => _placas[i].rotation) *
          vm.Quaternion.axisAngle(v(0, 0, 1), lado * quanto * 0.22);
    }
  }

  final Map<Node, vm.Quaternion> _rotacaoOriginal = {};

  // Na autópsia as peças perdidas só somem, para dar para voltar no tempo.
  void mostrarPerdas({required int placas, required bool semBraco}) {
    for (var i = 0; i < _placas.length; i++) {
      _placas[i].visible = i >= placas;
    }
    _ombroEsq.visible = !semBraco;
  }

  // Apaga as luzes de quem perdeu.
  void desligar() {
    for (final luz in [_brilhoVisor, _brilhoMotor, _brilhoBateria]) {
      luz.emissiveStrength = 0;
    }
    _luzMotor.intensity = 0;
  }

  void separar(double quanto) {
    for (final peca in _soltas) {
      peca.separar(quanto);
    }
  }

  // Deixa a blindagem quase invisível para mostrar o que há dentro.
  bool _raioXLigado = false;

  void raioX(bool ligado) {
    _raioXLigado = ligado;
    _blindagem
      ..alphaMode = ligado ? AlphaMode.blend : AlphaMode.opaque
      ..setBaseColor(
        (ligado ? const Color(0xFF4FE3FF).withValues(alpha: 0.12) : cor)
            .toRgba(),
      );
  }

  // Atualiza o que muda o tempo todo: calor, carga, radar e destaque.
  void atualizar({
    required double tempo,
    required double calor,
    required double carga,
    required Grupo? escolhido,
  }) {
    // Motor frio é laranja escuro; quente fica quase branco.
    final cor = Color.lerp(corEnergia, const Color(0xFFFF3A12), calor)!;
    final tremor = 1 + math.sin(tempo * 23) * 0.12 * calor;
    _brilhoMotor
      ..setEmissiveColor(cor.toRgba())
      ..emissiveStrength = (2.5 + calor * 9) * tremor;
    _luzMotor
      ..setColor(cor.toRgba())
      ..intensity = (0.8 + calor * 5) * tremor;
    _brilhoBateria
      ..setEmissiveColor(
        Color.lerp(
          const Color(0xFFFF3030),
          const Color(0xFF5CFF9D),
          carga,
        )!.toRgba(),
      )
      ..emissiveStrength = 0.6 + carga * 3;
    _radar.rotation = vm.Quaternion.axisAngle(v(0, 1, 0), tempo * 2.4);
    for (final fumaca in _fumacas) {
      fumaca.intensidade(calor);
    }

    final pulso = 0.25 + 0.2 * math.sin(tempo * 5);
    for (final MapEntry(:key, :value) in _materiais.entries) {
      for (final material in value) {
        material
          ..setEmissiveColor(const Color(0xFF4FE3FF).toRgba())
          ..emissiveStrength = key == escolhido ? pulso : 0;
      }
    }
  }
}
