import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:material_ui/material_ui.dart' hide Material;
import 'package:vector_math/vector_math.dart' as vm;

import 'cenario.dart' show texturaDeDesgaste;
import 'pecas.dart';
import 'progresso.dart' show Momento;
import 'rivais.dart';
import 'robo.dart' show Pose;
import 'robo3d.dart';

// O cenário do menu: um ferro-velho à noite, com o seu robô.

// O que o robô faz quando você passa por uma opção.
enum Reacao { nenhuma, olhar, motor, braco, apagar }

const _sentado = Pose(
  tronco: -0.2,
  ombro: -0.15,
  cotovelo: -0.3,
  avanco: 0,
  giro: 0.12,
  ombroEsq: -0.1,
  cotoveloEsq: -0.35,
);
const _dePe = Pose(
  tronco: 0.02,
  ombro: 0.08,
  cotovelo: -0.3,
  avanco: 0,
  giro: 0.12,
  ombroEsq: 0.05,
  cotoveloEsq: -0.35,
);

class FerroVelho {
  final Momento momento;
  final cena = Scene();
  final Robo3D robo;
  final _lampada = SpotLight(
    direction: v(0, -1, 0),
    range: 9,
    innerConeAngle: 0.3,
    outerConeAngle: 0.75,
  );

  double _tempo = 0;
  // Valores atuais: chegam aos poucos no que a reação pede.
  double _cima = 0.5;
  double _lado = 0;
  double _visor = 0;
  double _calor = 0.1;

  bool get _emPe => momento == Momento.venceu;

  final Set<int> vencidos;

  // Depois do final: eles foram embora, e só a vela ficou.
  final bool vazio;

  // Onde a vela fica, no chão.
  final (double, double) ondeVela;

  // Quanto a vela está acesa, de 0 a 1.
  double vela = 1;

  FerroVelho(
    this.momento,
    Montagem montagem, {
    this.vencidos = const {},
    this.vazio = false,
    this.ondeVela = (1.05, 0.75),
  }) : robo = Robo3D(montagem: montagem) {
    _chaoECeu();
    _sucata();
    _guindaste();
    _luzes();
    _colocarRobo();
    if (vazio) robo.raiz.visible = false;
    if (_emPe && !vazio) _trofeu();
    if (vencidos.contains(0)) _velaAcesa();
    atualizar(0, Reacao.nenhuma);
  }

  // --- O robô --------------------------------------------------------------
  void _colocarRobo() {
    final lugar = Node(name: 'lugar')
      ..position = _emPe ? v(0, 0, 0.35) : v(0, -0.87, 0)
      ..rotation = vm.Quaternion.axisAngle(v(0, 1, 0), -0.3);
    lugar.add(robo.raiz);
    cena.add(lugar);
    robo.aplicarPose(_emPe ? _dePe : _sentado, 0);
    if (_emPe) return;

    robo
      ..sentar()
      ..amassar(0.55);
    // O braço caído bem na frente da câmera, e uma placa do peito.
    _largar(robo.soltarBraco(), v(-1.2, 0.13, 1.15), 1.45, 0.75);
    _largar(robo.proximaPlaca()!, v(0.62, 0.07, 1.0), 1.5, -0.7);
  }

  // O que sobrou de quem você venceu.
  void _trofeu() {
    if (vencidos.contains(1)) {
      final vela = Robo3D.doRival(rivais[1])..amassar(0.3);
      _largar(vela.soltarBraco(), v(1.35, 0.13, 1.5), 1.45, -0.5);
      _largar(vela.proximaPlaca()!, v(-0.55, 0.06, 1.6), 1.5, 0.4);
    }
    final bigorna = Robo3D.doRival(rivais[0])..amassar(0.4);
    _largar(bigorna.soltarBraco(), v(-1.2, 0.15, 1.15), 1.45, 0.7);
    _largar(bigorna.proximaPlaca()!, v(0.75, 0.08, 1.05), 1.5, -0.6);
    _largar(bigorna.proximaPlaca()!, v(0.5, 0.06, 1.45), -1.5, 0.9);
  }

  // Depois da Bigorna, alguém deixou uma vela acesa no meio da sucata.
  final _chama = PointLight(intensity: 1.2, range: 2.4);
  final _fogo = Node(name: 'fogo');

  void _velaAcesa() {
    final vela = Node(name: 'vela')..position = v(ondeVela.$1, 0, ondeVela.$2);
    vela.add(
      Node(
        mesh: Mesh(
          CylinderGeometry(bottomRadius: 0.045, topRadius: 0.04, height: 0.2),
          _material(0xFFE8DFC8, 0, 0.7),
        ),
      )..position = v(0, 0.1, 0),
    );
    vela.add(
      _fogo
        ..mesh = Mesh(
          SphereGeometry(radius: 0.022, segments: 12, rings: 8),
          UnlitMaterial()..setBaseColor(const Color(0xFFFFE3A0).toRgba()),
        )
        ..position = v(0, 0.235, 0),
    );
    _chama.setColor(const Color(0xFFFFC46B).toRgba());
    vela.add(
      Node()
        ..position = v(0, 0.3, 0.05)
        ..addComponent(PointLightComponent(_chama)),
    );
    cena.add(vela);
  }

  // Deita a peça no chão, virada para um lado.
  void _largar(Node peca, vm.Vector3 onde, double deitar, double virar) {
    peca.parent?.remove(peca);
    peca
      ..position = onde
      ..rotation =
          vm.Quaternion.axisAngle(v(0, 1, 0), virar) *
          vm.Quaternion.axisAngle(v(0, 0, 1), deitar);
    cena.add(peca);
  }

  // --- O lugar -------------------------------------------------------------
  PhysicallyBasedMaterial _material(int cor, double metal, double aspereza) =>
      PhysicallyBasedMaterial()
        ..setBaseColor(Color(cor).toRgba())
        ..baseColorTexture = texturaDeDesgaste()
        ..metallicFactor = metal
        ..roughnessFactor = aspereza;

  late final _escuro = _material(0xFF20262B, 0.7, 0.5);

  void _chaoECeu() {
    // Chão molhado: por isso é tão liso e reflete as luzes.
    cena.add(
      Node(
        mesh: Mesh(
          CuboidGeometry(v(40, 0.1, 40)),
          _material(0xFF1B1F22, 0.2, 0.32),
        ),
      )..position = v(0, -0.05, -6),
    );
    // Uma parede distante, coberta pela neblina, faz o papel do céu.
    cena.add(
      Node(
        mesh: Mesh(
          CuboidGeometry(v(80, 40, 0.1)),
          UnlitMaterial()..setBaseColor(const Color(0xFF1B2A35).toRgba()),
        ),
      )..position = v(0, 10, -20),
    );
  }

  // Montes de sucata. O sorteio tem número fixo, então são sempre iguais.
  void _sucata() {
    final sorteio = math.Random(11);
    final formas = <Geometry>[
      RoundedBoxGeometry(v(0.5, 0.3, 0.4), radius: 0.04, segments: 2),
      RoundedBoxGeometry(v(0.75, 0.05, 0.5), radius: 0.02, segments: 2),
      CylinderGeometry(bottomRadius: 0.07, topRadius: 0.07, height: 1.0),
      CylinderGeometry(bottomRadius: 0.24, topRadius: 0.24, height: 0.6),
      TorusGeometry(radius: 0.26, tubeRadius: 0.09),
      TorusGeometry(radius: 0.22, tubeRadius: 0.035),
    ];
    final metais = [
      _material(0xFF5C3626, 0.5, 0.7),
      _material(0xFF434D55, 0.85, 0.45),
      _escuro,
      _material(0xFF6A5426, 0.4, 0.65),
    ];

    void monte(double x, double z, double raio, double alto, int quantos) {
      for (var i = 0; i < quantos; i++) {
        final angulo = sorteio.nextDouble() * 2 * math.pi;
        final longe = math.sqrt(sorteio.nextDouble());
        final altura = alto * (1 - longe) * (0.6 + sorteio.nextDouble() * 0.4);
        final peca =
            Node(
                mesh: Mesh(
                  formas[sorteio.nextInt(formas.length)],
                  metais[sorteio.nextInt(metais.length)],
                ),
              )
              ..position = v(
                x + math.cos(angulo) * longe * raio,
                altura + 0.1,
                z + math.sin(angulo) * longe * raio,
              )
              ..rotation =
                  vm.Quaternion.axisAngle(v(0, 1, 0), angulo * 3) *
                  vm.Quaternion.axisAngle(v(1, 0, 0), sorteio.nextDouble() * 3)
              ..scale = vm.Vector3.all(
                (0.7 + sorteio.nextDouble() * 0.8) * (z < -4 ? 1.9 : 1),
              );
        if (z < -4) peca.shadowCastingMode = ShadowCastingMode.off;
        cena.add(peca);
      }
    }

    monte(0.25, -1.55, 1.25, 1.7, 38); // onde ele se encosta
    monte(2.5, -2.2, 1.0, 1.0, 14);
    monte(-3.2, -5.2, 2.0, 2.6, 18);
    monte(4.6, -7.0, 2.4, 3.6, 18);
    monte(0.3, -9.0, 2.8, 3.0, 16);
  }

  // A silhueta de um guindaste parado, lá no fundo.
  void _guindaste() {
    void viga(vm.Vector3 onde, vm.Vector3 tamanho, [double inclinar = 0]) {
      cena.add(
        Node(mesh: Mesh(CuboidGeometry(tamanho), _escuro))
          ..position = onde
          ..rotation = vm.Quaternion.axisAngle(v(0, 0, 1), inclinar)
          ..shadowCastingMode = ShadowCastingMode.off,
      );
    }

    viga(v(3.6, 2.6, -8), v(0.32, 5.6, 0.32));
    viga(v(1.6, 5.2, -8), v(6.4, 0.22, 0.22), -0.16);
    viga(v(2.6, 4.6, -8), v(2.4, 0.12, 0.12), 0.75);
    viga(v(-0.9, 4.4, -8), v(0.04, 2.4, 0.04));
    viga(v(-0.9, 3.1, -8), v(0.5, 0.35, 0.3), 0.12);
  }

  void _luzes() {
    void refletor(vm.Vector3 lugar, int cor, double forca, bool sombra) {
      final luz = SpotLight(
        direction: (v(0, 0.6, 0) - lugar).normalized(),
        intensity: forca,
        range: 16,
        innerConeAngle: 0.35,
        outerConeAngle: 0.8,
        castsShadow: sombra,
      )..setColor(Color(cor).toRgba());
      cena.add(
        Node()
          ..position = lugar
          ..addComponent(SpotLightComponent(luz)),
      );
    }

    // Lua por trás, que recorta a silhueta, e um pouco de luz na frente.
    refletor(v(2.6, 5.0, -3.4), 0xFF86B4E6, 120, true);
    refletor(v(-2.6, 3.2, 4.2), 0xFF7FA3C4, _emPe ? 70 : 38, false);

    // Uma lâmpada velha, que falha de vez em quando.
    final lugar = v(1.7, 2.7, 1.7);
    _lampada
      ..direction = (v(0.1, 0.4, 0.4) - lugar).normalized()
      ..setColor(const Color(0xFFFFB366).toRgba());
    cena.add(
      Node()
        ..position = lugar
        ..addComponent(SpotLightComponent(_lampada)),
    );

    cena.environmentSettings = EnvironmentSettings(
      environmentIntensity: 0.3,
      toneMapping: ToneMappingMode.aces,
      bloomEnabled: true,
      bloomThreshold: 1.1,
      bloomIntensity: 0.2,
      fogEnabled: true,
      fogMode: FogMode.exponentialSquared,
      fogColor: vm.Vector3(0.026, 0.054, 0.084),
      fogDensity: 0.1,
      vignetteEnabled: true,
      vignetteIntensity: 0.6,
    );
  }

  // --- A vida do cenário ---------------------------------------------------
  void atualizar(double dt, Reacao reacao) {
    _tempo += dt;
    final suave = math.min(1.0, dt * 4);

    // Acordado: o visor fica aceso mesmo sem você apontar para nada.
    final acordado = momento != Momento.inicio;
    final (cima, lado, visor, calor) = switch (reacao) {
      Reacao.nenhuma => (acordado ? 0.2 : 0.5, 0.0, acordado ? 0.7 : 0.0, 0.1),
      Reacao.olhar => (-0.12, 0.3, 1.0, 0.25),
      Reacao.motor => (0.42, 0.0, 0.6, 0.95),
      Reacao.braco => (0.4, -0.45, 0.8, 0.1),
      Reacao.apagar => (0.55, 0.0, 0.0, 0.0),
    };
    _cima += (cima - _cima) * suave;
    _lado += (lado - _lado) * suave;
    _visor += (visor - _visor) * suave;
    _calor += (calor - _calor) * suave;

    // Apagado, ele ainda dá uma piscada fraca de tempos em tempos.
    final ciclo = _tempo % 5;
    final piscada = ciclo > 4.5 && math.sin(_tempo * 60) > 0 ? 0.35 : 0.0;
    final respiro = (math.sin(_tempo * 1.3) + 1) / 2;
    robo
      ..aplicarPose(_emPe ? _dePe : _sentado, acordado ? respiro : 0)
      ..olhar(_cima, _lado)
      ..atualizar(
        tempo: _tempo,
        calor: _calor,
        carga: acordado ? 1 : 0.1,
        escolhido: reacao == Reacao.braco ? Grupo.bracos : null,
      )
      ..brilhoDoVisor(math.max(_visor, acordado ? 0 : piscada));
    // Na primeira vez, o motor é só uma brasa até você passar pela Oficina.
    if (!acordado) robo.enfraquecerMotor(0.12 + _calor * 0.9);

    // A lâmpada falha por um instante a cada sete segundos.
    final falha = _tempo % 7 > 6.6 && math.sin(_tempo * 47) > 0.1;
    _lampada.intensity = falha ? 4 : 13;
    _chama.intensity =
        (1.1 + 0.2 * math.sin(_tempo * 7) + 0.12 * math.sin(_tempo * 17)) *
        vela *
        (vazio ? 2.2 : 1);
    _fogo
      ..visible = vela > 0
      ..scale = v(0.8, 1.9, 0.8) * math.max(0.05, vela);
  }
}
