import 'dart:math' as math;

import 'sintese.dart' show Ambiente, Efeito;

// O ROTEIRO DO FILME DE ABERTURA
//
// Cada tomada é um pedaço do filme: onde acontece, o que se lê e o que se
// ouve. Para mudar a história, mude só os textos daqui.

enum Lugar { arena, sucata, oficina }

enum Cena {
  plateia,
  lenda,
  duelo,
  travou,
  queda,
  sucata,
  brasa,
  lanterna,
  acorda,
  marcas,
  montagem,
  volta,
  titulo,
}

// Um som na hora certa: "quando" são os segundos desde o começo da tomada.
typedef Deixa = ({
  double quando,
  Efeito efeito,
  double volume,
  double lado,
  double eco,
});

Deixa _som(
  double quando,
  Efeito efeito,
  double volume, {
  double lado = 0,
  double eco = 0,
}) => (quando: quando, efeito: efeito, volume: volume, lado: lado, eco: eco);

const letrasPorSegundo = 26.0;

class Tomada {
  final Cena cena;
  final Lugar lugar;
  final String fala;
  final double entra; // quando o texto começa
  final double minimo; // duração mínima, para a cena caber inteira
  final bool musica;
  final List<Deixa> sons;

  const Tomada(
    this.cena,
    this.lugar,
    this.fala, {
    this.entra = 0.9,
    this.minimo = 0,
    this.musica = true,
    this.sons = const [],
  });

  // Quando a última letra aparece.
  double get escrita => entra + fala.length / letrasPorSegundo;

  // Tempo para escrever e mais um tempo para ler com calma.
  double get dura => math.max(minimo, escrita + 2.4);
}

final roteiro = [
  Tomada(
    Cena.plateia,
    Lugar.arena,
    'Nesta cidade, a noite pertence aos robôs.\n'
    'E todos vêm ver qual deles vai cair.',
    minimo: 7,
    sons: [_som(0.6, Efeito.sino, 0.16, eco: 0.9)],
  ),
  Tomada(
    Cena.lenda,
    Lugar.arena,
    'Entre eles, havia um que nunca caía.',
    minimo: 5.5,
    sons: [_som(0.5, Efeito.motor, 0.12, eco: 0.3)],
  ),
  Tomada(
    Cena.duelo,
    Lugar.arena,
    'Golpe após golpe, ele continuava de pé.',
    entra: 1.2,
    minimo: 6,
  ),
  Tomada(
    Cena.travou,
    Lugar.arena,
    'Até a noite em que o próprio corpo o traiu.',
    minimo: 5.5,
    musica: false,
    sons: [
      _som(0.3, Efeito.coracao, 0.5),
      _som(1.7, Efeito.coracao, 0.6),
      _som(2.8, Efeito.travou, 0.45),
    ],
  ),
  Tomada(
    Cena.queda,
    Lugar.arena,
    'Todo mundo viu ele cair.\nNinguém viu por quê.',
    entra: 3.6,
    minimo: 9,
    musica: false,
    sons: [
      _som(0.9, Efeito.gancho, 0.8, lado: -0.2),
      _som(1.7, Efeito.placa, 0.4, lado: -0.5),
      _som(2.1, Efeito.queda, 0.7, lado: -0.2),
    ],
  ),
  Tomada(
    Cena.sucata,
    Lugar.sucata,
    'Jogaram o que sobrou no escuro.\nE a cidade esqueceu o nome dele.',
    minimo: 7.5,
    musica: false,
    sons: [
      _som(1.2, Efeito.trovao, 0.12, eco: 0.6),
      _som(4.5, Efeito.rangido, 0.07, lado: -0.6, eco: 0.8),
    ],
  ),
  Tomada(
    Cena.brasa,
    Lugar.sucata,
    'Mas uma brasa se recusou a apagar.',
    minimo: 5.5,
    sons: [
      _som(0.6, Efeito.coracao, 0.4),
      _som(2.4, Efeito.coracao, 0.45),
      _som(4.2, Efeito.coracao, 0.5),
    ],
  ),
  Tomada(
    Cena.lanterna,
    Lugar.sucata,
    'Então você chegou.\n'
    'Você não luta. Você escuta o que o metal esconde.',
    minimo: 7,
    sons: [
      _som(0.4, Efeito.passar, 0.25, eco: 0.2),
      _som(3.6, Efeito.corrente, 0.06, lado: 0.5, eco: 0.6),
    ],
  ),
  Tomada(
    Cena.acorda,
    Lugar.sucata,
    'Ele abriu os olhos.\nNão se lembra de nada.',
    entra: 1.8,
    minimo: 6,
    sons: [_som(0.7, Efeito.estalo, 0.14), _som(1.3, Efeito.voltou, 0.3)],
  ),
  Tomada(
    Cena.marcas,
    Lugar.oficina,
    'Cada derrota deixa uma marca.\nCada marca aponta uma peça.',
    minimo: 7,
    sons: [_som(0.8, Efeito.estalo, 0.12, lado: -0.4, eco: 0.3)],
  ),
  Tomada(
    Cena.montagem,
    Lugar.oficina,
    'Encontre a peça. Troque.\nFaça dele algo mais forte.',
    minimo: 6.5,
    sons: [
      _som(1.0, Efeito.placa, 0.16, lado: -0.3),
      _som(2.0, Efeito.placa, 0.18, lado: 0.3),
      _som(3.0, Efeito.confirmar, 0.3),
      _som(4.2, Efeito.motor, 0.25),
    ],
  ),
  Tomada(
    Cena.volta,
    Lugar.arena,
    'Porque ele vai ter que lutar de novo.',
    minimo: 6,
    sons: [_som(1.0, Efeito.sino, 0.2, eco: 0.9)],
  ),
  Tomada(
    Cena.titulo,
    Lugar.arena,
    'E, desta vez, você vai descobrir por quê.',
    minimo: 11,
    sons: [
      _som(0.8, Efeito.voltou, 0.25),
      _som(6.0, Efeito.gancho, 0.5, eco: 0.5),
    ],
  ),
];

// Em que momento da última tomada a tela apaga e o nome do jogo aparece.
const horaDoTitulo = 6.0;

// O que se ouve ao fundo em cada lugar. Na arena, nada além da música.
Ambiente? ambienteDe(Lugar lugar) => switch (lugar) {
  Lugar.arena => null,
  Lugar.sucata => Ambiente.chuva,
  Lugar.oficina => Ambiente.oficina,
};
