import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_scene/scene.dart';
import 'package:material_ui/material_ui.dart' hide Material;
import 'package:vector_math/vector_math.dart' as vm;

import 'fundicao.dart';

// A oficina escura: chão, plataforma, luzes e efeitos de câmera.
class Cenario {
  final cena = Scene();
  final _varredura = Node(name: 'varredura');

  // Na luta, os refletores giram com o ringue: os robôs nunca ficam no escuro.
  final refletores = Node(name: 'refletores');

  // A Fundição em volta do ringue. Só existe quando arena = true.
  Fundicao? fundicao;

  Cenario({bool arena = false}) {
    if (arena) {
      fundicao = Fundicao(cena);
    } else {
      _oficina();
    }
    _sensor();
    _luzes(arena);
  }

  void _oficina() {
    const raio = 1.35;
    final concreto = PhysicallyBasedMaterial()
      ..setBaseColor(const Color(0xFF30383F).toRgba())
      ..baseColorTexture = texturaDeDesgaste()
      ..metallicFactor = 0.1
      ..roughnessFactor = 0.65;
    final aco = PhysicallyBasedMaterial()
      ..setBaseColor(const Color(0xFF3B444C).toRgba())
      ..baseColorTexture = texturaDeDesgaste()
      ..metallicFactor = 0.85
      ..roughnessFactor = 0.45;
    final neon = PhysicallyBasedMaterial()
      ..setBaseColor(Colors.black.toRgba())
      ..setEmissiveColor(const Color(0xFFFF9A3D).toRgba())
      ..emissiveStrength = 3;

    cena.add(
      Node(
        mesh: Mesh(
          CylinderGeometry(
            bottomRadius: 9,
            topRadius: 9,
            height: 0.1,
            radialSegments: 64,
          ),
          concreto,
        ),
      )..position = vm.Vector3(0, -0.17, 0),
    );
    // Plataforma giratória
    cena.add(
      Node(
        mesh: Mesh(
          CylinderGeometry(
            bottomRadius: raio,
            topRadius: raio - 0.05,
            height: 0.12,
            radialSegments: 72,
          ),
          aco,
        ),
      )..position = vm.Vector3(0, -0.06, 0),
    );
    cena.add(
      Node(
        mesh: Mesh(
          TorusGeometry(
            radius: raio + 0.01,
            tubeRadius: 0.014,
            radialSegments: 96,
            tubularSegments: 8,
          ),
          neon,
        ),
      )..position = vm.Vector3(0, -0.05, 0),
    );
  }

  // Anel do sensor, que sobe e desce em volta do robô
  void _sensor() {
    final sensor = UnlitMaterial()
      ..setBaseColor(const Color(0xFF4FE3FF).toRgba());
    _varredura.addMesh(
      Mesh(
        TorusGeometry(
          radius: 1.05,
          tubeRadius: 0.008,
          radialSegments: 96,
          tubularSegments: 6,
        ),
        sensor,
      ),
    );
    _varredura.visible = false;
    cena.add(_varredura);
  }

  void _luzes(bool arena) {
    cena.add(refletores);
    // Luz principal, de cima, como uma lâmpada de oficina
    _refletor(
      vm.Vector3(1.6, 4.6, 2.6),
      const Color(0xFFFFE2BD),
      arena ? 175 : 130,
      true,
    );
    // Contraluz azul, que recorta a silhueta por trás
    _refletor(vm.Vector3(-2.6, 3.0, -2.8), const Color(0xFF5AA9FF), 60, false);
    _refletor(vm.Vector3(2.8, 2.2, -2.4), const Color(0xFFFF8A4A), 22, false);

    cena.environmentSettings = EnvironmentSettings(
      environmentIntensity: 0.4,
      toneMapping: ToneMappingMode.aces,
      bloomEnabled: true,
      bloomThreshold: 1.1,
      bloomIntensity: 0.16,
      fogEnabled: true,
      fogMode: FogMode.exponentialSquared,
      fogColor: arena
          ? vm.Vector3(0.006, 0.013, 0.024)
          : vm.Vector3(0.003, 0.005, 0.007),
      fogDensity: arena ? 0.042 : 0.14,
      vignetteEnabled: true,
      vignetteIntensity: 0.4,
    );
  }

  void _refletor(vm.Vector3 lugar, Color cor, double forca, bool sombra) {
    final alvo = vm.Vector3(0, 1.1, 0);
    final luz = SpotLight(
      direction: (alvo - lugar).normalized(),
      intensity: forca,
      range: 14,
      innerConeAngle: 0.25,
      outerConeAngle: 0.6,
      castsShadow: sombra,
    )..setColor(cor.toRgba());
    refletores.add(
      Node()
        ..position = lugar
        ..addComponent(SpotLightComponent(luz)),
    );
  }

  void varrer(bool ligado, double tempo) {
    _varredura
      ..visible = ligado
      ..position = vm.Vector3(0, 1.15 + math.sin(tempo * 1.3) * 1.1, 0);
  }
}

// Faíscas: um jato muito curto no ponto da pancada.
class Faiscas {
  final no = Node(name: 'faiscas');
  final _saida = Spawner(rate: 0);
  double _restante = 0;

  Faiscas() {
    final sistema = ParticleSystem(
      maxParticles: 200,
      shape: const SphereEmitterShape(radius: 0.05),
      spawner: _saida,
      lifetime: const UniformFloat(0.2, 0.6),
      startSpeed: const UniformFloat(1.5, 5),
      startSize: const UniformFloat(0.02, 0.05),
      gravity: vm.Vector3(0, -7, 0),
      modules: [
        ColorOverLifeModule(
          GradientColor(
            ColorGradient([
              ColorStop(0, vm.Vector4(6, 4.5, 2.4, 1)),
              ColorStop(0.5, vm.Vector4(4, 1.6, 0.3, 1)),
              ColorStop(1, vm.Vector4(1, 0.1, 0, 0)),
            ]),
          ),
        ),
      ],
    );
    no.addComponent(
      ParticleEmitterComponent(
        system: sistema,
        material: SpriteMaterial(colorTexture: texturaDeFumaca()),
      ),
    );
  }

  void estourar(vm.Vector3 lugar) {
    no.position = lugar;
    _restante = 0.06;
  }

  void atualizar(double dt) {
    _saida.rate = _restante > 0 ? 1100 : 0;
    _restante -= dt;
  }
}

// Fumaça: muitas imagens borradas que sobem, crescem e somem.
class Fumaca {
  final no = Node(name: 'fumaca');
  final _saida = Spawner(rate: 0);

  Fumaca() {
    final sistema = ParticleSystem(
      maxParticles: 160,
      shape: ConeEmitterShape(angle: 0.18, radius: 0.02),
      spawner: _saida,
      lifetime: const UniformFloat(1.6, 2.8),
      startSpeed: const UniformFloat(0.35, 0.7),
      startSize: const UniformFloat(0.12, 0.22),
      startRotation: const UniformFloat(0, 6.28),
      startAngularVelocity: const UniformFloat(-0.6, 0.6),
      modules: [
        SizeOverLifeModule(
          CurveFloat(
            ParticleCurve([
              const ParticleKeyframe(0, 0.6),
              const ParticleKeyframe(1, 3.4),
            ]),
          ),
        ),
        ColorOverLifeModule(
          GradientColor(
            ColorGradient([
              ColorStop(0, vm.Vector4(0.5, 0.32, 0.2, 0)),
              ColorStop(0.12, vm.Vector4(0.34, 0.32, 0.3, 0.4)),
              ColorStop(0.5, vm.Vector4(0.2, 0.21, 0.22, 0.22)),
              ColorStop(1, vm.Vector4(0.1, 0.11, 0.12, 0)),
            ]),
          ),
        ),
        TurbulenceModule(strength: 0.16, frequency: 1.2),
        const RotationModule(),
      ],
    );
    no.addComponent(
      ParticleEmitterComponent(
        system: sistema,
        material: SpriteMaterial(colorTexture: texturaDeFumaca()),
      ),
    );
  }

  // Só começa a sair quando o motor passa de metade do calor.
  void intensidade(double calor) {
    _saida.rate = calor < 0.5 ? 0 : (calor - 0.5) * 2 * 26;
  }
}

// --- Imagens criadas por código, sem baixar nada ---------------------------

TextureSource? _desgastePronto;

// Manchas e arranhões claros e escuros, para o metal parecer usado.
TextureSource texturaDeDesgaste() {
  if (_desgastePronto != null) return _desgastePronto!;
  const lado = 256;
  final sorteio = math.Random(7);
  final brilho = Float32List(lado * lado)..fillRange(0, lado * lado, 0.86);

  // Manchas
  for (var i = 0; i < 90; i++) {
    final cx = sorteio.nextInt(lado), cy = sorteio.nextInt(lado);
    final raio = 5 + sorteio.nextInt(24);
    final forca = (sorteio.nextDouble() - 0.62) * 0.3;
    for (var y = -raio; y <= raio; y++) {
      for (var x = -raio; x <= raio; x++) {
        final d = math.sqrt(x * x + y * y) / raio;
        if (d >= 1) continue;
        final p = ((cy + y) % lado) * lado + (cx + x) % lado;
        brilho[p] += forca * (1 - d);
      }
    }
  }
  // Arranhões
  for (var i = 0; i < 70; i++) {
    var x = sorteio.nextDouble() * lado, y = sorteio.nextDouble() * lado;
    final angulo = sorteio.nextDouble() * math.pi;
    final tamanho = 8 + sorteio.nextInt(46);
    final forca = sorteio.nextBool() ? 0.22 : -0.3;
    for (var j = 0; j < tamanho; j++) {
      brilho[(y.floor() % lado) * lado + x.floor() % lado] += forca;
      x += math.cos(angulo);
      y += math.sin(angulo);
    }
  }

  final pixels = Uint8List(lado * lado * 4);
  for (var i = 0; i < lado * lado; i++) {
    final b = brilho[i] + (sorteio.nextDouble() - 0.5) * 0.05;
    final valor = (b.clamp(0.0, 1.0) * 255).round();
    pixels[i * 4] = valor;
    pixels[i * 4 + 1] = valor;
    pixels[i * 4 + 2] = valor;
    pixels[i * 4 + 3] = 255;
  }
  return _desgastePronto = Texture2D.fromPixels(pixels, lado, lado);
}

// Uma bolinha branca com a borda sumindo.
TextureSource texturaDeFumaca() {
  const lado = 64;
  final pixels = Uint8List(lado * lado * 4);
  for (var y = 0; y < lado; y++) {
    for (var x = 0; x < lado; x++) {
      final dx = (x - 31.5) / 32, dy = (y - 31.5) / 32;
      final d = math.sqrt(dx * dx + dy * dy).clamp(0.0, 1.0);
      final i = (y * lado + x) * 4;
      pixels[i] = pixels[i + 1] = pixels[i + 2] = 255;
      pixels[i + 3] = (math.pow(1 - d, 1.6) * 255).round();
    }
  }
  return Texture2D.fromPixels(pixels, lado, lado);
}
