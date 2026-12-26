import 'package:shared_preferences/shared_preferences.dart';

import 'caderno.dart';
import 'pecas.dart';
import 'rivais.dart';

// Guarda o progresso no navegador (ou no celular), para continuar depois.
//
// Só três dados são guardados: a montagem, o rival atual e quais lutas já
// aconteceram ("1:4" = montagem 4 contra o rival 1).
// Como não existe sorte, dá para refazer as lutas e recriar o caderno inteiro.

const _chaveMontagem = 'montagem';
const _chaveLutas = 'lutas';
const _chaveRival = 'rival';
const _chaveFilme = 'filmeVisto';
const _chaveFinais = 'finais';

// O filme de abertura passa sozinho só na primeira vez.
bool filmeVisto = false;

// Quais finais você já viu. Os dois juntos somam 3.
const finalContar = 1;
const finalEsquecer = 2;
int finaisVistos = 0;

// Em que ponto da história você está. O menu muda conforme isto.
enum Momento { inicio, investigando, venceu }

Momento get momentoAtual {
  final contraEle = caderno.anotacoes.where((a) => a.rival == rivalAtual);
  if (contraEle.any((a) => a.venceu)) return Momento.venceu;
  // Acabou de vencer o anterior e ainda não conhece o novo.
  if (rivalAtual > 0 && contraEle.isEmpty) return Momento.venceu;
  if (caderno.anotacoes.isEmpty && montagemAtual.igual(const Montagem())) {
    return Momento.inicio;
  }
  return Momento.investigando;
}

Future<void> carregarProgresso() async {
  try {
    final memoria = await SharedPreferences.getInstance();
    filmeVisto = memoria.getBool(_chaveFilme) ?? false;
    finaisVistos = (memoria.getInt(_chaveFinais) ?? 0) & 3;
    montagemAtual = Montagem.doCodigo(memoria.getInt(_chaveMontagem) ?? 0);
    caderno.refazer([
      for (final texto in memoria.getStringList(_chaveLutas) ?? <String>[])
        _lerLuta(texto),
    ]);
    rivalAtual = (memoria.getInt(_chaveRival) ?? 0).clamp(0, rivais.length - 1);
  } catch (_) {
    // Se a memória falhar, o jogo começa do zero em vez de travar.
  }
}

// Casos salvos antes da Vela guardavam só a montagem: eram contra a Bigorna.
(int, int) _lerLuta(String texto) {
  final partes = [for (final p in texto.split(':')) int.tryParse(p) ?? 0];
  return partes.length < 2 ? (0, partes.first) : (partes[0], partes[1]);
}

Future<void> salvarProgresso() async {
  try {
    final memoria = await SharedPreferences.getInstance();
    await memoria.setInt(_chaveMontagem, montagemAtual.codigo);
    await memoria.setStringList(_chaveLutas, [
      for (final (rival, codigo) in caderno.lutas) '$rival:$codigo',
    ]);
    await memoria.setInt(_chaveRival, rivalAtual);
    await memoria.setBool(_chaveFilme, filmeVisto);
    await memoria.setInt(_chaveFinais, finaisVistos);
  } catch (_) {
    // Sem memória, dá para jogar do mesmo jeito. Só não fica guardado.
  }
}

// Volta às peças originais e apaga o caderno.
Future<void> novoCaso() {
  montagemAtual = const Montagem();
  rivalAtual = 0;
  finaisVistos = 0;
  caderno.limpar();
  return salvarProgresso();
}
