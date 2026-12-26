import 'dart:math' as math;
import 'dart:typed_data';

// Os sons do jogo, feitos com matemática. Nenhum arquivo de áudio.
//
// Um som é uma lista de números entre -1 e 1: a posição do alto-falante,
// 22050 vezes por segundo. Tudo aqui nasce de três ingredientes:
//   tom   = uma onda que se repete (quanto mais rápida, mais agudo)
//   ruído = números sorteados (chuva, vapor, multidão)
//   queda = o volume diminuindo com o tempo (é o que faz soar como batida)

const taxa = 22050;

enum Efeito {
  passar,
  confirmar,
  estalo,
  motor,
  jab,
  direto,
  gancho,
  bloqueio,
  vento,
  placa,
  braco,
  travou,
  voltou,
  queda,
  vitoria,
  derrota,
  // Sons soltos da abertura:
  gota,
  coracao,
  corrente,
  rangido,
  sino,
  trovao,
  martelada,
  // A plateia:
  punhos,
  pes,
}

enum Ambiente { chuva, noite, oficina }

// ---------------------------------------------------------------------------
// 1. FERRAMENTAS
// ---------------------------------------------------------------------------
class _Fita {
  final Float32List dados;
  final math.Random sorteio;

  _Fita(double segundos, {int numero = 1})
    : dados = Float32List((segundos * taxa).round()),
      sorteio = math.Random(numero);

  // Soma um som à fita a partir de um instante. A função recebe o tempo, em
  // segundos, desde o começo desse som.
  void somar(double comeco, double dura, double Function(double t) onda) {
    final primeiro = (comeco * taxa).round();
    final total = (dura * taxa).round();
    for (var i = 0; i < total && primeiro + i < dados.length; i++) {
      dados[primeiro + i] += onda(i / taxa);
    }
  }

  // Um tom que pode mudar de altura. "queda" é quão rápido ele some.
  void tom(
    double comeco,
    double dura, {
    required double de,
    double? ate,
    required double queda,
    double volume = 1,
  }) {
    var fase = 0.0;
    somar(comeco, dura, (t) {
      final altura = de + ((ate ?? de) - de) * math.min(1, t / dura * 2.5);
      fase += 2 * math.pi * altura / taxa;
      final entrada = math.min(1.0, t * 700);
      return math.sin(fase) * math.exp(-t * queda) * entrada * volume;
    });
  }

  // Ruído filtrado. "grave" e "agudo" vão de 0 a 1 e dizem o que passa.
  void ruido(
    double comeco,
    double dura, {
    double grave = 0,
    double agudo = 1,
    required double Function(double t) volume,
  }) {
    var baixo = 0.0, base = 0.0;
    somar(comeco, dura, (t) {
      final cru = sorteio.nextDouble() * 2 - 1;
      baixo += (cru - baixo) * agudo;
      base += (baixo - base) * grave;
      return (baixo - (grave > 0 ? base : 0)) * volume(t);
    });
  }

  // Metal batido: vários tons que não combinam entre si.
  void metal(double comeco, double altura, double dura, double volume) {
    const partes = [1.0, 1.47, 2.09, 2.56, 3.42, 4.31];
    for (final (i, parte) in partes.indexed) {
      tom(
        comeco,
        dura,
        de: altura * parte,
        queda: (3 + i * 2.2) / dura,
        volume: volume / (1 + i * 0.7),
      );
    }
  }

  // Deixa o ponto mais alto sempre no mesmo volume.
  Float32List pronta([double pico = 0.9]) {
    var maior = 0.0;
    for (final x in dados) {
      maior = math.max(maior, x.abs());
    }
    if (maior == 0) return dados;
    final fim = math.min(dados.length, 200);
    for (var i = 0; i < dados.length; i++) {
      // Os últimos pontos descem até zero, para não dar um clique.
      final saida = math.min(1.0, (dados.length - 1 - i) / fim);
      dados[i] = dados[i] / maior * pico * saida;
    }
    return dados;
  }

  // Emenda o fim no começo, para repetir sem ninguém notar.
  // Tons já se encaixam sozinhos; ruído precisa de uma mistura mais forte.
  Float32List emendada(double pico, {bool tons = false}) {
    const emenda = taxa ~/ 2;
    final total = dados.length - emenda;
    final saida = Float32List(total);
    var maior = 0.001;
    for (var i = 0; i < total; i++) {
      var x = dados[i];
      if (i < emenda) {
        final p = i / emenda;
        x = tons
            ? x * p + dados[total + i] * (1 - p)
            : x * math.sqrt(p) + dados[total + i] * math.sqrt(1 - p);
      }
      saida[i] = x;
      maior = math.max(maior, x.abs());
    }
    for (var i = 0; i < total; i++) {
      saida[i] = saida[i] / maior * pico;
    }
    return saida;
  }
}

// ---------------------------------------------------------------------------
// 2. EFEITOS: sons curtos
// ---------------------------------------------------------------------------

// Uma pancada: grave do peso + estouro + metal ressoando.
// peso = 0 é leve, 1 é enorme.
Float32List _pancada(double peso) {
  final fita = _Fita(0.45 + peso * 0.6, numero: 3);
  fita
    ..tom(
      0,
      0.2 + peso * 0.35,
      de: 170 - peso * 50,
      ate: 48 - peso * 10,
      queda: 16 - peso * 9,
      volume: 0.9 + peso * 0.5,
    )
    ..ruido(
      0,
      0.12 + peso * 0.1,
      agudo: 0.75 - peso * 0.35,
      volume: (t) => math.exp(-t * (55 - peso * 25)) * 0.9,
    )
    ..metal(0.004, 560 - peso * 270, 0.3 + peso * 0.6, 0.35);
  return fita.pronta();
}

Float32List criarEfeito(Efeito efeito) {
  switch (efeito) {
    case Efeito.passar:
      return (_Fita(0.05)..tom(0, 0.05, de: 1500, queda: 110)).pronta(0.5);
    case Efeito.confirmar:
      return (_Fita(0.35)
            ..tom(0, 0.3, de: 150, ate: 70, queda: 14)
            ..metal(0, 420, 0.3, 0.3))
          .pronta();
    case Efeito.estalo:
      // Metal frio estalando: três batidinhas fora de ritmo.
      return (_Fita(1.1)
            ..metal(0, 910, 0.35, 0.5)
            ..metal(0.09, 760, 0.3, 0.3)
            ..metal(0.42, 1040, 0.5, 0.2))
          .pronta();
    case Efeito.motor:
      // Dá partida, falha uma vez e pega.
      final fita = _Fita(1.7);
      var fase = 0.0, liso = 0.0;
      fita.somar(0, 1.7, (t) {
        final forca = t < 0.35 ? t * 1.6 : math.min(1.0, 0.25 + (t - 0.35));
        fase += (28 + forca * 46) / taxa;
        final serra = (fase % 1) * 2 - 1;
        liso += (serra - liso) * (0.05 + forca * 0.1);
        final some = math.min(1.0, (1.7 - t) * 2);
        return liso * forca * some * (0.8 + 0.2 * math.sin(t * 90));
      });
      return fita.pronta();
    case Efeito.jab:
      return _pancada(0.1);
    case Efeito.direto:
      return _pancada(0.5);
    case Efeito.gancho:
      return _pancada(1);
    case Efeito.bloqueio:
      // Metal contra metal: seco e agudo, sem o grave da pancada.
      return (_Fita(0.4, numero: 6)
            ..metal(0, 720, 0.35, 0.6)
            ..tom(0, 0.1, de: 240, ate: 150, queda: 34, volume: 0.6)
            ..ruido(0, 0.04, volume: (t) => math.exp(-t * 90) * 0.4))
          .pronta(0.75);
    case Efeito.vento:
      return (_Fita(0.3)..ruido(
            0,
            0.3,
            grave: 0.08,
            agudo: 0.35,
            volume: (t) => math.pow(math.sin(math.pi * t / 0.3), 2).toDouble(),
          ))
          .pronta();
    case Efeito.placa:
      // Quica no chão, cada vez mais fraca e mais rápida.
      final fita = _Fita(1.2);
      for (final (quando, altura, volume) in const [
        (0.0, 640.0, 0.8),
        (0.24, 700.0, 0.45),
        (0.4, 660.0, 0.26),
        (0.49, 720.0, 0.15),
      ]) {
        fita
          ..metal(quando, altura, 0.5, volume)
          ..tom(quando, 0.08, de: 200, ate: 90, queda: 40, volume: volume);
      }
      return fita.pronta();
    case Efeito.braco:
      final fita = _Fita(1.4, numero: 8);
      // Faíscas de fio partido, e depois o peso no chão.
      fita.ruido(
        0,
        0.35,
        grave: 0.3,
        volume: (t) => math.sin(t * 380) > 0.3 ? 0.4 * (1 - t / 0.35) : 0,
      );
      for (final (quando, volume) in const [
        (0.42, 1.0),
        (0.72, 0.5),
        (0.9, 0.25),
      ]) {
        fita
          ..metal(quando, 330, 0.5, volume * 0.5)
          ..tom(quando, 0.2, de: 120, ate: 50, queda: 16, volume: volume);
      }
      return fita.pronta();
    case Efeito.travou:
      // Vapor escapando e o motor morrendo.
      return (_Fita(1.5)
            ..ruido(
              0,
              1.4,
              grave: 0.35,
              volume: (t) => math.exp(-t * 2.4) * math.min(1, t * 30) * 0.7,
            )
            ..tom(0, 1.2, de: 260, ate: 38, queda: 2.6, volume: 0.7))
          .pronta();
    case Efeito.voltou:
      return (_Fita(0.9)
            ..tom(0, 0.8, de: 55, ate: 230, queda: 2.4)
            ..tom(0.05, 0.7, de: 110, ate: 460, queda: 3.5, volume: 0.35)
            ..metal(0.32, 880, 0.4, 0.25))
          .pronta();
    case Efeito.queda:
      final fita = _Fita(1.9, numero: 4);
      fita
        ..tom(0, 0.9, de: 95, ate: 30, queda: 4.5, volume: 1.4)
        ..ruido(0, 0.6, agudo: 0.12, volume: (t) => math.exp(-t * 7) * 1.6)
        ..metal(0, 210, 1.2, 0.45)
        ..metal(0.3, 380, 0.7, 0.28)
        ..metal(0.52, 560, 0.6, 0.16);
      return fita.pronta();
    case Efeito.vitoria:
      // Quatro sinos subindo.
      final fita = _Fita(2.6);
      for (final (i, altura) in const [220.0, 277.2, 329.6, 440.0].indexed) {
        fita
          ..tom(i * 0.17, 2, de: altura, queda: 2.2, volume: 0.6)
          ..tom(i * 0.17, 1.6, de: altura * 2.01, queda: 3.6, volume: 0.22);
      }
      return fita.pronta(0.75);
    case Efeito.derrota:
      // Duas notas graves que quase combinam: por isso incomoda.
      return (_Fita(2.6)
            ..tom(0, 2.5, de: 110, ate: 98, queda: 1.6)
            ..tom(0.02, 2.5, de: 116.5, ate: 103, queda: 1.7, volume: 0.7)
            ..tom(0, 2.5, de: 55, ate: 49, queda: 1.3, volume: 0.8))
          .pronta(0.75);
    case Efeito.gota:
      // Uma gota numa poça: o som sobe rápido e some.
      return (_Fita(0.3)
            ..tom(0, 0.22, de: 520, ate: 1050, queda: 24)
            ..tom(0.07, 0.15, de: 800, ate: 1300, queda: 34, volume: 0.3))
          .pronta();
    case Efeito.coracao:
      // O núcleo do robô, ainda vivo: duas batidas surdas.
      return (_Fita(1)
            ..tom(0, 0.4, de: 78, ate: 50, queda: 11)
            ..tom(0.27, 0.45, de: 68, ate: 44, queda: 10, volume: 0.65))
          .pronta();
    case Efeito.corrente:
      // Elos de corrente balançando no vento.
      final fita = _Fita(1.8, numero: 12);
      for (var i = 0; i < 9; i++) {
        fita.metal(
          i * 0.13 + fita.sorteio.nextDouble() * 0.1,
          1150 + fita.sorteio.nextDouble() * 700,
          0.25,
          0.15 + 0.35 * math.sin(math.pi * (i + 1) / 10),
        );
      }
      return fita.pronta();
    case Efeito.rangido:
      // Uma viga grande cedendo: grave, áspero e devagar.
      final fita = _Fita(2.8);
      var fase = 0.0;
      fita.somar(0, 2.8, (t) {
        final altura = 92 - t * 11 + 5 * math.sin(t * 5.3);
        fase += 2 * math.pi * altura / taxa;
        final aspero = 0.65 + 0.35 * math.sin(t * 95 + 2 * math.sin(t * 7));
        final volume = math.pow(math.sin(math.pi * t / 2.8), 1.5);
        return (math.sin(fase) +
                math.sin(fase * 2.76) * 0.35 +
                math.sin(fase * 5.4) * 0.12) *
            aspero *
            volume;
      });
      return fita.pronta();
    case Efeito.sino:
      // Um sino velho, muito longe. Combina com o ré menor da música.
      final fita = _Fita(4.5);
      for (final (altura, queda, volume) in const [
        (146.8, 0.9, 0.6),
        (293.7, 1.3, 0.5),
        (349.2, 1.7, 0.3),
        (587.3, 2.6, 0.16),
        (789.0, 4.0, 0.08),
      ]) {
        fita
          ..tom(0, 4.5, de: altura, queda: queda, volume: volume)
          // Uma cópia quase igual faz o sino ondular.
          ..tom(0, 4.5, de: altura * 1.003, queda: queda, volume: volume * 0.6);
      }
      return fita.pronta();
    case Efeito.martelada:
      // O maior impacto do jogo: um estouro grave e uma chapa que fica cantando.
      final fita = _Fita(2.2, numero: 41);
      fita
        ..tom(0, 1.1, de: 120, ate: 26, queda: 3.6, volume: 1.7)
        ..tom(0, 0.25, de: 210, ate: 60, queda: 17, volume: 0.9)
        ..ruido(0, 0.35, agudo: 0.3, volume: (t) => math.exp(-t * 16) * 1.3)
        ..metal(0.004, 175, 1.9, 0.5)
        ..metal(0.03, 262, 1.2, 0.25);
      return fita.pronta(0.95);
    case Efeito.punhos:
      // Muitos punhos na grade, quase juntos: cada um num ferro diferente.
      final fita = _Fita(0.7, numero: 31);
      for (var i = 0; i < 12; i++) {
        final quando = fita.sorteio.nextDouble() * 0.055;
        fita
          ..metal(quando, 230 + fita.sorteio.nextDouble() * 260, 0.32, 0.3)
          ..tom(quando, 0.12, de: 190, ate: 95, queda: 30, volume: 0.55);
      }
      return fita.pronta(0.8);
    case Efeito.pes:
      // Pés pesados na passarela: quase só o grave.
      final fita = _Fita(0.6, numero: 32);
      for (var i = 0; i < 9; i++) {
        final quando = fita.sorteio.nextDouble() * 0.06;
        fita
          ..tom(quando, 0.35, de: 105, ate: 52, queda: 13, volume: 0.6)
          ..metal(quando, 150 + fita.sorteio.nextDouble() * 60, 0.2, 0.08);
      }
      return fita.pronta(0.8);
    case Efeito.trovao:
      // Trovão distante: só o ronco chega até aqui, em três ondas.
      return (_Fita(5.5, numero: 17)..ruido(
            0,
            5.5,
            grave: 0.002,
            agudo: 0.018,
            volume: (t) {
              double onda(double quando, double forca, double some) =>
                  t < quando
                  ? 0
                  : forca *
                        math.min(1, (t - quando) * 4) *
                        math.exp(-(t - quando) * some);
              return onda(0, 0.6, 1.6) +
                  onda(0.8, 1, 1.1) +
                  onda(2.1, 0.6, 1.3);
            },
          ))
          .pronta();
  }
}

// ---------------------------------------------------------------------------
// 3. AMBIENTES: sons longos, que se repetem sem parar
// ---------------------------------------------------------------------------
Float32List criarAmbiente(Ambiente ambiente) {
  // Chuva e vento têm tamanhos que não combinam (17 e 23 segundos). Tocando
  // juntos, demoram mais de 6 minutos para se repetir igual.
  final dura = switch (ambiente) {
    Ambiente.chuva => 17.5,
    Ambiente.noite => 23.5,
    _ => 6.5,
  };
  final fita = _Fita(dura, numero: 21);
  switch (ambiente) {
    case Ambiente.chuva:
      fita
        // Chuva ouvida de longe: quase sem agudos, com um sopro grave.
        ..ruido(
          0,
          dura,
          grave: 0.02,
          agudo: 0.035,
          // A chuva aperta e afrouxa, sem pressa.
          volume: (t) => 0.42 + 0.12 * math.sin(2 * math.pi * t / 17),
        )
        ..ruido(0, dura, agudo: 0.015, volume: (_) => 0.6);
      // Poucas gotas perto, bem leves.
      for (var i = 0; i < 60; i++) {
        fita.tom(
          fita.sorteio.nextDouble() * (dura - 0.1),
          0.03,
          de: 600 + fita.sorteio.nextDouble() * 900,
          queda: 190,
          volume: 0.01 + fita.sorteio.nextDouble() * 0.04,
        );
      }
      return fita.emendada(0.6);
    case Ambiente.noite:
      // Vento calmo, que vai e vem.
      fita
        ..ruido(
          0,
          dura,
          agudo: 0.03,
          volume: (t) => 0.6 + 0.4 * math.sin(2 * math.pi * t / 11.5),
        )
        ..ruido(
          0,
          dura,
          grave: 0.05,
          agudo: 0.12,
          volume: (t) => 0.09 + 0.09 * math.sin(2 * math.pi * t / 23),
        );
      return fita.emendada(0.5);
    case Ambiente.oficina:
      // Só o zumbido da lâmpada. Sem ruído: ruído contínuo parece chuva.
      fita.somar(
        0,
        6.5,
        (t) =>
            math.sin(2 * math.pi * 60 * t) * 0.5 +
            math.sin(2 * math.pi * 120 * t) * 0.3 +
            math.sin(2 * math.pi * 240 * t) * 0.06,
      );
      return fita.emendada(0.5, tons: true);
  }
}

// ---------------------------------------------------------------------------
// 4. ECO: como um lugar enorme e vazio responde a um som
// ---------------------------------------------------------------------------
Float32List criarEco(int numero, double taxaDoAudio) {
  const dura = 3.2;
  final sorteio = math.Random(numero);
  final dados = Float32List((dura * taxaDoAudio).round());
  // Metal e névoa engolem os agudos: o eco volta abafado.
  final abafa = 1 - math.exp(-2 * math.pi * 1500 / taxaDoAudio);
  var liso = 0.0;
  for (var i = 0; i < dados.length; i++) {
    final t = i / taxaDoAudio;
    liso += (sorteio.nextDouble() * 2 - 1 - liso) * abafa;
    // Entra aos poucos (o som viaja até a parede) e some devagar.
    dados[i] =
        liso *
        math.min(1, t * 25) *
        math.exp(-t * 1.7) *
        math.min(1, (dura - t) * 4);
  }
  return dados;
}
