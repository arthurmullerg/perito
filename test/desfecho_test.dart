import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perito/desfecho.dart';
import 'package:perito/progresso.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('o final visto fica salvo, e um caso novo começa sem final', () async {
    SharedPreferences.setMockInitialValues({});
    await carregarProgresso();
    expect(finaisVistos, 0);
    finaisVistos |= finalContar;
    await salvarProgresso();
    finaisVistos = 0;
    await carregarProgresso();
    expect(finaisVistos, finalContar);
    finaisVistos |= finalEsquecer;
    expect(finaisVistos, 3);
    await novoCaso();
    await carregarProgresso();
    expect(finaisVistos, 0);
  });

  testWidgets('a página cabe na tela e só deixa seguir depois de lida', (
    t,
  ) async {
    addTearDown(t.view.reset);
    for (final tela in const [Size(360, 740), Size(1280, 720)]) {
      t.view
        ..physicalSize = tela
        ..devicePixelRatio = 1;
      var seguiu = 0;
      await t.pumpWidget(
        MaterialApp(
          home: Center(
            key: ValueKey(tela),
            child: SingleChildScrollView(
              child: PaginaArrancada(aoContinuar: () => seguiu++),
            ),
          ),
        ),
      );
      await t.pump(const Duration(seconds: 1));
      await t.tap(find.text('OLHAR PARA ELE'), warnIfMissed: false);
      expect(seguiu, 0);
      // Um toque na página mostra tudo de uma vez.
      final fim = find.text('Hoje eu fecho a blindagem.');
      await t.ensureVisible(fim);
      await t.pump();
      await t.tap(fim);
      await t.pump();
      final botao = find.text('OLHAR PARA ELE');
      await t.ensureVisible(botao);
      await t.pump();
      await t.tap(botao);
      expect(seguiu, 1);
      expect(t.takeException(), isNull);
    }
  });
}
