import 'package:flutter_test/flutter_test.dart';
import 'package:perito/ritmo.dart';

// Deixa o tempo passar em quadros, como no jogo, e junta as batidas.
List<Batida> passar(Ritmo r, double segundos) => [
  for (var i = 0; i < segundos * 60; i++) ...r.andar(1 / 60),
];

void main() {
  test('antes da luta, silêncio', () {
    expect(passar(Ritmo(), 5), isEmpty);
  });

  test('perto do fim, o ritmo é mais rápido e mais forte', () {
    final calmo = passar(Ritmo()..mudar(Animo.torcendo), 20);
    final tenso = passar(
      Ritmo()
        ..mudar(Animo.torcendo)
        ..tensao = 1,
      20,
    );
    expect(tenso.length, greaterThan(calmo.length * 1.6));
    double maior(List<Batida> b) =>
        b.map((x) => x.forca).reduce((a, c) => a > c ? a : c);
    expect(maior(tenso), greaterThan(maior(calmo)));
    // Metade dos passos é pausa: nunca vira um barulho contínuo.
    expect(tenso.length / 20, lessThan(3));
  });

  test('o punho encosta na grade na hora da batida', () {
    final r = Ritmo()..mudar(Animo.torcendo);
    var punhos = 0;
    for (var i = 0; i < 1200; i++) {
      if (r.andar(1 / 60).any((b) => b.punho)) {
        punhos++;
        expect(r.braco, lessThan(0.06));
      }
    }
    expect(punhos, greaterThan(8));
  });

  test('no golpe pesado todos se calam, e depois voltam', () {
    final r = Ritmo()..mudar(Animo.torcendo);
    passar(r, 3);
    r.calar(1);
    expect(passar(r, 0.95), isEmpty);
    expect(passar(r, 2), isNotEmpty);
  });

  test('a festa e o luto acabam em silêncio', () {
    final festa = Ritmo()..mudar(Animo.festa);
    expect(passar(festa, 6).length, greaterThan(12));
    expect(passar(festa, 5), isEmpty);
    final luto = Ritmo()..mudar(Animo.luto);
    expect(passar(luto, 1.8), isEmpty);
    expect(passar(luto, 6).length, 3);
    expect(passar(luto, 5), isEmpty);
  });
}
