import 'dart:typed_data';

// Onde ainda não há áudio (testes e celular), o jogo roda em silêncio.
class Saida {
  void acordar() {}
  void pausar(bool sim) {}
  void volumeGeral(double volume) {}
  void carregar(String nome, Float32List dados, int taxa) {}
  void tocar(
    String nome, {
    double volume = 1,
    double lado = 0,
    double velocidade = 1,
    double atraso = 0,
    double eco = 0,
  }) {}
  void fundo(
    String canal,
    String? nome,
    double volume, {
    bool largo = false,
    double espera = 0,
    double velocidade = 1,
  }) {}
}
