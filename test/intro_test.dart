import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perito/intro.dart';
import 'package:perito/progresso.dart';
import 'package:perito/roteiro.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // Com a fonte de verdade: a de teste tem outra largura.
    final fonte = File('fonts/Cinzel.ttf').readAsBytesSync();
    await (FontLoader(
      letraAntiga,
    )..addFont(Future.value(ByteData.sublistView(fonte)))).load();
  });

  test('cada cena aparece uma vez e dá tempo de ler', () {
    // A abertura vai até o título; os dois finais usam o resto.
    final titulo = Cena.titulo.index + 1;
    expect([for (final t in roteiro) t.cena], Cena.values.take(titulo));
    expect({
      for (final t in [...roteiroContar, ...roteiroEsquecer]) t.cena,
    }, Cena.values.skip(titulo).toSet());
    for (final t in [...roteiro, ...roteiroContar, ...roteiroEsquecer]) {
      expect(t.dura - t.escrita, greaterThanOrEqualTo(2.3), reason: t.fala);
      for (final s in t.sons) {
        expect(s.quando, lessThan(t.dura), reason: t.fala);
      }
    }
    // O texto da última cena termina antes de o título entrar.
    expect(roteiro.last.escrita + 1.5, lessThan(horaDoTitulo));
    expect(roteiroContar.last.escrita + 1.5, lessThan(horaDosCreditos));
    // Dá tempo de aparecer tudo e de ler a última linha.
    expect(
      horaDosCreditos + 2 + creditos.length * 1.3 + 4,
      lessThan(roteiroContar.last.dura),
    );
    final total = roteiro.fold(0.0, (soma, t) => soma + t.dura);
    expect(total, inInclusiveRange(60, 100));
  });

  test('o filme só passa sozinho na primeira vez', () async {
    SharedPreferences.setMockInitialValues({'montagem': 4});
    await carregarProgresso();
    expect(filmeVisto, false);
    filmeVisto = true;
    await salvarProgresso();
    filmeVisto = false;
    await carregarProgresso();
    expect(filmeVisto, true);
  });

  testWidgets('a caixa de fala cabe no celular e no computador', (t) async {
    for (final tela in const [Size(360, 740), Size(1280, 720)]) {
      t.view
        ..physicalSize = tela
        ..devicePixelRatio = 1;
      for (final tomada in [...roteiro, ...roteiroContar, ...roteiroEsquecer]) {
        await t.pumpWidget(
          MaterialApp(
            home: Center(
              child: CaixaDeFala(
                texto: tomada.fala,
                tempo: 9,
                resta: 9,
                emPe: tela.width < tela.height,
              ),
            ),
          ),
        );
        expect(t.takeException(), isNull);
        final caixa = t.getSize(find.byType(CaixaDeFala));
        expect(caixa.width, lessThanOrEqualTo(tela.width));
        expect(caixa.height, lessThan(tela.height * 0.4));
      }
    }
    addTearDown(t.view.reset);
  });
}
