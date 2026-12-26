import 'package:material_ui/material_ui.dart';

import 'luta.dart';
import 'estilo.dart';
import 'historia.dart';
import 'intro.dart' show Moldura;
import 'pecas.dart';
import 'progresso.dart' show finaisVistos;
import 'rivais.dart';
import 'robo.dart' show corEnergia;

// O caderno do perito: anota cada montagem que você testou e o resultado.
// Ele só guarda o que aconteceu. Quem tira a conclusão é você.

// ---------------------------------------------------------------------------
// 1. AS ANOTAÇÕES
// ---------------------------------------------------------------------------
class Anotacao {
  final int numero;
  final int rival; // a posição dele na lista de rivais
  final Montagem montagem;
  final List<String> trocas; // o que mudou desde a luta anterior
  final bool venceu;
  final int segundos;
  final int travou;
  final int nucleoRival; // quanto sobrou do rival, em %
  final String causa;

  const Anotacao({
    required this.numero,
    required this.rival,
    required this.montagem,
    required this.trocas,
    required this.venceu,
    required this.segundos,
    required this.travou,
    required this.nucleoRival,
    required this.causa,
  });
}

class Caderno {
  final List<Anotacao> anotacoes = [];
  final List<(int, int)> lutas = []; // rival e montagem, na ordem
  Montagem? _anterior;

  // Quais rivais você já venceu. É isto que libera as peças de prêmio.
  Set<int> get vencidos => {
    for (final a in anotacoes)
      if (a.venceu) a.rival,
  };

  // Procura se essa montagem já lutou contra esse rival.
  Anotacao? jaTestou(Montagem montagem, int rival) {
    for (final a in anotacoes) {
      if (a.rival == rival && a.montagem.igual(montagem)) return a;
    }
    return null;
  }

  // Chamado no fim de cada luta. Como não existe sorte, repetir a mesma
  // montagem dá o mesmo resultado, então ela só é anotada uma vez.
  void anotar(Montagem montagem, Luta luta, [int rival = 0]) {
    final antes = _anterior;
    _anterior = montagem;
    final chave = (rival, montagem.codigo);
    if (lutas.isEmpty || lutas.last != chave) lutas.add(chave);
    if (jaTestou(montagem, rival) != null) return;
    anotacoes.add(
      Anotacao(
        numero: anotacoes.length + 1,
        rival: rival,
        montagem: montagem,
        trocas: [
          if (antes != null)
            for (final g in Grupo.values)
              if (antes.opcao(g) != montagem.opcao(g))
                '${antes.peca(g).nome} → ${montagem.peca(g).nome}',
        ],
        venceu: luta.vencedor == luta.eu,
        segundos: luta.tempo.round(),
        travou: luta.eu.vezesQueTravou,
        nucleoRival: (luta.rival.nucleo / luta.rival.ficha.nucleo * 100)
            .round(),
        causa: luta.causa,
      ),
    );
  }

  void limpar() {
    anotacoes.clear();
    lutas.clear();
    _anterior = null;
  }

  // Recria o caderno lutando tudo de novo, sem mostrar. É bem rápido.
  void refazer(List<(int, int)> codigos) {
    limpar();
    for (final (rival, codigo) in codigos) {
      if (rival >= rivais.length) continue;
      final montagem = Montagem.doCodigo(codigo);
      final luta = Luta(minha: montagem.ficha, dele: rivais[rival].ficha);
      while (jaTestou(montagem, rival) == null && !luta.acabou) {
        luta.avancar(Luta.passo);
      }
      anotar(montagem, luta, rival);
    }
  }
}

// O caderno que está em uso. O progresso.dart guarda e traz de volta.
final caderno = Caderno();

// ---------------------------------------------------------------------------
// 2. A TELA
// ---------------------------------------------------------------------------
Future<void> abrirCaderno(BuildContext context) => showGeneralDialog(
  context: context,
  barrierDismissible: true, // Esc e tocar fora fecham
  barrierLabel: 'Fechar o caderno',
  barrierColor: const Color(0xD9020406),
  transitionDuration: const Duration(milliseconds: 450),
  transitionBuilder: (_, _, _, filho) => filho,
  pageBuilder: (context, animacao, _) {
    final tela = MediaQuery.sizeOf(context);
    final emPe = tela.width < tela.height;
    return SafeArea(
      child: Center(
        child: Padding(
          // O rosto da moldura passa um pouco para cima dela.
          padding: const EdgeInsets.fromLTRB(4, 40, 4, 16),
          child: Material(
            type: MaterialType.transparency,
            child: ListenableBuilder(
              listenable: animacao,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: emPe ? 20 : 76,
                    vertical: 34,
                  ),
                  child: const _Paginas(),
                ),
              ),
              builder: (_, filho) {
                final abre = Curves.easeOutCubic.transform(animacao.value);
                return Opacity(
                  opacity: abre,
                  child: CustomPaint(painter: Moldura(abre), child: filho),
                );
              },
            ),
          ),
        ),
      ),
    );
  },
);

class _Paginas extends StatelessWidget {
  const _Paginas();

  @override
  Widget build(BuildContext context) {
    // A mais nova fica em cima.
    final lista = caderno.anotacoes.reversed.toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Titulo('Caderno do perito', tamanho: 26),
        const SizedBox(height: 14),
        if (lista.isEmpty)
          const Text(
            'Nenhuma luta ainda. Vá para a arena e volte aqui depois.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70),
          )
        else
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.only(right: 12),
              children: [
                for (final f in fragmentos(caderno)) CartaoFragmento(f),
                if (finaisVistos != 0) const CartaoFragmento(paginaArrancada),
                for (final a in lista) ...[
                  const Divider(height: 26),
                  _pagina(a),
                ],
              ],
            ),
          ),
        const SizedBox(height: 18),
        Botao('Fechar', aoTocar: () => Navigator.of(context).pop()),
      ],
    );
  }

  Widget _pagina(Anotacao a) {
    const apagado = TextStyle(color: Colors.white70);
    final travou = a.travou == 1 ? '1 vez' : '${a.travou} vezes';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              a.venceu ? Icons.check_circle : Icons.cancel,
              size: 18,
              color: a.venceu
                  ? const Color(0xFF5CFF9D)
                  : const Color(0xFFFF8A6A),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Luta ${a.numero}, ${rivais[a.rival].nome}: '
                '${a.venceu ? 'venceu' : 'perdeu'} em ${a.segundos} s',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (a.trocas.isEmpty)
          const Text('Primeira montagem')
        else
          for (final troca in a.trocas)
            Text('Trocou: $troca', style: const TextStyle(color: corEnergia)),
        const SizedBox(height: 4),
        Text(a.travou == 0 ? 'O motor não travou.' : 'O motor travou $travou.'),
        if (!a.venceu) ...[
          Text(
            '${rivais[a.rival].nome} terminou com ${a.nucleoRival}% do núcleo.',
          ),
          if (a.travou == 0) Text(a.causa),
        ],
        const SizedBox(height: 4),
        Text(
          [
            for (final g in Grupo.values)
              if (g != Grupo.sensores || a.montagem.opcao(g) > 0)
                a.montagem.peca(g).nome,
          ].join('  •  '),
          style: apagado,
        ),
      ],
    );
  }
}
