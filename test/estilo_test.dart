import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perito/caderno.dart';
import 'package:perito/estilo.dart';
import 'package:perito/luta.dart';
import 'package:perito/pecas.dart';
import 'package:perito/rivais.dart';

void main() {
  testWidgets('o botão responde ao toque e ao teclado, e apagado não', (
    t,
  ) async {
    var toques = 0;
    Widget tela(VoidCallback? acao) => MaterialApp(
      home: Center(child: Botao('Testar', aoTocar: acao)),
    );
    await t.pumpWidget(tela(() => toques++));
    await t.tap(find.text('TESTAR'));
    expect(toques, 1);
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(toques, 2);

    await t.pumpWidget(tela(null));
    await t.tap(find.text('TESTAR'));
    expect(toques, 2);
  });

  testWidgets('o caderno cabe na tela, cheio ou vazio, e fecha', (t) async {
    addTearDown(t.view.reset);
    addTearDown(caderno.limpar);
    for (final cheio in [false, true]) {
      caderno.limpar();
      if (cheio) {
        for (var n = 0; n < 8; n++) {
          final m = Montagem.doCodigo(n);
          final luta = Luta(minha: m.ficha, dele: rivais[0].ficha);
          while (!luta.acabou) {
            luta.avancar(1 / 60);
          }
          caderno.anotar(m, luta);
        }
      }
      for (final tamanho in const [Size(360, 640), Size(1280, 720)]) {
        t.view
          ..physicalSize = tamanho
          ..devicePixelRatio = 1;
        for (final sair in <Future<void> Function()>[
          () => t.tap(find.text('FECHAR')),
          () => t.sendKeyEvent(LogicalKeyboardKey.escape),
        ]) {
          await t.pumpWidget(
            MaterialApp(
              home: Builder(
                builder: (c) => Botao('Abrir', aoTocar: () => abrirCaderno(c)),
              ),
            ),
          );
          await t.tap(find.text('ABRIR'));
          await t.pumpAndSettle();
          expect(find.text('Caderno do perito'), findsOneWidget);
          await sair();
          await t.pumpAndSettle();
          expect(find.text('Caderno do perito'), findsNothing);
        }
      }
    }
  });
}
