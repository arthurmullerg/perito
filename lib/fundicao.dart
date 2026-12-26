import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_scene/scene.dart';
import 'package:material_ui/material_ui.dart' hide Material;
import 'package:vector_math/vector_math.dart' as vm;

import 'cenario.dart' show texturaDeDesgaste, texturaDeFumaca;
import 'plateia.dart';
import 'ritmo.dart' show Batida;

// A Fundição: onde os robôs eram feitos. Hoje só serve para vê-los cair.
//
// Tudo é só visual: nada aqui muda o resultado da luta. A luta avisa o que
// aconteceu (golpe, nocaute, motor quente) e a fábrica reage.

const raioDoRingue = 3.5;

// Laranja embaixo, azul em cima.
const _brasa = Color(0xFFFF6A1A);
const _noite = Color(0xFF5E9BD6);

vm.Vector3 _v(double x, double y, double z) => vm.Vector3(x, y, z);

// Um lugar em volta do ringue: ângulo, distância e altura. Quem está ali fica
// de frente para o centro.
vm.Matrix4 _emVolta(
  double angulo,
  double longe,
  double y,
  vm.Vector3 tamanho,
) => vm.Matrix4.compose(
  _v(math.cos(angulo) * longe, y, math.sin(angulo) * longe),
  vm.Quaternion.axisAngle(_v(0, 1, 0), -angulo - math.pi / 2),
  tamanho,
);

class Fundicao {
  final Scene _cena;
  final plateia = Plateia(_andares, _noVao);

  double _tempo = 0;
  double _abalo = 0; // sobe na pancada e some devagar
  double _calor = 0; // o motor mais quente do ringue
  double _despejo = 0; // 1 no nocaute: o caldeirão vira
  double _vida = 1; // 0 = a fábrica adormeceu

  final _correntes = Node(name: 'correntes');
  final _canal = Node(name: 'canal');
  final List<Node> _potes = [];
  final List<Node> _jorros = [];
  final List<Node> _ganchos = [];
  final List<Node> _engrenagens = [];
  final List<PointLight> _luzesDeBaixo = [];
  final List<PointLight> _luzesDosJorros = [];
  final _poeira = Spawner(rate: 0);

  final _ferro = _metal(0xFF3A4249, 0.8, 0.5);
  final _escuro = _metal(0xFF1B2228, 0.5, 0.75);
  final _tijolo = _metal(0xFF4A535B, 0.1, 0.9);
  final _elo = _metal(0xFF59636B, 0.95, 0.35);
  final _fogo = _luz(_brasa, 3);
  final _janela = _luz(_noite, 0.3);
  late final _derretido = PhysicallyBasedMaterial()
    ..setBaseColor(const Color(0xFF14100E).toRgba())
    ..roughnessFactor = 0.9
    ..doubleSided = true
    ..setEmissiveColor(Colors.white.toRgba())
    ..emissiveTexture = _texturaDeLava();

  static final _cubo = CuboidGeometry(_v(1, 1, 1));

  Fundicao(this._cena) {
    _ringue();
    _pocoDeMetal();
    _passarelas();
    _cena.add(plateia.no);
    _paredes();
    _caldeiroes.forEach(_fazerCaldeirao);
    _pendurarGanchos();
    _girarEngrenagens();
    _ar();
    viver(0);
  }

  // --- O que a luta conta ---------------------------------------------------

  // Uma pancada: as correntes tremem e cai poeira do teto.
  void golpe(double forca) {
    _abalo = math.min(1.4, math.max(_abalo, forca));
  }

  // Alguém caiu: o caldeirão despeja e clareia tudo.
  void nocaute() {
    _despejo = 1;
    _abalo = 1.4;
  }

  // 1 = fábrica acesa e plateia olhando; 0 = todo mundo foi embora.
  void acesa(double quanto) {
    _vida = quanto;
    plateia.acesa(quanto);
  }

  // Devolve as batidas da plateia, para quem quiser fazer barulho com elas.
  List<Batida> viver(double dt, {double calor = 0}) {
    _tempo += dt;
    _calor += (calor - _calor) * math.min(1, dt * 1.5);
    _abalo = math.max(0, _abalo - dt * 1.3);
    _despejo = math.max(0, _despejo - dt * 0.4);

    // O metal respira, e brilha mais quando um motor esquenta.
    final brasa =
        (0.25 + 0.75 * _vida) *
        (0.85 + 0.08 * math.sin(_tempo * 1.7) + 0.7 * _calor + 0.8 * _despejo);
    _derretido.emissiveStrength = 1.5 * brasa;
    _fogo.emissiveStrength = 2.4 * brasa;
    for (var i = 0; i < _luzesDeBaixo.length; i++) {
      _luzesDeBaixo[i].intensity =
          3.2 * brasa * (1 + 0.1 * math.sin(_tempo * 5 + i * 2));
    }
    _canal.rotation = vm.Quaternion.axisAngle(_v(0, 1, 0), _tempo * 0.02);

    _correntes.position = _v(
      math.sin(_tempo * 41) * 0.012 * _abalo,
      math.sin(_tempo * 53) * 0.03 * _abalo,
      0,
    );
    for (var i = 0; i < _ganchos.length; i++) {
      final quanto = 0.035 + 0.05 * _abalo;
      _ganchos[i].rotation = vm.Quaternion.axisAngle(
        _v(1, 0, i.isEven ? 0.6 : -0.6)..normalize(),
        math.sin(_tempo * 1.1 + i * 1.9) * quanto,
      );
    }
    for (var i = 0; i < _engrenagens.length; i++) {
      _engrenagens[i].rotation = vm.Quaternion.axisAngle(
        _v(0, 0, 1),
        _tempo * (i.isEven ? 0.12 : -0.17) * (0.3 + 0.7 * _vida),
      );
    }

    // Sempre cai um fio de metal; no nocaute ele vira uma cachoeira.
    final vira = Curves.easeOut.transform(_despejo);
    final fio = 0.22 + 2.6 * vira;
    for (var i = 0; i < _caldeiroes.length; i++) {
      _jorros[i].scale = _v(fio, 1, fio);
      _potes[i].rotation = vm.Quaternion.axisAngle(
        _v(1, 0, 0),
        0.12 + 0.3 * vira,
      );
      _luzesDosJorros[i].intensity = (14 + 130 * vira) * (0.3 + 0.7 * _vida);
    }
    _poeira.rate = _abalo > 0.7 ? 90 : 0;
    return plateia.viver(dt);
  }

  // --- Ferramentas ----------------------------------------------------------

  static PhysicallyBasedMaterial _metal(int cor, double metal, double fosco) =>
      PhysicallyBasedMaterial()
        ..setBaseColor(Color(cor).toRgba())
        ..baseColorTexture = texturaDeDesgaste()
        ..metallicFactor = metal
        ..roughnessFactor = fosco;

  static PhysicallyBasedMaterial _luz(Color cor, double forca) =>
      PhysicallyBasedMaterial()
        ..setBaseColor(Colors.black.toRgba())
        ..setEmissiveColor(cor.toRgba())
        ..emissiveStrength = forca;

  // Muitas cópias da mesma forma, desenhadas de uma vez só. É isso que deixa
  // a fábrica cheia de peças sem perder velocidade.
  Node _copias(Geometry forma, Material material, List<vm.Matrix4> onde) {
    final lote = InstancedMesh(geometry: forma, material: material);
    onde.forEach(lote.addInstance);
    return Node()
      ..addComponent(InstancedMeshComponent(lote))
      ..shadowCastingMode = ShadowCastingMode.off;
  }

  Node _peca(Geometry forma, Material material, vm.Vector3 onde) =>
      Node(mesh: Mesh(forma, material))
        ..position = onde
        ..shadowCastingMode = ShadowCastingMode.off;

  // --- O ringue -------------------------------------------------------------

  void _ringue() {
    const r = raioDoRingue;
    _cena
      ..add(
        _peca(
          CylinderGeometry(
            bottomRadius: r + 0.12,
            topRadius: r,
            height: 0.9,
            radialSegments: 64,
          ),
          _ferro,
          _v(0, -0.45, 0),
        ),
      )
      ..add(
        _peca(
          TorusGeometry(
            radius: r + 0.02,
            tubeRadius: 0.05,
            radialSegments: 80,
            tubularSegments: 8,
          ),
          _elo,
          _v(0, -0.02, 0),
        ),
      )
      // Frestas no chão, com a luz do metal passando por baixo.
      ..add(
        _copias(_cubo, _fogo, [
          for (var i = 0; i < 48; i++)
            if (i % 6 != 0)
              _emVolta(i * math.pi / 24, r - 0.7, 0.0, _v(0.045, 0.012, 0.5)),
        ]),
      )
      // Emendas da chapa e parafusos.
      ..add(
        _copias(_cubo, _escuro, [
          for (var i = 0; i < 8; i++)
            _emVolta(i * math.pi / 4, r / 2, 0.0, _v(0.025, 0.01, r - 0.2)),
        ]),
      )
      ..add(
        _copias(
          CylinderGeometry(
            bottomRadius: 0.05,
            topRadius: 0.04,
            height: 0.03,
            radialSegments: 8,
          ),
          _elo,
          [
            for (var i = 0; i < 16; i++)
              _emVolta(i * math.pi / 8 + 0.09, r - 0.25, 0.01, _v(1, 1, 1)),
            for (var i = 0; i < 8; i++)
              _emVolta(i * math.pi / 4 + 0.16, 1.1, 0.01, _v(1, 1, 1)),
          ],
        ),
      );

    // Postes grossos, com uma brasa em cima.
    const beira = r - 0.1;
    double angulo(int i) => i * math.pi / 4 + math.pi / 8;
    _cena
      ..add(
        _copias(_cubo, _ferro, [
          for (var i = 0; i < 8; i++) ...[
            _emVolta(angulo(i), beira, 0.42, _v(0.11, 0.84, 0.11)),
            _emVolta(angulo(i), beira, 0.05, _v(0.24, 0.1, 0.24)),
          ],
        ]),
      )
      ..add(
        _copias(_cubo, _fogo, [
          for (var i = 0; i < 8; i++)
            _emVolta(angulo(i), beira, 0.87, _v(0.08, 0.06, 0.08)),
        ]),
      );

    // Correntes no lugar das cordas, com barriga entre um poste e outro.
    final elos = <vm.Matrix4>[];
    for (final altura in [0.42, 0.76]) {
      for (var i = 0; i < 8; i++) {
        final a = _emVolta(
          angulo(i),
          beira,
          altura,
          _v(1, 1, 1),
        ).getTranslation();
        final b = _emVolta(
          angulo(i + 1),
          beira,
          altura,
          _v(1, 1, 1),
        ).getTranslation();
        final aoLongo = math.atan2(-(b.z - a.z), b.x - a.x);
        const quantos = 26;
        for (var j = 0; j < quantos; j++) {
          final t = (j + 0.5) / quantos;
          final ponto = a + (b - a) * t
            ..y -= math.sin(math.pi * t) * 0.13;
          elos.add(
            vm.Matrix4.compose(
              ponto,
              // Um elo deitado, outro em pé.
              vm.Quaternion.axisAngle(_v(0, 1, 0), aoLongo) *
                  vm.Quaternion.axisAngle(_v(1, 0, 0), j.isEven ? 0.4 : 1.97),
              _v(1.45, 1, 0.85),
            ),
          );
        }
      }
    }
    _correntes.add(_copias(_formaDoElo, _elo, elos));
    _cena.add(_correntes);
  }

  static final _formaDoElo = TorusGeometry(
    radius: 0.042,
    tubeRadius: 0.013,
    radialSegments: 12,
    tubularSegments: 5,
  );

  // --- O canal de metal derretido -------------------------------------------

  void _pocoDeMetal() {
    _canal
      ..position = _v(0, -0.62, 0)
      ..add(_peca(_anelPlano(raioDoRingue, 5.7), _derretido, _v(0, 0, 0)));
    _cena
      ..add(_canal)
      ..add(
        _peca(
          CylinderGeometry(
            bottomRadius: 17,
            topRadius: 17,
            height: 0.1,
            radialSegments: 48,
          ),
          _escuro,
          _v(0, -0.85, 0),
        ),
      );
    // O azul da noite, perto das paredes: mostra a fábrica sem pintar os robôs.
    for (final a in _caldeiroes) {
      final noite = PointLight(range: 13, intensity: 70)
        ..setColor(_noite.toRgba());
      _cena.add(
        Node()
          ..position = _v(
            math.cos(a + math.pi / 3) * 10.5,
            6,
            math.sin(a + math.pi / 3) * 10.5,
          )
          ..addComponent(PointLightComponent(noite)),
      );
    }
    // A luz que sobe do canal e pega os robôs por baixo.
    for (var i = 0; i < 3; i++) {
      final a = i * 2 * math.pi / 3 + 0.5;
      final luz = PointLight(range: 6)..setColor(_brasa.toRgba());
      _luzesDeBaixo.add(luz);
      _cena.add(
        Node()
          ..position = _v(math.cos(a) * 4.5, 0.1, math.sin(a) * 4.5)
          ..addComponent(PointLightComponent(luz)),
      );
    }
  }

  // --- As passarelas de quem assiste -----------------------------------------

  // Dois andares: distância do centro e altura do piso.
  static const _andares = [(6.6, -0.15), (8.9, 1.75)];
  static const _lados = 24;

  // No andar de cima há um vão na frente de cada caldeirão.
  static bool _noVao(double angulo, double longe) =>
      longe > 8 && _caldeiroes.any((c) => math.cos(angulo - c) > 0.955);

  void _passarelas() {
    final chapas = <vm.Matrix4>[], grades = <vm.Matrix4>[];
    for (final (longe, piso) in _andares) {
      for (var i = 0; i < _lados; i++) {
        final a = i * 2 * math.pi / _lados;
        if (_noVao(a, longe)) continue;
        final largura = 2 * math.pi * longe / _lados;
        chapas.add(_emVolta(a, longe, piso, _v(largura * 1.12, 0.1, 1.5)));
        // A grade fica do lado do ringue.
        final beira = longe - 0.72;
        final vao = 2 * math.pi * beira / _lados;
        for (final h in [0.45, alturaDaGrade]) {
          grades.add(
            _emVolta(a, beira, piso + h, _v(vao * 1.02, 0.035, 0.035)),
          );
        }
        final meio = a + math.pi / _lados;
        grades
          ..add(_emVolta(meio, beira, piso + 0.43, _v(0.05, 0.9, 0.05)))
          // Colunas que seguram o andar.
          ..add(
            _emVolta(
              meio,
              longe + 0.7,
              piso / 2 - 0.45,
              _v(0.1, piso + 0.9, 0.1),
            ),
          );
      }
    }
    _cena
      ..add(_copias(_cubo, _escuro, chapas))
      ..add(_copias(_cubo, _ferro, grades));
  }

  // --- A fábrica em volta ---------------------------------------------------

  void _paredes() {
    const lados = 16, longe = 15.0;
    const largura = 2 * math.pi * longe / lados;
    final paredes = <vm.Matrix4>[], vigas = <vm.Matrix4>[];
    final vidros = <vm.Matrix4>[];
    for (var i = 0; i < lados; i++) {
      final a = i * 2 * math.pi / lados;
      final meio = a + math.pi / lados;
      paredes.add(_emVolta(a, longe, 5, _v(largura * 1.05, 12, 0.3)));
      vigas
        ..add(_emVolta(meio, longe - 0.5, 5, _v(0.55, 12, 0.6)))
        ..add(_emVolta(a, longe - 0.4, 3.0, _v(largura, 0.3, 0.3)))
        // Vigas do teto, que correm para o centro.
        ..add(_emVolta(meio, longe / 2 + 1.5, 8.6, _v(0.3, 0.4, longe - 3)));
      // Janelas altas e estreitas, com o azul da noite.
      if (i.isOdd) {
        for (final lado in [-1.35, 0.0, 1.35]) {
          vidros.add(
            _emVolta(a + lado / longe, longe - 0.2, 5.6, _v(0.75, 3.6, 0.1)),
          );
          for (final h in [4.4, 5.6, 6.8]) {
            vigas.add(
              _emVolta(a + lado / longe, longe - 0.3, h, _v(0.8, 0.09, 0.1)),
            );
          }
          vigas.add(
            _emVolta(a + lado / longe, longe - 0.3, 5.6, _v(0.07, 3.6, 0.1)),
          );
        }
      } else {
        // Chaminés e canos nos outros vãos.
        vigas
          ..add(_emVolta(a, longe - 1.6, 3.6, _v(1.3, 9, 1.3)))
          ..add(_emVolta(a, longe - 1.6, 6.4, _v(1.6, 0.35, 1.6)))
          ..add(_emVolta(a + 0.11, longe - 1.2, 3, _v(0.3, 8, 0.3)));
      }
    }
    _cena
      ..add(_copias(_cubo, _tijolo, paredes))
      ..add(_copias(_cubo, _ferro, vigas))
      ..add(_copias(_cubo, _janela, vidros));
  }

  // Três caldeirões gigantes, virados para o ringue. Como a câmera gira, quase
  // sempre há um à vista.
  static const _caldeiroes = [-math.pi / 2, math.pi / 6, math.pi * 5 / 6];

  void _fazerCaldeirao(double angulo) {
    final lugar = Node(name: 'lugar do caldeirao')
      ..localTransform = _emVolta(angulo, 11.4, 4.5, _v(1, 1, 1));
    final pote = Node(name: 'caldeirao')
      ..add(
        _peca(
          LatheGeometry([
            vm.Vector2(0.01, -1.5),
            vm.Vector2(1.0, -1.45),
            vm.Vector2(1.5, -0.9),
            vm.Vector2(1.75, 1.1),
            vm.Vector2(1.95, 1.15),
            vm.Vector2(1.95, 1.35),
            vm.Vector2(1.6, 1.35),
            vm.Vector2(1.55, 0.95),
          ], segments: 36),
          _ferro,
          _v(0, 0, 0),
        ),
      )
      ..add(
        _peca(
          DiscGeometry(radius: 1.58, segments: 32),
          _derretido,
          _v(0, 1.12, 0),
        ),
      )
      ..add(
        _peca(
          TorusGeometry(
            radius: 1.66,
            tubeRadius: 0.09,
            radialSegments: 40,
            tubularSegments: 8,
          ),
          _elo,
          _v(0, 0, 0),
        ),
      )
      // O bico por onde o metal sai.
      ..add(_peca(CuboidGeometry(_v(0.7, 0.16, 0.8)), _ferro, _v(0, 1.2, 2.0)));
    // O garfo que segura o caldeirão pelos lados.
    lugar
      ..add(pote)
      ..add(
        _copias(_cubo, _elo, [
          for (final x in [-2.15, 2.15])
            vm.Matrix4.compose(
              _v(x, 2.0, 0),
              vm.Quaternion.identity(),
              _v(0.22, 4.2, 0.3),
            ),
        ]),
      );
    // O metal caindo, e a poça onde ele bate.
    final jorro = Node(name: 'jorro')
      ..position = _v(0, -1.95, 2.35)
      ..add(
        _peca(
          CylinderGeometry(
            bottomRadius: 0.13,
            topRadius: 0.17,
            height: 6.4,
            radialSegments: 12,
          ),
          _fogo,
          _v(0, 0, 0),
        ),
      );
    final luz = PointLight(range: 13)..setColor(_brasa.toRgba());
    _potes.add(pote);
    _jorros.add(jorro);
    _luzesDosJorros.add(luz);
    lugar
      ..add(jorro)
      ..add(
        _peca(
          DiscGeometry(radius: 1.7, segments: 32),
          _derretido,
          _v(0, -5.36, 2.3),
        ),
      )
      ..add(
        Node()
          ..position = _v(0, -1.5, 3.6)
          ..addComponent(PointLightComponent(luz)),
      );
    _cena.add(lugar);
  }

  void _pendurarGanchos() {
    const lugares = [
      (0.6, 7.6, 4.3),
      (1.9, 10.2, 3.4),
      (2.9, 7.9, 4.0),
      (3.9, 10.6, 3.2),
      (5.0, 7.7, 4.5),
      (5.8, 10.0, 3.6),
    ];
    for (final (angulo, longe, comprido) in lugares) {
      const passo = 0.16;
      final elos = [
        for (var j = 0; j * passo < comprido; j++)
          vm.Matrix4.compose(
            _v(0, -j * passo, 0),
            vm.Quaternion.axisAngle(_v(0, 1, 0), j.isEven ? 0 : math.pi / 2) *
                vm.Quaternion.axisAngle(_v(1, 0, 0), math.pi / 2),
            _v(1.7, 2.4, 2.6),
          ),
      ];
      final gancho = Node(name: 'gancho')
        ..position = _v(math.cos(angulo) * longe, 8.4, math.sin(angulo) * longe)
        ..add(_copias(_formaDoElo, _elo, elos))
        ..add(
          _peca(
            CuboidGeometry(_v(0.3, 0.34, 0.2)),
            _ferro,
            _v(0, -comprido, 0),
          ),
        )
        ..add(
          _peca(
            TorusGeometry(
              radius: 0.2,
              tubeRadius: 0.05,
              radialSegments: 20,
              tubularSegments: 8,
            ),
            _elo,
            _v(0, -comprido - 0.36, 0),
          )..rotation = vm.Quaternion.axisAngle(_v(1, 0, 0), math.pi / 2),
        );
      _ganchos.add(gancho);
      _cena.add(gancho);
    }
  }

  void _girarEngrenagens() {
    // Ângulo, altura e tamanho. As duas primeiras se encostam.
    const lugares = [(4.0, 4.4, 2.1), (3.74, 2.1, 1.3), (1.35, 4.2, 2.3)];
    for (final (angulo, altura, raio) in lugares) {
      final dentes = (raio * 9).round();
      final roda = Node(name: 'engrenagem')
        ..add(
          _peca(
            TorusGeometry(
              radius: raio * 0.8,
              tubeRadius: raio * 0.1,
              radialSegments: 40,
              tubularSegments: 6,
            ),
            _ferro,
            _v(0, 0, 0),
          )..rotation = vm.Quaternion.axisAngle(_v(1, 0, 0), math.pi / 2),
        )
        ..add(
          _copias(_cubo, _ferro, [
            for (var i = 0; i < dentes; i++)
              _raioDaRoda(i * 2 * math.pi / dentes, raio * 0.95, 0.3, 0.2),
            for (var i = 0; i < 6; i++)
              _raioDaRoda(i * math.pi / 3, raio * 0.4, raio * 0.75, 0.16),
          ]),
        );
      _engrenagens.add(roda);
      _cena.add(
        Node()
          ..localTransform = _emVolta(angulo, 13.2, altura, _v(1, 1, 1))
          ..add(roda),
      );
    }
  }

  // Uma barra que aponta para fora do centro da engrenagem.
  static vm.Matrix4 _raioDaRoda(double a, double longe, double c, double l) =>
      vm.Matrix4.compose(
        _v(math.cos(a) * longe, math.sin(a) * longe, 0),
        vm.Quaternion.axisAngle(_v(0, 0, 1), a),
        _v(c, l, 0.25),
      );

  // --- O ar: fagulhas subindo, fumaça baixa e poeira do teto ------------------

  void _ar() {
    final bolinha = texturaDeFumaca();
    Node nuvem(ParticleSystem sistema, vm.Vector3 onde) => Node()
      ..position = onde
      ..addComponent(
        ParticleEmitterComponent(
          system: sistema,
          material: SpriteMaterial(colorTexture: bolinha),
        ),
      );
    ColorOverLifeModule cores(List<ColorStop> passos) =>
        ColorOverLifeModule(GradientColor(ColorGradient(passos)));

    _cena
      ..add(
        nuvem(
          ParticleSystem(
            maxParticles: 110,
            shape: BoxEmitterShape(halfExtents: _v(5.5, 0.1, 5.5)),
            spawner: Spawner(rate: 22),
            lifetime: const UniformFloat(2.5, 5),
            startSpeed: const UniformFloat(0.35, 1.1),
            startSize: const UniformFloat(0.012, 0.035),
            modules: [
              cores([
                ColorStop(0, vm.Vector4(4, 1.8, 0.5, 0)),
                ColorStop(0.1, vm.Vector4(4, 1.8, 0.5, 1)),
                ColorStop(0.7, vm.Vector4(2.4, 0.6, 0.1, 0.8)),
                ColorStop(1, vm.Vector4(1, 0.1, 0, 0)),
              ]),
              TurbulenceModule(strength: 0.5, frequency: 0.7),
            ],
          ),
          _v(0, -0.5, 0),
        ),
      )
      ..add(
        nuvem(
          ParticleSystem(
            maxParticles: 26,
            shape: BoxEmitterShape(halfExtents: _v(8, 0.1, 8)),
            spawner: Spawner(rate: 3.2),
            lifetime: const UniformFloat(6, 8),
            startSpeed: const UniformFloat(0.03, 0.12),
            startSize: const UniformFloat(1.6, 3),
            modules: [
              cores([
                ColorStop(0, vm.Vector4(0.3, 0.12, 0.05, 0)),
                ColorStop(0.4, vm.Vector4(0.22, 0.1, 0.06, 0.09)),
                ColorStop(1, vm.Vector4(0.08, 0.08, 0.1, 0)),
              ]),
            ],
          ),
          _v(0, -0.4, 0),
        ),
      )
      ..add(
        nuvem(
          ParticleSystem(
            maxParticles: 120,
            shape: BoxEmitterShape(
              halfExtents: _v(4.5, 0.2, 4.5),
              direction: _v(0, -1, 0),
            ),
            spawner: _poeira,
            lifetime: const UniformFloat(1.2, 2.2),
            startSpeed: const UniformFloat(0.2, 1),
            startSize: const UniformFloat(0.015, 0.05),
            gravity: _v(0, -2.6, 0),
            modules: [
              cores([
                ColorStop(0, vm.Vector4(0.45, 0.42, 0.4, 0.6)),
                ColorStop(1, vm.Vector4(0.3, 0.28, 0.26, 0)),
              ]),
            ],
          ),
          _v(0, 5.6, 0),
        ),
      );
  }
}

// Um anel com a imagem colada como um tapete. O anel pronto do motor estica a
// imagem em volta do círculo, e a lava vira um monte de riscos.
MeshGeometry _anelPlano(double dentro, double fora) {
  const lados = 72;
  final pontos = <double>[], normais = <double>[], imagem = <double>[];
  final indices = <int>[];
  for (var i = 0; i <= lados; i++) {
    final a = i * 2 * math.pi / lados;
    for (final r in [dentro, fora]) {
      final x = math.cos(a) * r, z = math.sin(a) * r;
      pontos.addAll([x, 0, z]);
      normais.addAll([0, 1, 0]);
      imagem.addAll([x / 4.2, z / 4.2]);
    }
    if (i == lados) break;
    final n = i * 2;
    indices.addAll([n, n + 2, n + 1, n + 1, n + 2, n + 3]);
  }
  return MeshGeometry.fromArrays(
    positions: Float32List.fromList(pontos),
    normals: Float32List.fromList(normais),
    texCoords: Float32List.fromList(imagem),
    indices: indices,
  );
}

// Metal derretido: placas escuras de crosta com rachaduras acesas.
TextureSource? _lavaPronta;
TextureSource _texturaDeLava() {
  if (_lavaPronta != null) return _lavaPronta!;
  const lado = 256, celas = 14;
  final sorteio = math.Random(11);
  final px = List.generate(celas * celas, (_) => sorteio.nextDouble());
  final py = List.generate(celas * celas, (_) => sorteio.nextDouble());
  final pixels = Uint8List(lado * lado * 4);
  for (var y = 0; y < lado; y++) {
    for (var x = 0; x < lado; x++) {
      final u = x * celas / lado, w = y * celas / lado;
      // Distância às duas placas mais próximas: onde elas empatam, há fresta.
      var perto = 9.0, segundo = 9.0;
      for (var j = -1; j <= 1; j++) {
        for (var i = -1; i <= 1; i++) {
          final cx = u.floor() + i, cy = w.floor() + j;
          final n = (cy % celas) * celas + cx % celas;
          final dx = cx + px[n] - u, dy = cy + py[n] - w;
          final d = math.sqrt(dx * dx + dy * dy);
          if (d < perto) {
            segundo = perto;
            perto = d;
          } else if (d < segundo) {
            segundo = d;
          }
        }
      }
      final fresta = math.pow(1 - (segundo - perto).clamp(0.0, 1.0), 5);
      final quente = (0.1 + 0.9 * fresta).clamp(0.0, 1.0);
      final i = (y * lado + x) * 4;
      pixels[i] = (255 * math.pow(quente, 0.55)).round();
      pixels[i + 1] = (150 * math.pow(quente, 1.25)).round();
      pixels[i + 2] = (50 * math.pow(quente, 2.6)).round();
      pixels[i + 3] = 255;
    }
  }
  return _lavaPronta = Texture2D.fromPixels(pixels, lado, lado);
}
