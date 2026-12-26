import 'package:material_ui/material_ui.dart';

import 'caderno.dart';

// A história do ferro-velho, em pedaços. O jogo nunca explica tudo: cada
// fragmento conta uma coisa e deixa outra no ar.

class Fragmento {
  final String titulo;
  final String texto;
  const Fragmento(this.titulo, this.texto);
}

// Quais pedaços você já encontrou. Sai do caderno, então não precisa salvar.
List<Fragmento> fragmentos(Caderno caderno) {
  final notas = caderno.anotacoes;
  final vencidos = caderno.vencidos;
  return [
    if (notas.isNotEmpty)
      const Fragmento(
        'O número na nuca',
        'Seu robô tem um 08 riscado à mão. Alguém tentou apagar.',
      ),
    if (vencidos.contains(0))
      const Fragmento(
        'Dentro do braço',
        'No braço da Bigorna, a mesma letra: 07. '
            'Quem montou ela também montou o seu.',
      ),
    if (notas.any((a) => a.rival == 1))
      const Fragmento(
        'O que a Vela protege',
        'Ela nunca olha para os punhos do seu robô. '
            'Olha para o núcleo, como se conhecesse aquela luz.',
      ),
    if (vencidos.contains(1))
      const Fragmento(
        'Um bilhete dobrado',
        'Atrás do visor da Vela: "Eu sou o 09. '
            'Se o 08 acordar, não deixem ele lembrar."',
      ),
  ];
}

// Só entra no caderno depois de um dos finais.
const paginaArrancada = Fragmento(
  'A página arrancada',
  '"07, 08, 09. Os três são meus. Hoje eu fecho a blindagem." '
      'A letra é sua.',
);

// O pedaço de papel que aparece no fim da luta e no caderno.
class CartaoFragmento extends StatelessWidget {
  final Fragmento fragmento;
  const CartaoFragmento(this.fragmento, {super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
    decoration: const BoxDecoration(
      color: Color(0x1FB9D4EA),
      border: Border(left: BorderSide(color: Color(0xFFB9D4EA), width: 2)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          fragmento.titulo,
          style: const TextStyle(color: Color(0xFFB9D4EA), fontSize: 13),
        ),
        const SizedBox(height: 4),
        Text(
          fragmento.texto,
          style: const TextStyle(fontStyle: FontStyle.italic),
        ),
      ],
    ),
  );
}
