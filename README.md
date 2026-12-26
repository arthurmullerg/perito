# O Perito

> Todo mundo viu ele cair. Ninguém viu por quê.

Um jogo de luta de robôs em que você **não luta**. Você monta o robô, assiste e,
quando ele cai, investiga: volta no tempo, examina as peças e decide qual delas
causou a derrota. Aí troca uma peça e luta de novo.

**[Jogar agora no navegador](https://perito-eight.vercel.app)**

![O robô caído no ferro-velho](docs/menu.jpg)

## Como se joga

1. **Assista à luta.** O robô decide cada golpe sozinho, pela situação.
2. **Abra a autópsia.** Uma linha do tempo mostra o calor e o núcleo a cada
   instante. O que quebrou nem sempre é o que causou a derrota.
3. **Acuse uma peça.** Troque e volte para a arena.

O jogo dá pistas, nunca a resposta. E cada rival vence por um motivo diferente:
a montagem que derrota um pode não servir para o próximo.

| A luta | A mesa de autópsia |
|---|---|
| ![Um robô acerta um golpe de cima para baixo](docs/luta.jpg) | ![O robô na mesa e a linha do tempo da luta](docs/autopsia.jpg) |

![A oficina, com o cartão de uma peça](docs/oficina.jpg)

## O que tem por dentro

- **Luta sem sorteio.** As mesmas peças dão sempre a mesma luta. Sem isso, a
  investigação não faria sentido. A simulação anda em passos fixos de 1/60 de
  segundo, então um aparelho lento e um rápido chegam ao mesmo resultado.
- **Regras separadas do desenho.** `lib/luta.dart` não sabe que existe uma tela.
  Por isso os testes rodam lutas inteiras, sem desenhar nada.
- **Mistérios conferidos por teste.** Os testes lutam com as 16 montagens
  iniciais e avisam se uma mudança nas regras deixar um caso fácil demais ou impossível.
- **Nenhum modelo 3D e nenhum arquivo de som.** Robôs, arena e plateia são
  montados em código, e cada som é calculado quando o jogo abre.
- **Plateia leve.** Os cerca de 50 robôs que assistem são cópias desenhadas em
  grupo, para a luta continuar fluida.

| Arquivo | O que faz |
|---|---|
| `lib/luta.dart` | as regras da luta |
| `lib/pecas.dart`, `lib/rivais.dart` | as peças e os adversários |
| `lib/arena.dart`, `lib/robo3d.dart` | a luta e os robôs em 3D |
| `lib/autopsia.dart` | a investigação |
| `lib/desfecho.dart`, `lib/roteiro.dart` | o final e os textos dos filmes |
| `lib/sintese.dart` | os sons |
| `lib/estilo.dart` | botões, painéis e títulos |

## Como rodar

Precisa do [Flutter](https://docs.flutter.dev/get-started/install) e de um
navegador com WebGL 2.

```
flutter pub get
flutter run -d chrome
flutter test
```

## Como foi feito

É o meu primeiro projeto com Flutter, feito com a ajuda de uma IA, o Claude. A
ideia, as decisões e os testes jogando são meus. A maior parte do código foi
escrita pela IA, com as minhas orientações.

Feito com [Flutter](https://flutter.dev) e
[flutter_scene](https://pub.dev/packages/flutter_scene). A letra do título é a
Cinzel, sob a licença SIL Open Font ([texto](fonts/OFL.txt)).
