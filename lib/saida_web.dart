import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' hide Float32List;

import 'sintese.dart' show criarEco;

// Toca os sons usando o áudio que já existe no navegador.
class Saida {
  final _audio = AudioContext();
  late final GainNode _geral = _audio.createGain();
  late final ConvolverNode _eco = _audio.createConvolver();
  final Map<String, AudioBuffer> _sons = {};

  // O que está tocando sem parar em cada canal: ambiente e música.
  final Map<String, (List<AudioBufferSourceNode>, GainNode)> _canais = {};

  Saida() {
    // Ao reiniciar o jogo pelo VS Code, o som antigo continuaria tocando.
    final antigo = globalContext['peritoAudio'];
    if (antigo != null) (antigo as AudioContext).close();
    globalContext['peritoAudio'] = _audio;

    // O compressor segura o volume quando vários sons tocam juntos.
    final compressor = _audio.createDynamicsCompressor();
    _geral.connect(compressor);
    compressor.connect(_audio.destination);

    // Um eco diferente em cada ouvido faz o lugar parecer grande.
    final sala = criarEco(1, _audio.sampleRate);
    _eco.buffer = _audio.createBuffer(2, sala.length, _audio.sampleRate)
      ..copyToChannel(sala.toJS, 0)
      ..copyToChannel(criarEco(2, _audio.sampleRate).toJS, 1);
    _eco.connect(_geral);
  }

  // O navegador só libera som depois de um clique ou tecla.
  void acordar() => _audio.resume();

  void pausar(bool sim) => sim ? _audio.suspend() : _audio.resume();

  void volumeGeral(double volume) =>
      _geral.gain.setTargetAtTime(volume, _audio.currentTime, 0.05);

  void carregar(String nome, Float32List dados, int taxa) {
    _sons[nome] = _audio.createBuffer(1, dados.length, taxa)
      ..copyToChannel(dados.toJS, 0);
  }

  void tocar(
    String nome, {
    double volume = 1,
    double lado = 0,
    double velocidade = 1,
    double atraso = 0,
    double eco = 0,
  }) {
    final som = _sons[nome];
    if (som == null || _audio.state != 'running') return;
    final fonte = _audio.createBufferSource()
      ..buffer = som
      ..playbackRate.value = velocidade;
    final ganho = _audio.createGain()..gain.value = volume;
    final direcao = _audio.createStereoPanner()..pan.value = lado;
    fonte.connect(ganho);
    ganho.connect(direcao);
    if (eco > 0) {
      // Quanto mais eco e menos som direto, mais longe parece.
      final direto = _audio.createGain()..gain.value = 1 - eco;
      final longe = _audio.createGain()..gain.value = eco;
      direcao.connect(direto);
      direto.connect(_geral);
      direcao.connect(longe);
      longe.connect(_eco);
    } else {
      direcao.connect(_geral);
    }
    fonte.start(_audio.currentTime + atraso);
  }

  // Troca o som de fundo de um canal: um some enquanto o outro aparece.
  // Sem nome, o canal só fica em silêncio.
  // largo: toca nos dois ouvidos em pontos diferentes, e o som te cerca.
  void fundo(
    String canal,
    String? nome,
    double volume, {
    bool largo = false,
    double espera = 0,
    double velocidade = 1,
  }) {
    final agora = _audio.currentTime;
    if (_canais.remove(canal) case (final fontes, final ganho)) {
      ganho.gain
        ..cancelScheduledValues(agora)
        ..setTargetAtTime(0, agora, 0.25);
      for (final fonte in fontes) {
        fonte.stop(agora + 1.5);
      }
    }
    final som = _sons[nome];
    if (som == null) return;

    final ganho = _audio.createGain()..gain.value = 0;
    ganho.gain.setTargetAtTime(volume, agora + espera, 1.6);
    ganho.connect(_geral);
    final fontes = <AudioBufferSourceNode>[];
    for (final lado in largo ? const [-0.8, 0.8] : const [0.0]) {
      final direcao = _audio.createStereoPanner()..pan.value = lado;
      direcao.connect(ganho);
      fontes.add(
        _audio.createBufferSource()
          ..buffer = som
          ..loop = true
          ..playbackRate.value = velocidade
          ..connect(direcao)
          ..start(agora + espera, lado > 0 ? som.duration * 0.43 : 0),
      );
    }
    _canais[canal] = (fontes, ganho);
  }
}
