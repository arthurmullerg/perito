import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:perito/abertura.dart';
import 'package:perito/musica.dart';
import 'package:perito/sintese.dart';

double _maior(Float32List dados) =>
    dados.fold(0.0, (maior, x) => x.abs() > maior ? x.abs() : maior);

void main() {
  test('todo efeito faz barulho, sem estourar, e termina em silêncio', () {
    for (final efeito in Efeito.values) {
      final dados = criarEfeito(efeito);
      expect(dados.every((x) => x.isFinite), true, reason: efeito.name);
      expect(_maior(dados), inInclusiveRange(0.3, 1), reason: efeito.name);
      expect(dados.last.abs(), lessThan(0.01), reason: efeito.name);
    }
  });

  test('todo ambiente se repete sem um pulo na emenda', () {
    for (final ambiente in Ambiente.values) {
      final dados = criarAmbiente(ambiente);
      expect(dados.every((x) => x.isFinite), true, reason: ambiente.name);
      expect(_maior(dados), inInclusiveRange(0.3, 1), reason: ambiente.name);
      // O pulo do fim para o começo não pode passar do maior pulo normal.
      var maiorPulo = 0.0;
      for (var i = 1; i < dados.length; i++) {
        final pulo = (dados[i] - dados[i - 1]).abs();
        if (pulo > maiorPulo) maiorPulo = pulo;
      }
      expect(
        (dados.first - dados.last).abs(),
        lessThanOrEqualTo(maiorPulo),
        reason: ambiente.name,
      );
    }
  });

  test('a música não estoura e se repete sem um pulo', () async {
    final dados = await criarMusica();
    expect(dados.every((x) => x.isFinite), true);
    expect(_maior(dados), closeTo(0.8, 0.01));
    expect((dados.first - dados.last).abs(), lessThan(0.05));
    // A música é contínua: nenhum meio segundo pode ficar vazio.
    for (var i = 0; i + taxa ~/ 2 <= dados.length; i += taxa ~/ 2) {
      final trecho = Float32List.sublistView(dados, i, i + taxa ~/ 2);
      expect(_maior(trecho), greaterThan(0.1), reason: 'segundo ${i ~/ taxa}');
    }
  });

  test('a chuva é macia: quase não tem agudos', () {
    final dados = criarAmbiente(Ambiente.chuva);
    var agudos = 0.0, total = 0.0;
    for (var i = 1; i < dados.length; i++) {
      agudos += (dados[i] - dados[i - 1]).abs();
      total += dados[i].abs();
    }
    expect(agudos / total, lessThan(0.4));
  });

  test('a oficina não tem chiado, para não parecer chuva', () {
    final dados = criarAmbiente(Ambiente.oficina);
    var agudos = 0.0, total = 0.0;
    for (var i = 1; i < dados.length; i++) {
      agudos += (dados[i] - dados[i - 1]).abs();
      total += dados[i].abs();
    }
    expect(agudos / total, lessThan(0.05));
  });

  test('a abertura toca todos os sons soltos, sem amontoar', () {
    for (final chovendo in [true, false]) {
      final abertura = Abertura(chovendo: chovendo, sorteio: math.Random(5));
      final ouvidos = <Efeito>{};
      var ultimo = -10.0;
      // Dez minutos de menu, a 60 quadros por segundo.
      for (var i = 0; i < 36000; i++) {
        final t = i / 60;
        final novo = abertura.passar(1 / 60);
        if (novo == null) continue;
        expect(t - ultimo, greaterThan(Abertura.silencio - 0.05));
        expect(novo.lado.abs(), lessThanOrEqualTo(0.9));
        expect(chovendo || !novo.som.soNaChuva, true);
        ultimo = t;
        ouvidos.add(novo.som.efeito);
      }
      expect(ouvidos, {
        for (final s in sonsSoltos)
          if (chovendo || !s.soNaChuva) s.efeito,
      });
    }
  });

  test('o eco some até o silêncio', () {
    final eco = criarEco(1, 48000);
    expect(eco.every((x) => x.isFinite), true);
    expect(_maior(eco), greaterThan(0.05));
    expect(eco.last.abs(), lessThan(0.001));
  });
}
