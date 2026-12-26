import 'dart:math' as math;
import 'dart:typed_data';

import 'sintese.dart' show taxa;

// O tema do menu: harpa, baixo, violoncelo e piano tocando juntos, sem parar.
// São 8 compassos em ré menor, tocados duas vezes. Na segunda volta, o
// violoncelo sobe e o piano ganha uma nota grave por baixo.

const _passo = 0.4; // duração de cada nota da harpa, em segundos
const _porCompasso = 8; // notas da harpa em cada compasso

// O volume de cada instrumento. Mude à vontade.
const _harpa = 0.15;
const _baixo = 0.30;
const _violoncelo = 0.13;
const _piano = 0.21;

// Cada nota é um número, como as teclas de um piano: 60 é o dó central, e
// somar 1 sobe uma tecla.
const _compassos = [
  // baixo, harpa (sobe e desce), piano, violoncelo (volta 1 e 2)
  (38, [50, 57, 62, 65, 69], [74, 77, 76], 57, 62), // ré menor
  (34, [46, 53, 58, 62, 65], [74, 70, 72], 58, 65), // si bemol
  (41, [53, 57, 60, 65, 69], [72, 69, 72], 57, 60), // fá
  (36, [48, 55, 60, 64, 67], [76, 72, 67], 55, 64), // dó
  (38, [50, 57, 62, 65, 69], [74, 77, 76], 53, 65), // ré menor
  (34, [46, 53, 58, 62, 65], [74, 70, 74], 53, 62), // si bemol
  (31, [43, 50, 55, 58, 62], [70, 74, 72], 55, 58), // sol menor
  (33, [45, 52, 57, 61, 64], [73, 76, 69], 52, 57), // lá: puxa de volta
];

// O piano toca sempre no mesmo desenho: notas 1, 4 e 7 do compasso.
const _ritmoPiano = [0, 3, 6];

double _altura(int nota) => 440 * math.pow(2, (nota - 69) / 12).toDouble();

// Demora um pouco para calcular, então faz pausas para a tela não travar.
Future<Float32List> criarMusica() async {
  const compasso = _passo * _porCompasso;
  final total = (compasso * _compassos.length * 2 * taxa).round();
  final fita = Float32List(total);

  // Uma onda que começa forte e vai sumindo, como uma corda solta.
  // O que passa do fim continua no começo: assim a emenda não aparece.
  void corda(
    double comeco,
    double dura,
    double altura, {
    required double queda,
    required double ataque,
    required double volume,
  }) {
    final primeiro = (comeco * taxa).round();
    final passos = (dura * taxa).round();
    // Conta rápida que dá o mesmo resultado que calcular um seno por ponto.
    final giro = 2 * math.pi * altura / taxa;
    final k = 2 * math.cos(giro);
    var antes = -math.sin(giro), agora = 0.0;
    var forca = volume;
    final some = math.exp(-queda / taxa);
    for (var i = 0; i < passos; i++) {
      final t = i / taxa;
      final borda = math.min(1.0, t / ataque) * math.min(1.0, (dura - t) * 8);
      fita[(primeiro + i) % total] += agora * forca * borda;
      forca *= some;
      final proximo = k * agora - antes;
      antes = agora;
      agora = proximo;
    }
  }

  // Violoncelo: o arco segura a nota, com um leve tremido (vibrato).
  void arco(double comeco, double dura, double altura, double volume) {
    final primeiro = (comeco * taxa).round();
    final passos = (dura * taxa).round();
    var fase = 0.0;
    for (var i = 0; i < passos; i++) {
      final t = i / taxa;
      final tremido = 0.004 * math.min(1, t) * math.sin(2 * math.pi * 4.8 * t);
      fase += 2 * math.pi * altura * (1 + tremido) / taxa;
      final borda = math.min(1.0, t / 0.6) * math.min(1.0, (dura - t) / 0.6);
      fita[(primeiro + i) % total] +=
          (math.sin(fase) +
              0.5 * math.sin(2 * fase) +
              0.28 * math.sin(3 * fase) +
              0.12 * math.sin(4 * fase) +
              0.06 * math.sin(5 * fase)) *
          borda *
          borda *
          volume;
    }
  }

  for (var volta = 0; volta < 2; volta++) {
    for (final (i, parte) in _compassos.indexed) {
      final (grave, harpa, piano, calmo, alto) = parte;
      final comeco = (volta * _compassos.length + i) * compasso;

      // Harpa: sobe e desce o acorde, sem nenhum buraco.
      const caminho = [0, 1, 2, 3, 4, 3, 2, 1];
      for (var n = 0; n < _porCompasso; n++) {
        final altura = _altura(harpa[caminho[n]]);
        final forca = _harpa * (n == 0 ? 1.0 : 0.72 + 0.06 * (n % 3));
        for (final (h, vezes) in const [1.0, 2.0, 3.0].indexed) {
          corda(
            comeco + n * _passo,
            1.8,
            altura * vezes,
            queda: 2.0 + h * 2.2,
            ataque: 0.006,
            volume: forca / (1 + h * 2.4),
          );
        }
      }
      await Future<void>.delayed(Duration.zero);

      // Baixo: uma nota no começo do compasso e outra no meio.
      for (final (quando, forca) in const [(0, 1.0), (4, 0.65)]) {
        for (final (h, vezes) in const [1.0, 2.0, 3.0].indexed) {
          corda(
            comeco + quando * _passo,
            2.4,
            _altura(grave) * vezes,
            queda: 0.9 + h * 0.9,
            ataque: 0.03,
            volume: _baixo * forca / (1 + h * 1.4),
          );
        }
      }

      // Violoncelo: cada nota entra antes de a anterior acabar.
      final nota = volta == 0 ? calmo : alto;
      arco(comeco - 0.3, compasso + 0.6, _altura(nota), _violoncelo);
      await Future<void>.delayed(Duration.zero);

      // Piano: a melodia.
      for (final (n, tecla) in piano.indexed) {
        final quando = comeco + _ritmoPiano[n] * _passo;
        for (final (h, vezes) in const [1.0, 2.0, 3.01].indexed) {
          corda(
            quando,
            2.6,
            _altura(tecla) * vezes,
            queda: 1.3 + h * 1.6,
            ataque: 0.012,
            volume: _piano * (n == 0 ? 1 : 0.8) / (1 + h * 2.4),
          );
        }
        if (volta == 1 && n == 0) {
          corda(
            quando,
            2.6,
            _altura(tecla - 12),
            queda: 1.2,
            ataque: 0.012,
            volume: _piano * 0.5,
          );
        }
      }
      await Future<void>.delayed(Duration.zero);
    }
  }

  // Eco de salão: junta os quatro instrumentos no mesmo lugar.
  final eco = Float32List(total);
  for (final atraso in const [0.0613, 0.0737, 0.0891, 0.1031]) {
    final linha = Float32List((atraso * taxa).round());
    var p = 0;
    var abafado = 0.0;
    // Duas voltas: na segunda, o eco do fim já está no começo.
    for (var volta = 0; volta < 2; volta++) {
      for (var i = 0; i < total; i++) {
        final saida = linha[p];
        abafado += (saida - abafado) * 0.35;
        linha[p] = fita[i] + abafado * 0.82;
        p = (p + 1) % linha.length;
        if (volta == 1) eco[i] += saida * 0.11;
      }
      await Future<void>.delayed(Duration.zero);
    }
  }

  var maior = 0.001;
  for (var i = 0; i < total; i++) {
    fita[i] = fita[i] * 0.8 + eco[i];
    maior = math.max(maior, fita[i].abs());
  }
  for (var i = 0; i < total; i++) {
    fita[i] = fita[i] / maior * 0.8;
  }
  return fita;
}
