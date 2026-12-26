import 'dart:math' as math;

// As regras da luta. Aqui não tem desenho nenhum: só números e decisões.
// A arena lê estes valores e mostra o que aconteceu.
//
// Regra de ouro: não existe sorteio. As mesmas fichas dão sempre a mesma luta.

// ---------------------------------------------------------------------------
// 1. FICHAS: mude os números e veja a luta mudar
// ---------------------------------------------------------------------------
class Ficha {
  final String nome;
  final double forca; // dano de cada soco
  final double calorPorSoco; // de 0 a 1; chegando em 1, o motor trava
  final double resfria; // quanto calor perde por segundo
  final double gastoPorSoco; // quanto da carga cada soco usa
  final double carga; // tamanho da bateria
  final double blindagem; // segura a maior parte do dano
  final double nucleo; // acabou o núcleo, acabou a luta
  final double pausa; // segundos entre um soco e outro
  final int desviaACada; // 3 = desvia de um a cada três golpes
  final int sequencia; // quantos golpes emenda depois de acertar o primeiro
  final bool quebraGuarda; // o bloqueio do rival não segura
  final int bloqueiaApos; // levou tantos sem responder, levanta a guarda
  final bool martelo; // braço pesado: sabe dar a Martelada

  const Ficha({
    required this.nome,
    required this.forca,
    required this.calorPorSoco,
    required this.resfria,
    required this.gastoPorSoco,
    this.carga = 100,
    required this.blindagem,
    required this.nucleo,
    required this.pausa,
    required this.desviaACada,
    this.sequencia = 0,
    this.quebraGuarda = false,
    this.bloqueiaApos = 2,
    this.martelo = false,
  });
}

// A ficha do seu robô é montada em pecas.dart, somando as peças.
// As fichas dos rivais ficam em rivais.dart.

// ---------------------------------------------------------------------------
// 2. O LUTADOR
// ---------------------------------------------------------------------------
enum Estado { guarda, socando, atingido, desviando, bloqueando, travado, caido }

// Os golpes. Dano, calor, gasto e pausa multiplicam os números da ficha:
// 1 é igual, 0.5 é a metade, 2 é o dobro.
enum Golpe {
  direto(
    dano: 1,
    calor: 1,
    gasto: 1,
    pausa: 1,
    duracao: 0.9,
    impacto: 0.43,
    atordoa: 0.4,
  ),
  jab(
    dano: 0.55,
    calor: 0.5,
    gasto: 0.5,
    pausa: 0.6,
    duracao: 0.55,
    impacto: 0.24,
    atordoa: 0.25,
  ),
  gancho(
    dano: 1.6,
    calor: 1.4,
    gasto: 1.5,
    pausa: 1.2,
    duracao: 1.2,
    impacto: 0.68,
    atordoa: 0.65,
  ),
  // Gancho de baixo para cima: a resposta de quem acabou de bloquear.
  upper(
    dano: 1.4,
    calor: 1.2,
    gasto: 1.3,
    pausa: 1.1,
    duracao: 1.0,
    impacto: 0.5,
    atordoa: 0.6,
  ),
  // Golpe especial: ergue o braço bem alto e desce com o peso todo.
  martelada(
    dano: 2.2,
    calor: 1.2,
    gasto: 2,
    pausa: 1.5,
    duracao: 1.6,
    impacto: 1.0,
    atordoa: 0.9,
  );

  final double dano;
  final double calor;
  final double gasto;
  final double pausa; // descanso depois do golpe
  final double duracao; // segundos do começo ao fim
  final double impacto; // quando o punho chega
  final double atordoa; // quanto tempo quem levou fica sem reagir

  const Golpe({
    required this.dano,
    required this.calor,
    required this.gasto,
    required this.pausa,
    required this.duracao,
    required this.impacto,
    required this.atordoa,
  });
}

// Com o motor acima disto, o robô se poupa e só usa jab.
const calorDeCuidado = 0.7;

const duracaoDesvio = 0.5;
const duracaoBloqueio = 0.35;

// Quanto do dano passa pelo bloqueio, com os dois braços e com um só.
const danoNoBloqueio = 0.35;
const danoComUmBraco = 0.65;

// Numa sequência, o próximo golpe sai pouco depois de este acertar.
const tempoDaEmenda = 0.2;

class Lutador {
  final Ficha ficha;
  double blindagem;
  double nucleo;
  double calor = 0.15;
  double carga;

  Estado estado = Estado.guarda;
  double tempoNoEstado = 0;
  double espera;
  Golpe golpe = Golpe.direto; // o golpe que está dando, ou o último que deu
  double atordoado = 0; // quanto tempo dura a pancada que levou
  bool _podeContraAtacar = false;
  bool _podeUpper = false;
  int _emendados = 0; // golpes já emendados nesta sequência
  bool _emendar = false; // acertou e vai continuar
  int _chances = 0; // golpes de que dava para desviar
  int _seguidos = 0; // golpes que levou sem responder
  final Map<Golpe, int> usados = {for (final g in Golpe.values) g: 0};
  int golpesRecebidos = 0;
  int golpesDados = 0;
  int golpesCertos = 0;
  int bloqueios = 0;
  int sequencias = 0;
  int poupados = 0; // jabs que deu só porque o motor estava quente
  bool _passouDoLimite = false;

  // Anotações para explicar o resultado depois
  int vezesQueTravou = 0;
  double danoTotal = 0;
  double danoTravado = 0;

  Lutador(this.ficha)
    : blindagem = ficha.blindagem,
      nucleo = ficha.nucleo,
      carga = ficha.carga,
      espera = ficha.pausa;

  bool get emSequencia => _emendados > 0;

  // Quantas placas já caíram, de 0 a 4.
  int get placasPerdidas => 4 - (blindagem / ficha.blindagem * 4).ceil();
  bool get perdeuBraco => nucleo < ficha.nucleo * 0.4;

  void _mudar(Estado novo) {
    estado = novo;
    tempoNoEstado = 0;
  }
}

// ---------------------------------------------------------------------------
// 3. A LUTA
// ---------------------------------------------------------------------------
enum Tipo {
  acertou,
  desviou,
  bloqueou,
  travou,
  voltou,
  placaCaiu,
  bracoCaiu,
  fim,
}

class Acontecimento {
  final Tipo tipo;
  final Lutador quem; // quem sofreu ou fez a ação
  const Acontecimento(this.tipo, this.quem);
}

class Luta {
  final Lutador eu;
  final Lutador rival;
  double tempo = 0;
  Lutador? vencedor;
  String causa = '';

  // A arena lê esta lista e a esvazia a cada quadro.
  final List<Acontecimento> novidades = [];

  static const passo = 1 / 60;
  static const tempoMaximo = 90.0;
  double _sobra = 0;

  Luta({required Ficha minha, required Ficha dele})
    : eu = Lutador(minha),
      rival = Lutador(dele);

  bool get acabou => vencedor != null;
  Lutador outro(Lutador l) => l == eu ? rival : eu;

  // Anda sempre em passos do mesmo tamanho. Assim, um celular lento e um
  // rápido chegam ao mesmo resultado.
  void avancar(double segundos) {
    _sobra += segundos;
    while (_sobra >= passo) {
      _sobra -= passo;
      _umPasso();
    }
  }

  void _umPasso() {
    tempo += passo;
    for (final l in [eu, rival]) {
      l.tempoNoEstado += passo;
      if (acabou) continue;
      final frio = l.estado == Estado.travado ? 1.8 : 1.0;
      l.calor = (l.calor - l.ficha.resfria * frio * passo).clamp(0.1, 1.0);
      _decidir(l);
    }
    if (!acabou && tempo >= tempoMaximo) {
      final eu1 = eu.nucleo / eu.ficha.nucleo;
      final ele = rival.nucleo / rival.ficha.nucleo;
      _terminar(eu1 >= ele ? rival : eu, 'O tempo acabou com mais danos.');
    }
  }

  void _decidir(Lutador l) {
    final alvo = outro(l);
    switch (l.estado) {
      case Estado.guarda:
        l.espera -= passo;
        // Espera o golpe do outro passar antes de atacar.
        if (l.espera <= 0 && alvo.estado != Estado.socando) {
          l.golpe = _escolher(l, alvo);
          l.usados[l.golpe] = l.usados[l.golpe]! + 1;
          l._podeContraAtacar = false;
          l._podeUpper = false;
          l._emendar = false;
          l.calor += l.ficha.calorPorSoco * l.golpe.calor;
          l._passouDoLimite = l.calor >= 1;
          l.carga = math.max(0, l.carga - l.ficha.gastoPorSoco * l.golpe.gasto);
          l._mudar(Estado.socando);
        }
      case Estado.socando:
        final antes = l.tempoNoEstado - passo;
        final impacto = l.golpe.impacto;
        if (antes < impacto && l.tempoNoEstado >= impacto) {
          _impacto(l, alvo);
        }
        if (acabou) return;
        // Acertou e ainda tem fôlego: emenda o próximo golpe.
        if (l._emendar &&
            l.carga > 0 &&
            l.tempoNoEstado >= impacto + tempoDaEmenda) {
          l._emendados++;
          if (l._emendados == 1) l.sequencias++;
          l.espera = 0;
          l._mudar(Estado.guarda);
          return;
        }
        if (l.tempoNoEstado < l.golpe.duracao) return;
        l._emendados = 0;
        l.espera = l.ficha.pausa * l.golpe.pausa;
        if (l.carga <= 0) {
          _terminar(l, 'A bateria acabou e o robô desligou.');
        } else if (l._passouDoLimite) {
          l.vezesQueTravou++;
          l._mudar(Estado.travado);
          novidades.add(Acontecimento(Tipo.travou, l));
        } else {
          l._mudar(Estado.guarda);
        }
      case Estado.atingido:
        if (l.tempoNoEstado >= l.atordoado) l._mudar(Estado.guarda);
      case Estado.desviando:
        if (l.tempoNoEstado >= duracaoDesvio) l._mudar(Estado.guarda);
      case Estado.bloqueando:
        if (l.tempoNoEstado >= duracaoBloqueio) l._mudar(Estado.guarda);
      case Estado.travado:
        if (l.calor <= 0.6) {
          l._mudar(Estado.guarda);
          novidades.add(Acontecimento(Tipo.voltou, l));
        }
      case Estado.caido:
        break;
    }
  }

  // O robô escolhe pela situação, nunca por sorte. A ordem importa: a primeira
  // regra que valer decide.
  Golpe _escolher(Lutador l, Lutador alvo) {
    // A Martelada é lenta: só sai com o rival parado, ou sem nenhuma placa e
    // desequilibrado por ter errado um golpe.
    final parado = alvo.estado == Estado.travado;
    final aberto = alvo.blindagem <= 0 && l._podeContraAtacar;
    if (l.ficha.martelo && (parado || aberto)) return Golpe.martelada;
    if (parado) return Golpe.gancho;
    if (l.calor >= calorDeCuidado) {
      l.poupados++;
      return Golpe.jab;
    }
    if (l._emendados > 0) {
      // Sequência longa termina com um golpe cheio.
      final ultimo = l._emendados == l.ficha.sequencia;
      return ultimo && l.ficha.sequencia > 1 ? Golpe.direto : Golpe.jab;
    }
    if (l._podeUpper) return Golpe.upper;
    if (l._podeContraAtacar) return Golpe.gancho;
    // Quem é de sequência longa abre com um golpe rápido.
    return l.ficha.sequencia > 1 ? Golpe.jab : Golpe.direto;
  }

  void _impacto(Lutador atacante, Lutador alvo) {
    alvo.golpesRecebidos++;
    atacante.golpesDados++;
    final podeDesviar = alvo.estado == Estado.guarda && alvo.calor < 0.8;
    if (podeDesviar) alvo._chances++;
    if (podeDesviar && alvo._chances % alvo.ficha.desviaACada == 0) {
      alvo._mudar(Estado.desviando);
      // O outro errou e ficou aberto: hora do contra-ataque.
      alvo._podeContraAtacar = true;
      alvo._seguidos = 0;
      alvo.espera = 0;
      novidades.add(Acontecimento(Tipo.desviou, alvo));
      return;
    }

    atacante.golpesCertos++;
    final travado = alvo.estado == Estado.travado;
    // Levou golpes demais sem responder: cobre o rosto com os braços.
    final bloqueou =
        alvo._seguidos >= alvo.ficha.bloqueiaApos &&
        alvo.calor < 0.8 &&
        !travado &&
        !atacante.ficha.quebraGuarda;
    // Travado, o robô não consegue se proteger.
    final protecao = travado
        ? 1.6
        : bloqueou
        ? (alvo.perdeuBraco ? danoComUmBraco : danoNoBloqueio)
        : 1.0;
    final dano = atacante.ficha.forca * atacante.golpe.dano * protecao;
    atacante._seguidos = 0;
    alvo._seguidos = bloqueou ? 0 : alvo._seguidos + 1;
    atacante._emendar =
        !bloqueou &&
        atacante._emendados < atacante.ficha.sequencia &&
        atacante.calor < calorDeCuidado;
    final placasAntes = alvo.placasPerdidas;
    final tinhaBraco = !alvo.perdeuBraco;

    // Com blindagem, só 30% passa para o núcleo.
    final passa = alvo.blindagem > 0 ? 0.3 : 1.0;
    alvo.blindagem = (alvo.blindagem - dano * 0.7).clamp(
      0.0,
      alvo.ficha.blindagem,
    );
    alvo.nucleo = (alvo.nucleo - dano * passa).clamp(0.0, alvo.ficha.nucleo);
    alvo.danoTotal += dano;
    if (travado) alvo.danoTravado += dano;

    novidades.add(Acontecimento(bloqueou ? Tipo.bloqueou : Tipo.acertou, alvo));
    if (alvo.placasPerdidas > placasAntes) {
      novidades.add(Acontecimento(Tipo.placaCaiu, alvo));
    }
    if (tinhaBraco && alvo.perdeuBraco) {
      novidades.add(Acontecimento(Tipo.bracoCaiu, alvo));
    }
    if (alvo.nucleo <= 0) {
      _terminar(alvo, _explicar(alvo));
    } else if (bloqueou) {
      alvo.bloqueios++;
      alvo._podeUpper = true;
      alvo.espera = 0;
      alvo._mudar(Estado.bloqueando);
    } else if (!travado) {
      alvo.atordoado = atacante.golpe.atordoa;
      alvo._mudar(Estado.atingido);
    }
  }

  // Dá a pista do que aconteceu, sem dizer qual peça trocar.
  String _explicar(Lutador l) {
    if (l.vezesQueTravou > 0) {
      final parte = (l.danoTravado / l.danoTotal * 100).round();
      final vezes = l.vezesQueTravou == 1 ? 'vez' : 'vezes';
      return 'O motor travou de calor ${l.vezesQueTravou} $vezes. '
          'Parado, levou $parte% de todo o dano.';
    }
    final errou = l.golpesDados - l.golpesCertos;
    final parou = outro(l).bloqueios;
    if ((errou + parou) * 2 >= l.golpesDados) {
      return 'De ${l.golpesDados} golpes: $errou no ar e $parou nos braços '
          'do rival.';
    }
    return 'A blindagem cedeu e os golpes chegaram ao núcleo.';
  }

  void _terminar(Lutador perdedor, String motivo) {
    perdedor._mudar(Estado.caido);
    vencedor = outro(perdedor);
    causa = motivo;
    novidades.add(Acontecimento(Tipo.fim, perdedor));
  }
}
