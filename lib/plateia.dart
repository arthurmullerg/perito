import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:material_ui/material_ui.dart' hide Material;
import 'package:vector_math/vector_math.dart' as vm;

import 'cenario.dart' show texturaDeDesgaste;
import 'ritmo.dart';

// Quem assiste: robôs de três tipos, apoiados na grade. Eles batem no metal,
// levantam os braços, comemoram e se calam. Tudo só visual.

vm.Vector3 _v(double x, double y, double z) => vm.Vector3(x, y, z);

const alturaDaGrade = 0.85;

// Tamanho do tronco e da cabeça de cada tipo.
const _tipos = [
  (tronco: (0.46, 0.5, 0.3), cabeca: (0.3, 0.24, 0.26)), // caixa
  (tronco: (0.5, 0.56, 0.42), cabeca: (0.32, 0.3, 0.32)), // barril
  (tronco: (0.28, 0.68, 0.22), cabeca: (0.2, 0.32, 0.22)), // magro
];

// Metais velhos. Multiplicam a cor do material.
final _pinturas = [
  vm.Vector4(1, 1, 1, 1),
  vm.Vector4(1.25, 0.72, 0.45, 1), // ferrugem
  vm.Vector4(0.6, 0.85, 1.1, 1), // azulado
  vm.Vector4(1.1, 1.0, 0.65, 1), // latão
  vm.Vector4(0.6, 0.62, 0.65, 1), // chumbo
];

// Um robô da plateia. O sorteio só acontece uma vez, quando ele nasce.
class _Robo {
  final vm.Matrix4 lugar;
  final int tipo;
  final double alto;
  final double coragem; // de 0 a 1: quem tem pouca só bate quando esquenta
  final double pressa; // o quão rápido reage
  final double fase;
  double inclina = 0, braco = 0, cabeca = 0, pulo = 0;
  _Robo(this.lugar, this.tipo, this.alto, this.coragem, this.pressa, this.fase);
}

class Plateia {
  final no = Node(name: 'plateia');
  final ritmo = Ritmo();

  final List<_Robo> _robos = [];
  double _tempo = 0;
  double _vida = 1;

  static PhysicallyBasedMaterial _olho(Color cor) => PhysicallyBasedMaterial()
    ..setBaseColor(Colors.black.toRgba())
    ..setEmissiveColor(cor.toRgba());
  final _azul = _olho(const Color(0xFF4FE3FF));
  final _laranja = _olho(const Color(0xFFFFA63D));

  // Um lote para cada forma: a plateia toda é desenhada em poucas vezes.
  late final InstancedMesh _troncosDeCaixa, _troncosDeBarril;
  late final InstancedMesh _cabecas, _cupulas, _barras, _punhos;
  late final InstancedMesh _olhosAzuis, _olhosLaranja;

  // andares: distância do centro e altura do piso. vago: onde não há ninguém.
  Plateia(
    List<(double, double)> andares,
    bool Function(double angulo, double longe) vago,
  ) {
    final metal = PhysicallyBasedMaterial()
      ..setBaseColor(const Color(0xFF66717A).toRgba())
      ..baseColorTexture = texturaDeDesgaste()
      ..metallicFactor = 0.35
      ..roughnessFactor = 0.62;
    InstancedMesh lote(Geometry forma, Material material) {
      final novo = InstancedMesh(geometry: forma, material: material);
      no.add(
        Node()
          ..addComponent(InstancedMeshComponent(novo))
          ..frustumCulled = false
          ..shadowCastingMode = ShadowCastingMode.off,
      );
      return novo;
    }

    final caixa = CuboidGeometry(_v(1, 1, 1));
    final barril = CylinderGeometry(
      bottomRadius: 0.42,
      topRadius: 0.5,
      height: 1,
      radialSegments: 14,
    );
    final bola = SphereGeometry(radius: 0.5, segments: 14, rings: 9);
    _troncosDeCaixa = lote(caixa, metal);
    _troncosDeBarril = lote(barril, metal);
    _cabecas = lote(caixa, metal);
    _cupulas = lote(bola, metal);
    _barras = lote(caixa, metal);
    _punhos = lote(caixa, metal);
    _olhosAzuis = lote(caixa, _azul);
    _olhosLaranja = lote(caixa, _laranja);

    // O sorteio tem número fixo (3): a plateia é sempre a mesma.
    final sorteio = math.Random(3);
    final zero = vm.Matrix4.zero();
    for (final (longe, piso) in andares) {
      final quantos = longe < 8 ? 26 : 34;
      for (var i = 0; i < quantos; i++) {
        final a = (i + sorteio.nextDouble() * 0.4) * 2 * math.pi / quantos;
        final alto = 0.95 + sorteio.nextDouble() * 0.35;
        final tipo = sorteio.nextInt(3);
        final coragem = sorteio.nextDouble();
        final pressa = 5 + sorteio.nextDouble() * 8;
        final fase = sorteio.nextDouble() * 6;
        if (vago(a, longe)) continue;
        // A um braço de distância da grade.
        final d = longe - 0.72 + 0.5 * alto;
        final robo = _Robo(
          vm.Matrix4.compose(
            _v(math.cos(a) * d, piso + 0.05, math.sin(a) * d),
            vm.Quaternion.axisAngle(_v(0, 1, 0), -a - math.pi / 2),
            _v(alto, alto, alto),
          ),
          tipo,
          alto,
          coragem,
          pressa,
          fase,
        );
        final cor = _pinturas[_robos.length % _pinturas.length];
        (tipo == 1 ? _troncosDeBarril : _troncosDeCaixa).addInstance(
          zero,
          color: cor,
        );
        (tipo == 1 ? _cupulas : _cabecas).addInstance(zero, color: cor);
        (_robos.length % 5 == 0 ? _olhosLaranja : _olhosAzuis).addInstance(
          zero,
        );
        // Duas pernas, dois braços e uma antena.
        for (var j = 0; j < 5; j++) {
          _barras.addInstance(zero, color: cor);
        }
        _punhos
          ..addInstance(zero, color: cor)
          ..addInstance(zero, color: cor);
        _robos.add(robo);
      }
    }
    viver(0);
  }

  // --- O que a luta conta ---------------------------------------------------
  // Um robô travou: as batidas param por um instante.
  void prenderOFolego(double segundos) => ritmo.calar(segundos);

  void acesa(double quanto) => _vida = quanto;

  List<Batida> viver(double dt) {
    _tempo += dt;
    final batidas = ritmo.andar(dt);
    _azul.emissiveStrength = _laranja.emissiveStrength = 2 * _vida;

    final animo = ritmo.animo;
    final festa = animo == Animo.festa
        ? ((ritmo.tempo - 0.9) * 4).clamp(0.0, 1.0) *
              (1 - ((ritmo.tempo - 3.6) / 1.5).clamp(0.0, 1.0))
        : 0.0;
    final luto = animo == Animo.luto
        ? ((ritmo.tempo - 1.2) / 1.2).clamp(0.0, 1.0)
        : 0.0;

    for (final r in _robos) {
      final suave = math.min(1.0, dt * r.pressa);
      final bate =
          animo == Animo.torcendo &&
          !ritmo.calada &&
          r.coragem < 0.3 + 0.75 * ritmo.tensao;
      // O corpo chega aos poucos onde o sentimento manda.
      // Cada um balança no seu tempo: ninguém se mexe igual ao vizinho.
      final querInclinar =
          0.08 + 0.05 * math.sin(_tempo * 0.9 + r.fase * 3) + 0.12 * luto;
      r.inclina += (querInclinar - r.inclina) * suave;
      final querCabeca = 0.55 * luto + 0.05 * math.sin(_tempo + r.fase);
      r.cabeca += (querCabeca - r.cabeca) * suave;
      // De tempos em tempos, um ou outro ergue os braços e torce.
      final vontade = math.sin(_tempo * (0.45 + 0.3 * r.coragem) + r.fase * 5);
      final torce = animo == Animo.torcendo
          ? ((vontade - 0.5 + 0.25 * ritmo.tensao) * 5).clamp(0.0, 1.0)
          : 0.0;
      // O braço acompanha a batida sem atraso, para casar com o som.
      final alturaDoBraco = bate ? ritmo.braco * (0.5 + 0.5 * ritmo.tensao) : 0;
      final alvo =
          alturaDoBraco +
          torce * (0.95 + 0.25 * math.sin(_tempo * 7 + r.fase)) +
          festa * (1.25 + 0.45 * math.sin(_tempo * 13 + r.fase));
      r.braco += (alvo - r.braco) * (bate ? 1 : math.min(1, dt * 12));
      r.pulo =
          festa *
              math.max(0, math.sin(_tempo * 9 + r.fase)) *
              0.13 *
              r.coragem -
          (bate ? 0.03 * (1 - ritmo.braco) : 0);
    }
    _posicionar();
    return batidas;
  }

  // --- Coloca cada parte de cada robô no lugar -------------------------------
  void _posicionar() {
    final troncosA = <vm.Matrix4>[], troncosB = <vm.Matrix4>[];
    final cabecas = <vm.Matrix4>[], cupulas = <vm.Matrix4>[];
    final barras = <vm.Matrix4>[], punhos = <vm.Matrix4>[];
    final azuis = <vm.Matrix4>[], laranjas = <vm.Matrix4>[];

    for (final (n, r) in _robos.indexed) {
      final (:tronco, :cabeca) = _tipos[r.tipo];
      final (tx, ty, tz) = tronco;
      final (cx, cy, cz) = cabeca;
      vm.Matrix4 parte(vm.Matrix4 pai, vm.Vector3 onde, vm.Vector3 tamanho) =>
          pai.clone()
            ..translateByVector3(onde)
            ..scaleByVector3(tamanho);

      final base = r.lugar.clone()
        ..translateByVector3(_v(0, math.max(0, r.pulo), 0));
      for (final lado in const [-1.0, 1.0]) {
        barras.add(
          parte(base, _v(lado * tx * 0.27, 0.28, 0), _v(0.11, 0.56, 0.13)),
        );
      }
      // Tudo acima da cintura se inclina junto.
      final corpo = r.lugar.clone()
        ..translateByVector3(_v(0, 0.54 + r.pulo, 0))
        ..rotateX(r.inclina);
      (r.tipo == 1 ? troncosB : troncosA).add(
        parte(corpo, _v(0, ty / 2, 0), _v(tx, ty, tz)),
      );
      final pescoco = corpo.clone()
        ..translateByVector3(_v(0, ty + 0.03, 0))
        ..rotateY(0.22 * math.sin(_tempo * 0.5 + r.fase * 2))
        ..rotateX(r.cabeca);
      (r.tipo == 1 ? cupulas : cabecas).add(
        parte(pescoco, _v(0, cy / 2, 0), _v(cx, cy, cz)),
      );
      barras.add(
        parte(pescoco, _v(cx * 0.35, cy + 0.07, 0), _v(0.018, 0.2, 0.018)),
      );
      // Visor largo na caixa, olho único no barril, fresta em pé no magro.
      (n % 5 == 0 ? laranjas : azuis).add(
        parte(pescoco, _v(0, cy * 0.55, cz / 2), switch (r.tipo) {
          0 => _v(0.2, 0.04, 0.03),
          1 => _v(0.1, 0.055, 0.05),
          _ => _v(0.045, 0.17, 0.03),
        }),
      );
      // Em repouso, o punho fica apoiado na grade.
      final ombro = 0.54 + ty * 0.85;
      final repouso = math.atan2(alturaDaGrade / r.alto + 0.05 - ombro, 0.46);
      for (final lado in const [-1.0, 1.0]) {
        // No ritmo, o braço direito bate mais alto que o esquerdo.
        final sobe = r.braco * (lado > 0 ? 1 : 0.6);
        final braco = corpo.clone()
          ..translateByVector3(_v(lado * (tx / 2 + 0.06), ty * 0.85, 0))
          ..rotateX(-r.inclina - repouso - sobe * 1.15);
        barras.add(parte(braco, _v(0, 0, 0.22), _v(0.085, 0.085, 0.46)));
        punhos.add(parte(braco, _v(0, 0, 0.48), _v(0.14, 0.13, 0.14)));
      }
    }

    void passar(InstancedMesh lote, List<vm.Matrix4> novos) =>
        lote.updateInstanceTransforms((velhos) {
          for (var i = 0; i < novos.length; i++) {
            velhos[i].setFrom(novos[i]);
          }
        }, recomputeWinding: false);
    passar(_troncosDeCaixa, troncosA);
    passar(_troncosDeBarril, troncosB);
    passar(_cabecas, cabecas);
    passar(_cupulas, cupulas);
    passar(_barras, barras);
    passar(_punhos, punhos);
    passar(_olhosAzuis, azuis);
    passar(_olhosLaranja, laranjas);
  }
}
