import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'musica.dart';
import 'saida_muda.dart' if (dart.library.js_interop) 'saida_web.dart';
import 'sintese.dart';

export 'sintese.dart' show Ambiente, Efeito;

// O que o jogo usa para fazer barulho: som.tocar(...) e som.ambiente(...).

// Volumes, de 0 a 1. Mude à vontade.
const _volumeGeral = 0.6;
const _volumeMusica = 0.55;
const _ventoNaChuva = 0.03;
const _volumePlateia = 0.24; // 0 = plateia muda
const _volumeAmbiente = {
  Ambiente.chuva: 0.035,
  Ambiente.noite: 0.08,
  Ambiente.oficina: 0.12,
};

class Som {
  static const _chave = 'som';

  final _saida = Saida();
  final _sorteio = math.Random();
  final ligado = ValueNotifier(true);

  bool acordado = false; // vira verdade no primeiro clique
  Ambiente? _atual;
  bool _querMusica = false;
  bool _lenta = false;
  bool _primeiraVez = true;

  // O que cada canal deve tocar. Se o som ainda não ficou pronto, ele entra
  // assim que ficar.
  final Map<String, VoidCallback> _pedidos = {};
  final Map<String, String> _nomes = {};

  // Cria todos os sons aos poucos, para não travar a tela.
  Future<void> preparar() async {
    // Se a aba ficar escondida, o som para.
    AppLifecycleListener(
      onHide: () => _saida.pausar(true),
      onShow: () => _saida.pausar(!acordado),
    );
    try {
      final memoria = await SharedPreferences.getInstance();
      ligado.value = memoria.getBool(_chave) ?? true;
    } catch (_) {
      // Sem memória, começa com som.
    }
    _saida.volumeGeral(ligado.value ? _volumeGeral : 0);

    for (final a in Ambiente.values) {
      _guardar(a.name, criarAmbiente(a));
      await Future<void>.delayed(Duration.zero);
    }
    for (final e in Efeito.values) {
      _guardar(e.name, criarEfeito(e));
      await Future<void>.delayed(Duration.zero);
    }
    _guardar('musica', await criarMusica());
  }

  void _guardar(String nome, Float32List dados) {
    _saida.carregar(nome, dados, taxa);
    for (final canal in [..._nomes.keys]) {
      if (_nomes[canal] == nome) _pedidos[canal]!();
    }
  }

  void acordar() {
    acordado = true;
    _saida.acordar();
  }

  // lado: -1 sai na esquerda, 1 na direita. atraso: em segundos.
  // eco: 0 é perto, 1 é muito longe.
  void tocar(
    Efeito efeito, {
    double volume = 1,
    double lado = 0,
    double atraso = 0,
    double eco = 0,
  }) => _saida.tocar(
    efeito.name,
    volume: volume,
    lado: lado,
    atraso: atraso,
    eco: eco,
    // Cada vez sai um pouco diferente, para não parecer gravação.
    velocidade: 0.95 + _sorteio.nextDouble() * 0.1,
  );

  // Uma batida da plateia: vem dos dois lados e do fundo da fábrica.
  void baterJuntos({required double forca, required bool punho}) {
    for (final lado in const [-0.6, 0.6]) {
      tocar(
        punho ? Efeito.punhos : Efeito.pes,
        volume: _volumePlateia * forca,
        lado: lado,
        atraso: lado > 0 ? 0.018 : 0,
        eco: 0.4,
      );
    }
  }

  void _fundo(
    String canal,
    String? nome,
    double volume, {
    bool largo = false,
    double espera = 0,
    double velocidade = 1,
  }) {
    void pedir() => _saida.fundo(
      canal,
      nome,
      volume,
      largo: largo,
      espera: espera,
      velocidade: velocidade,
    );
    if (nome == null) {
      _nomes.remove(canal);
    } else {
      _nomes[canal] = nome;
    }
    _pedidos[canal] = pedir;
    pedir();
  }

  // Sem ambiente (null), fica só o silêncio e os efeitos.
  void ambiente(Ambiente? novo) {
    if (novo == _atual) return;
    _atual = novo;
    final chuva = novo == Ambiente.chuva;
    _fundo(
      'ambiente',
      novo?.name,
      _volumeAmbiente[novo] ?? 0,
      largo: chuva || novo == Ambiente.noite,
    );
    // Na chuva, o vento passa por baixo, em outro ritmo.
    _fundo(
      'vento',
      chuva ? Ambiente.noite.name : null,
      _ventoNaChuva,
      largo: true,
    );
  }

  // A música só toca no menu. Nas outras telas, ela some devagar.
  // Lenta, ela fica também mais grave: é assim que toca no final.
  void musica(bool sim, {bool lenta = false}) {
    if (sim == _querMusica && (!sim || lenta == _lenta)) return;
    _querMusica = sim;
    _lenta = lenta;
    // Ao abrir o jogo, um respiro antes de a música entrar.
    _fundo(
      'musica',
      sim ? 'musica' : null,
      _volumeMusica,
      espera: _primeiraVez ? 1.5 : 0.5,
      velocidade: lenta ? 0.8 : 1,
    );
    _primeiraVez = false;
  }

  Future<void> alternar() async {
    ligado.value = !ligado.value;
    _saida.volumeGeral(ligado.value ? _volumeGeral : 0);
    try {
      final memoria = await SharedPreferences.getInstance();
      await memoria.setBool(_chave, ligado.value);
    } catch (_) {
      // Sem memória, a escolha vale só até fechar.
    }
  }
}

final som = Som();

// O botão de ligar e desligar o som.
class BotaoSom extends StatelessWidget {
  const BotaoSom({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: som.ligado,
    builder: (_, _) => IconButton(
      tooltip: som.ligado.value ? 'Desligar o som' : 'Ligar o som',
      onPressed: som.alternar,
      color: Colors.white70,
      icon: Icon(som.ligado.value ? Icons.volume_up : Icons.volume_off),
    ),
  );
}
