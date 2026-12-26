import 'luta.dart' show Ficha;

// As peças da oficina. Cada tipo tem duas opções, e cada opção tem um ganho
// e um custo. É daqui que saem os números que o seu robô leva para a luta.

enum Grupo { motor, bateria, blindagem, bracos, sensores }

class Peca {
  final String nome;
  final String funcao;
  final String ganho;
  final String custo;

  // O que a peça coloca na ficha do robô.
  final double forca;
  final double calorPorSoco;
  final double resfria;
  final double gastoPorSoco;
  final double carga;
  final double blindagem;
  final double pausa;
  final int sequencia;
  final bool quebraGuarda;
  final bool martelo;
  final int desviaACada; // só os sensores usam

  // De qual rival esta peça foi tirada. Sem isto, ela já é sua.
  final int? premioDe;

  const Peca(
    this.nome,
    this.funcao, {
    required this.ganho,
    required this.custo,
    this.forca = 0,
    this.calorPorSoco = 0,
    this.resfria = 0,
    this.gastoPorSoco = 0,
    this.carga = 0,
    this.blindagem = 0,
    this.pausa = 0,
    this.sequencia = 0,
    this.quebraGuarda = false,
    this.martelo = false,
    this.desviaACada = 3,
    this.premioDe,
  });
}

const catalogo = {
  Grupo.motor: [
    Peca(
      'Motor Forte',
      'Transforma a carga da bateria em força para os braços.',
      ganho: 'Soco mais forte',
      custo: 'Esquenta muito',
      forca: 8,
      calorPorSoco: 0.22,
      gastoPorSoco: 3,
    ),
    Peca(
      'Motor Econômico',
      'Trabalha com calma, sem forçar.',
      ganho: 'Esquenta pouco e gasta menos',
      custo: 'Soco mais fraco',
      forca: 5.5,
      calorPorSoco: 0.12,
      gastoPorSoco: 2,
    ),
  ],
  Grupo.bateria: [
    Peca(
      'Bateria Grande',
      'Guarda a energia de tudo. Sem ela, o robô para.',
      ganho: 'Dura a luta inteira',
      custo: 'Pesa e deixa o robô mais lento',
      carga: 100,
      pausa: 0.6,
    ),
    Peca(
      'Bateria Pequena',
      'Leve, mas com pouca reserva.',
      ganho: 'Robô mais ágil',
      custo: 'Acaba cedo',
      carga: 45,
      pausa: 0.4,
    ),
  ],
  Grupo.blindagem: [
    Peca(
      'Blindagem Fechada',
      'Segura as pancadas antes que cheguem ao motor.',
      ganho: 'Protege mais',
      custo: 'Não deixa o ar passar',
      blindagem: 60,
      resfria: 0.06,
    ),
    Peca(
      'Blindagem Aberta',
      'Placas menores, com espaço para o ar passar.',
      ganho: 'Refresca o motor',
      custo: 'Protege menos',
      blindagem: 52,
      resfria: 0.14,
    ),
  ],
  Grupo.bracos: [
    Peca(
      'Braço Punho',
      'Leva a força do motor até o rival.',
      ganho: 'Rápido: emenda dois golpes seguidos',
      custo: 'Bate mais fraco',
      sequencia: 1,
    ),
    Peca(
      'Braço Martelo',
      'Um punho enorme, difícil de levantar.',
      ganho: 'Cada golpe dói mais, e um deles é especial',
      custo: 'Demora entre um golpe e outro',
      forca: 7,
      pausa: 0.9,
      calorPorSoco: 0.06,
      martelo: true,
    ),
    Peca(
      'Braço da Bigorna',
      'Você o desparafusou dela. Ainda está quente.',
      ganho: 'Nenhum bloqueio segura',
      custo: 'Lento, e esquenta mais que o Martelo',
      forca: 8,
      pausa: 1.0,
      calorPorSoco: 0.09,
      quebraGuarda: true,
      martelo: true,
      premioDe: 0,
    ),
  ],
  Grupo.sensores: [
    Peca(
      'Visor e Radar',
      'Percebem o golpe do rival e avisam a hora de desviar.',
      ganho: 'Reage antes',
      custo: 'Fica exposto na cabeça',
    ),
    Peca(
      'Olho da Vela',
      'Enxerga o soco antes de ele sair.',
      ganho: 'Desvia muito mais',
      custo: 'Bebe carga da bateria',
      desviaACada: 2,
      gastoPorSoco: 1.5,
      premioDe: 1,
    ),
  ],
};

// A montagem que está na oficina agora.
Montagem montagemAtual = const Montagem();

// Quais peças o robô está usando: 0 é a primeira opção, 1 é a segunda...
class Montagem {
  final Map<Grupo, int> escolhas;
  const Montagem([this.escolhas = const {}]);

  int opcao(Grupo grupo) => escolhas[grupo] ?? 0;
  Peca peca(Grupo grupo) => catalogo[grupo]![opcao(grupo)];

  // As opções que não estão em uso. As de prêmio só entram depois de ganhas.
  List<int> alternativas(Grupo grupo, Set<int> vencidos) => [
    for (final (i, peca) in catalogo[grupo]!.indexed)
      if (i != opcao(grupo) &&
          (peca.premioDe == null || vencidos.contains(peca.premioDe)))
        i,
  ];

  // Um número só para cada montagem. É o que fica salvo. Cada grupo usa dois
  // bits, separados para que os casos salvos antes dos prêmios ainda valham.
  static const _salto = 5;
  int get codigo => Grupo.values.fold(0, (soma, g) {
    final o = opcao(g);
    return soma + ((o & 1) << g.index) + ((o >> 1) << (g.index + _salto));
  });

  factory Montagem.doCodigo(int codigo) => Montagem({
    for (final g in Grupo.values)
      g: ((codigo >> g.index & 1) | (codigo >> (g.index + _salto) & 1) << 1)
          .clamp(0, catalogo[g]!.length - 1),
  });

  // Diz se as duas usam exatamente as mesmas peças.
  bool igual(Montagem outra) =>
      Grupo.values.every((g) => opcao(g) == outra.opcao(g));

  // Devolve uma montagem nova com essa peça trocada. Sem dizer qual, alterna
  // entre as duas primeiras.
  Montagem trocar(Grupo grupo, [int? nova]) =>
      Montagem({...escolhas, grupo: nova ?? 1 - opcao(grupo)});

  // Soma o que cada peça oferece.
  Ficha get ficha {
    double soma(double Function(Peca) valor) =>
        Grupo.values.fold(0, (total, g) => total + valor(peca(g)));
    return Ficha(
      nome: 'Seu robô',
      forca: soma((p) => p.forca),
      calorPorSoco: soma((p) => p.calorPorSoco),
      resfria: soma((p) => p.resfria),
      gastoPorSoco: soma((p) => p.gastoPorSoco),
      carga: soma((p) => p.carga),
      blindagem: soma((p) => p.blindagem),
      nucleo: 45,
      pausa: soma((p) => p.pausa),
      desviaACada: peca(Grupo.sensores).desviaACada,
      sequencia: peca(Grupo.bracos).sequencia,
      quebraGuarda: peca(Grupo.bracos).quebraGuarda,
      martelo: peca(Grupo.bracos).martelo,
    );
  }
}
