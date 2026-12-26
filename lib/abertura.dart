import 'dart:math' as math;

import 'sintese.dart' show Efeito;

// Os sons soltos do menu: o ferro-velho parece vivo, mesmo sem ninguém.
// Cada um espera um tempo sorteado e nunca vem do mesmo lugar.

class SomSolto {
  final Efeito efeito;
  final double de, ate; // espera entre um e outro, em segundos
  final double volume;
  final double eco; // 0 = bem perto, 1 = lá longe
  final bool soNaChuva;
  const SomSolto(
    this.efeito,
    this.de,
    this.ate, {
    required this.volume,
    required this.eco,
    this.soNaChuva = false,
  });
}

// Mude aqui para mudar o clima.
const sonsSoltos = [
  SomSolto(Efeito.gota, 6, 14, volume: 0.05, eco: 0.7, soNaChuva: true),
  SomSolto(Efeito.coracao, 14, 22, volume: 0.09, eco: 0.2),
  SomSolto(Efeito.corrente, 26, 50, volume: 0.03, eco: 0.7),
  SomSolto(Efeito.estalo, 30, 55, volume: 0.03, eco: 0.6),
  SomSolto(Efeito.rangido, 32, 60, volume: 0.05, eco: 0.8),
  SomSolto(Efeito.sino, 40, 75, volume: 0.06, eco: 0.9),
  SomSolto(Efeito.trovao, 45, 90, volume: 0.08, eco: 0.5, soNaChuva: true),
];

// Decide a hora de cada som. Não toca nada: só devolve o que deve tocar.
class Abertura {
  static const silencio = 2.5; // respiro mínimo entre dois sons

  final bool chovendo;
  final math.Random _sorteio;
  final Map<SomSolto, double> _hora = {};
  double _agora = 0;
  double _livre = 0;

  Abertura({required this.chovendo, math.Random? sorteio})
    : _sorteio = sorteio ?? math.Random() {
    for (final s in sonsSoltos) {
      if (chovendo || !s.soNaChuva) {
        // Na abertura, os primeiros sons chegam um pouco antes.
        _hora[s] = 2 + _espera(s) * 0.6;
      }
    }
  }

  double _espera(SomSolto s) => s.de + _sorteio.nextDouble() * (s.ate - s.de);

  // Chamada a cada quadro. "lado" vai de -1 (esquerda) a 1 (direita).
  ({SomSolto som, double lado})? passar(double dt) {
    _agora += dt;
    if (_agora < _livre) return null;
    for (final s in _hora.keys) {
      if (_agora < _hora[s]!) continue;
      _hora[s] = _agora + _espera(s);
      _livre = _agora + silencio;
      // O coração é do robô, que está à direita. O resto vem de qualquer lado.
      final lado = s.efeito == Efeito.coracao
          ? 0.35
          : _sorteio.nextDouble() * 1.8 - 0.9;
      return (som: s, lado: lado);
    }
    return null;
  }
}
