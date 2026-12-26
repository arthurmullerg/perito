import 'dart:math' as math;

// O ritmo da plateia: quando ela bate, com que força e quando se cala.
// Aqui só há contas: quem desenha é a plateia e quem faz barulho é o som.

// Uma batida. punho = na grade de ferro; sem punho = pé no chão.
typedef Batida = ({double forca, bool punho});

// Oito passos que se repetem. 1 é punho, 0.5 é pé, 0 é pausa.
// Mude os números para criar outro ritmo.
const compasso = [1.0, 0.0, 0.5, 0.0, 1.0, 0.5, 0.0, 0.0];

const passosPorSegundoCalmo = 2.4;
const passosPorSegundoTenso = 4.6;

enum Animo { quieta, torcendo, festa, luto }

class Ritmo {
  Animo animo = Animo.quieta;
  double tensao = 0; // 0 = luta começando, 1 = alguém quase caindo

  final _sorteio = math.Random(5);
  double _passo = 0;
  double _silencio = 0;
  double _tempo = 0; // desde que o ânimo mudou
  double _proxima = 0;
  int _lentas = 0;

  double get tempo => _tempo;
  bool get calada => _silencio > 0 || animo == Animo.quieta;

  // Onde o braço está: 0 = na grade, 1 = no alto. Chega à grade bem na hora
  // da batida de punho, que acontece a cada quatro passos.
  double get braco => math.sin(math.pi * (_passo % 4) / 4);

  void mudar(Animo novo) {
    if (novo == animo) return;
    animo = novo;
    _tempo = 0;
    _passo = 0.01;
    _lentas = 0;
    // Um instante de silêncio antes de reagir a uma queda.
    _proxima = novo == Animo.luto ? 1.9 : 1.1;
  }

  // Todos param por um instante. Voltam no começo do compasso.
  void calar(double segundos) {
    if (animo != Animo.torcendo) return;
    _silencio = math.max(_silencio, segundos);
  }

  // Avança o tempo e devolve as batidas que aconteceram.
  List<Batida> andar(double dt) {
    _tempo += dt;
    switch (animo) {
      case Animo.quieta:
        return const [];
      case Animo.torcendo:
        if (_silencio > 0) {
          _silencio -= dt;
          _passo = 7.01; // a próxima batida é a primeira do compasso
          return const [];
        }
        final antes = _passo.floor();
        _passo +=
            dt *
            (passosPorSegundoCalmo +
                (passosPorSegundoTenso - passosPorSegundoCalmo) * tensao);
        if (_passo.floor() == antes) return const [];
        final qual = compasso[_passo.floor() % compasso.length];
        if (_passo >= compasso.length) _passo -= compasso.length;
        if (qual == 0) return const [];
        return [(forca: qual * (0.45 + 0.55 * tensao), punho: qual == 1)];
      case Animo.festa:
        // Cada um bate como quer, e vai acalmando.
        final forca = 1 - _tempo / 4.2;
        if (_tempo < _proxima || forca <= 0) return const [];
        _proxima = _tempo + 0.1 + _sorteio.nextDouble() * 0.09;
        return [(forca: forca * 0.8, punho: _sorteio.nextInt(3) > 0)];
      case Animo.luto:
        // Três batidas lentas, cada vez mais fracas. Depois, silêncio.
        if (_tempo < _proxima || _lentas == 3) return const [];
        _proxima = _tempo + 1.25;
        _lentas++;
        return [(forca: 0.75 - _lentas * 0.17, punho: false)];
    }
  }
}
