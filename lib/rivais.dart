import 'luta.dart' show Ficha;
import 'pecas.dart';

// Os rivais, na ordem em que aparecem. Cada um te vence por um motivo
// diferente, então a montagem que derrota um não serve para o próximo.

class Rival {
  final Ficha ficha;
  final String chegada; // o que se diz quando ele entra
  final Montagem corpo; // só a aparência
  final int cor;
  final int corVisor;
  final double punho;
  final double altura;
  final double largura;

  const Rival({
    required this.ficha,
    required this.chegada,
    this.corpo = const Montagem(),
    required this.cor,
    required this.corVisor,
    required this.punho,
    required this.altura,
    required this.largura,
  });

  String get nome => ficha.nome;
}

const rivais = [
  // Lenta e pesada: bate pouco, mas cada golpe dói.
  Rival(
    chegada: 'Dizem que ela nunca deu um passo para trás.',
    cor: 0xFF7E2A26,
    corVisor: 0xFFFF4A2A,
    punho: 1.4,
    altura: 1.1,
    largura: 1.1,
    ficha: Ficha(
      nome: 'Bigorna',
      forca: 11,
      calorPorSoco: 0.12,
      resfria: 0.07,
      gastoPorSoco: 4,
      blindagem: 100,
      nucleo: 65,
      pausa: 1.3,
      desviaACada: 6,
      bloqueiaApos: 3,
      martelo: true,
    ),
  ),
  // Leve e rápida: some da frente do soco e responde em sequência.
  Rival(
    chegada: 'Ninguém conseguiu acertar nela duas vezes seguidas.',
    corpo: Montagem({Grupo.motor: 1, Grupo.bateria: 1, Grupo.blindagem: 1}),
    cor: 0xFFD8CDB4,
    corVisor: 0xFFFFD45E,
    punho: 0.85,
    altura: 1.04,
    largura: 0.86,
    ficha: Ficha(
      nome: 'Vela',
      forca: 9,
      calorPorSoco: 0.06,
      resfria: 0.12,
      gastoPorSoco: 1.5,
      blindagem: 40,
      nucleo: 40,
      pausa: 1.1,
      desviaACada: 2,
      sequencia: 2,
      bloqueiaApos: 1,
    ),
  ),
];

// O rival que você está enfrentando agora: a posição dele na lista.
int rivalAtual = 0;
