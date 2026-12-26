import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perito/pergunta.dart';

void main() {
  // Abre a pergunta e devolve um jeito de ler a resposta.
  Future<bool? Function()> abrir(
    WidgetTester t,
    Size tela, {
    bool obrigatoria = false,
  }) async {
    t.view
      ..physicalSize = tela
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    bool? resposta;
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => resposta = await perguntar(
              context,
              titulo: 'Começar um novo caso?',
              texto: 'O caderno, as peças ganhas e a história serão apagados.',
              sim: 'APAGAR E COMEÇAR',
              obrigatoria: obrigatoria,
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    return () => resposta;
  }

  testWidgets('Enter sem querer, Esc e tocar fora não apagam nada', (t) async {
    for (final sair in <Future<void> Function()>[
      () => t.sendKeyEvent(LogicalKeyboardKey.enter),
      () => t.sendKeyEvent(LogicalKeyboardKey.escape),
      () => t.tapAt(const Offset(5, 5)),
      () => t.tap(find.text('CANCELAR')),
    ]) {
      final resposta = await abrir(t, const Size(1280, 720));
      await sair();
      await t.pumpAndSettle();
      expect(resposta(), false);
    }
  });

  testWidgets('escolher apagar responde sim, no teclado e no toque', (t) async {
    var resposta = await abrir(t, const Size(1280, 720));
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(resposta(), true);

    resposta = await abrir(t, const Size(360, 740));
    await t.tap(find.text('APAGAR E COMEÇAR'));
    await t.pumpAndSettle();
    expect(resposta(), true);
  });

  testWidgets('a escolha final não se decide sem querer', (t) async {
    final resposta = await abrir(t, const Size(1280, 720), obrigatoria: true);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.tapAt(const Offset(5, 5));
    await t.binding.handlePopRoute(); // o "voltar" do celular
    await t.pumpAndSettle();
    expect(resposta(), null);
    expect(find.text('APAGAR E COMEÇAR'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(resposta(), true);
  });
}
