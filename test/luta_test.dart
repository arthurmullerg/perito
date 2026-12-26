import 'package:flutter_test/flutter_test.dart';
import 'package:perito/caderno.dart';
import 'package:perito/historia.dart';
import 'package:perito/luta.dart';
import 'package:perito/pecas.dart';
import 'package:perito/progresso.dart';
import 'package:perito/rivais.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Roda uma luta inteira de uma vez, sem desenhar nada.
Luta lutar(Montagem montagem, {double quadro = 1 / 60, int rival = 0}) {
  final luta = Luta(minha: montagem.ficha, dele: rivais[rival].ficha);
  for (var i = 0; i < 20000 && !luta.acabou; i++) {
    luta.avancar(quadro);
  }
  return luta;
}

void main() {
  const original = Montagem();

  test('a mesma luta termina sempre igual, em celular lento ou rápido', () {
    final rapido = lutar(original, quadro: 1 / 120);
    final lento = lutar(original, quadro: 1 / 24);
    expect(rapido.causa, lento.causa);
    expect(rapido.vencedor!.ficha.nome, lento.vencedor!.ficha.nome);
    expect(rapido.vencedor!.nucleo, lento.vencedor!.nucleo);
  });

  test('com as peças originais, o motor trava e o robô perde', () {
    final luta = lutar(original);
    expect(luta.vencedor, luta.rival);
    expect(luta.eu.vezesQueTravou, greaterThan(0));
  });

  test('trocar só a blindagem resolve o caso', () {
    final luta = lutar(original.trocar(Grupo.blindagem));
    expect(luta.vencedor, luta.eu);
    expect(luta.eu.vezesQueTravou, 0);
  });

  test('trocar só outra peça não resolve', () {
    for (final grupo in [Grupo.motor, Grupo.bateria, Grupo.bracos]) {
      final luta = lutar(original.trocar(grupo));
      expect(luta.vencedor, luta.rival, reason: 'trocando ${grupo.name}');
    }
  });

  test('trocar duas vezes volta à peça de antes', () {
    final volta = original.trocar(Grupo.motor).trocar(Grupo.motor);
    expect(volta.peca(Grupo.motor), original.peca(Grupo.motor));
  });

  test('o robô escolhe o golpe pela situação', () {
    // Quente, se poupa com jabs. Frio, não precisa.
    expect(lutar(original).eu.poupados, greaterThan(0));
    final frio = lutar(original.trocar(Grupo.blindagem));
    expect(frio.eu.poupados, 0);
    // Frio, também consegue desviar e contra-atacar com um gancho.
    expect(frio.eu.usados[Golpe.gancho], greaterThan(0));
  });

  test('das 16 montagens iniciais, só 4 vencem a Bigorna', () {
    var vitorias = 0;
    for (var n = 0; n < 16; n++) {
      final luta = lutar(
        Montagem({
          Grupo.motor: n & 1,
          Grupo.bateria: n >> 1 & 1,
          Grupo.blindagem: n >> 2 & 1,
          Grupo.bracos: n >> 3 & 1,
        }),
      );
      if (luta.vencedor == luta.eu) vitorias++;
    }
    expect(vitorias, 4);
  });

  test('o caderno anota as trocas e não repete montagem', () {
    final caderno = Caderno();
    final comMotor = original.trocar(Grupo.motor);
    for (final m in [original, original, comMotor, original]) {
      caderno.anotar(m, lutar(m));
    }
    expect(caderno.anotacoes.length, 2);
    expect(caderno.anotacoes[0].trocas, isEmpty);
    expect(caderno.anotacoes[1].trocas, ['Motor Forte → Motor Econômico']);
    expect(caderno.anotacoes[1].venceu, false);

    // A troca é contada a partir da última luta, mesmo que ela seja repetida.
    final comBlindagem = original.trocar(Grupo.blindagem);
    caderno.anotar(comBlindagem, lutar(comBlindagem));
    expect(caderno.anotacoes.last.trocas, [
      'Blindagem Fechada → Blindagem Aberta',
    ]);
    expect(caderno.anotacoes.last.venceu, true);
    expect(caderno.jaTestou(original, 0)!.numero, 1);
  });

  test('o jogo salva e traz de volta o caso', () async {
    SharedPreferences.setMockInitialValues({});
    await carregarProgresso();
    expect(momentoAtual, Momento.inicio);

    caderno.anotar(original, lutar(original));
    montagemAtual = original.trocar(Grupo.motor);
    caderno.anotar(montagemAtual, lutar(montagemAtual));
    await salvarProgresso();
    final antes = [for (final a in caderno.anotacoes) a.causa];

    // Finge que o jogo fechou e abriu.
    caderno.limpar();
    montagemAtual = original;
    await carregarProgresso();
    expect(montagemAtual.opcao(Grupo.motor), 1);
    expect([for (final a in caderno.anotacoes) a.causa], antes);
    expect(caderno.anotacoes[1].trocas, ['Motor Forte → Motor Econômico']);
    expect(momentoAtual, Momento.investigando);

    final vencedora = original.trocar(Grupo.blindagem);
    caderno.anotar(vencedora, lutar(vencedora));
    expect(momentoAtual, Momento.venceu);

    await novoCaso();
    await carregarProgresso();
    expect(caderno.anotacoes, isEmpty);
    expect(momentoAtual, Momento.inicio);
  });

  // A montagem que resolve o primeiro caso.
  final aberta = original.trocar(Grupo.blindagem);

  test('o que vence a Bigorna perde para a Vela, por outro motivo', () {
    final luta = lutar(aberta, rival: 1);
    expect(luta.vencedor, luta.rival);
    expect(luta.eu.vezesQueTravou, 0);
    // A pista: metade ou mais dos golpes não deu em nada.
    final perdidos =
        luta.eu.golpesDados - luta.eu.golpesCertos + luta.rival.bloqueios;
    expect(perdidos * 2, greaterThanOrEqualTo(luta.eu.golpesDados));
    expect(luta.causa, contains('no ar e'));
  });

  test('contra a Vela, a partir daí, só trocar o braço resolve', () {
    for (final grupo in [Grupo.motor, Grupo.bateria, Grupo.blindagem]) {
      final luta = lutar(aberta.trocar(grupo), rival: 1);
      expect(luta.vencedor, luta.rival, reason: 'trocando ${grupo.name}');
    }
    for (final braco in [1, 2]) {
      final luta = lutar(aberta.trocar(Grupo.bracos, braco), rival: 1);
      expect(luta.vencedor, luta.eu, reason: 'braço $braco');
    }
  });

  test('das 16 montagens iniciais, só 2 vencem a Vela', () {
    final vencem = [
      for (var n = 0; n < 16; n++)
        if (lutar(Montagem.doCodigo(n), rival: 1) case final l
            when l.vencedor == l.eu)
          n,
    ];
    expect(vencem, [12, 14]);
  });

  test('sequência, bloqueio e upper aparecem nas lutas', () {
    final bigorna = lutar(aberta);
    expect(bigorna.eu.sequencias, greaterThan(0));
    final vela = lutar(aberta, rival: 1);
    expect(vela.rival.bloqueios, greaterThan(0));
    expect(vela.rival.usados[Golpe.upper], greaterThan(0));
    // O braço da Bigorna passa por cima de qualquer bloqueio.
    final braco = lutar(aberta.trocar(Grupo.bracos, 2), rival: 1);
    expect(braco.rival.bloqueios, 0);
  });

  test('a Martelada só sai com braço pesado e o rival parado ou aberto', () {
    var minhas = 0, delas = 0;
    for (var rival = 0; rival < rivais.length; rival++) {
      for (var n = 0; n < 16; n++) {
        final luta = Luta(
          minha: Montagem.doCodigo(n).ficha,
          dele: rivais[rival].ficha,
        );
        final antes = {luta.eu: 0, luta.rival: 0};
        while (!luta.acabou) {
          final parado = {
            for (final l in antes.keys)
              l: luta.outro(l).estado == Estado.travado,
          };
          luta.avancar(Luta.passo);
          for (final l in antes.keys) {
            final agora = l.usados[Golpe.martelada]!;
            if (agora > antes[l]!) {
              expect(l.ficha.martelo, true);
              // O rival pode ter travado neste mesmo instante.
              final alvo = luta.outro(l);
              expect(
                parado[l]! ||
                    alvo.estado == Estado.travado ||
                    alvo.blindagem <= 0,
                true,
              );
            }
            antes[l] = agora;
          }
        }
        minhas += antes[luta.eu]!;
        delas += antes[luta.rival]!;
      }
    }
    expect(minhas, greaterThan(0));
    expect(delas, greaterThan(0));
  });

  test('na primeira luta, o motor trava e a Bigorna usa a Martelada', () {
    final luta = lutar(original);
    expect(luta.rival.usados[Golpe.martelada], greaterThan(0));
    expect(luta.eu.usados[Golpe.martelada], 0);
  });

  test('toda luta possível termina, e com as contas certas', () {
    for (var rival = 0; rival < rivais.length; rival++) {
      for (var n = 0; n < 16; n++) {
        for (final braco in [0, 1, 2]) {
          for (final olho in [0, 1]) {
            final m = Montagem.doCodigo(n)
                .trocar(Grupo.bracos, braco)
                .trocar(Grupo.sensores, olho);
            final l = lutar(m, rival: rival);
            expect(l.acabou, true, reason: '${m.codigo}');
            for (final x in [l.eu, l.rival]) {
              expect(x.nucleo.isFinite && x.nucleo >= 0, true);
              expect(x.golpesCertos, lessThanOrEqualTo(x.golpesDados));
            }
          }
        }
      }
    }
  });

  test('o código guarda qualquer montagem, até com peças de prêmio', () {
    final vistos = <int>{};
    for (var n = 0; n < 8; n++) {
      for (final braco in [0, 1, 2]) {
        for (final olho in [0, 1]) {
          final m = Montagem.doCodigo(n)
              .trocar(Grupo.bracos, braco)
              .trocar(Grupo.sensores, olho);
          expect(Montagem.doCodigo(m.codigo).igual(m), true);
          expect(vistos.add(m.codigo), true);
        }
      }
    }
  });

  test('a peça de prêmio só aparece depois da vitória', () {
    expect(original.alternativas(Grupo.bracos, {}), [1]);
    expect(original.alternativas(Grupo.bracos, {0}), [1, 2]);
    expect(original.alternativas(Grupo.sensores, {0}), isEmpty);
    expect(original.alternativas(Grupo.sensores, {0, 1}), [1]);
  });

  test('a história avança um pedaço por vez', () {
    final caderno = Caderno();
    expect(fragmentos(caderno).length, 0);
    caderno.anotar(original, lutar(original));
    expect(fragmentos(caderno).length, 1);
    caderno.anotar(aberta, lutar(aberta));
    expect(fragmentos(caderno).length, 2);
    caderno.anotar(aberta, lutar(aberta, rival: 1), 1);
    expect(fragmentos(caderno).length, 3);
    // A mesma montagem contra outro rival é outra anotação.
    expect(caderno.anotacoes.length, 3);
    final martelo = aberta.trocar(Grupo.bracos);
    caderno.anotar(martelo, lutar(martelo, rival: 1), 1);
    expect(fragmentos(caderno).length, 4);
    expect(caderno.vencidos, {0, 1});
  });

  test('um caso salvo antes da Vela continua valendo', () async {
    SharedPreferences.setMockInitialValues({
      'montagem': 4,
      'lutas': ['0', '4'],
    });
    await carregarProgresso();
    expect(caderno.anotacoes.length, 2);
    expect(caderno.vencidos, {0});
    expect(rivalAtual, 0);
    expect(momentoAtual, Momento.venceu);

    // Passa para a Vela, perde, fecha e abre.
    rivalAtual = 1;
    expect(momentoAtual, Momento.venceu);
    caderno.anotar(aberta, lutar(aberta, rival: 1), 1);
    await salvarProgresso();
    caderno.limpar();
    rivalAtual = 0;
    await carregarProgresso();
    expect(rivalAtual, 1);
    expect(caderno.anotacoes.last.rival, 1);
    expect(momentoAtual, Momento.investigando);
    await novoCaso();
    expect(rivalAtual, 0);
  });
}
