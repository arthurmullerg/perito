import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

// ---------------------------------------------------------------------------
// 1. POSES: os ângulos de cada junta (em radianos)
//    Braço: 0 = para baixo, negativo = para a frente, positivo = para trás.
// ---------------------------------------------------------------------------
class Pose {
  final double tronco; // inclinação do corpo (positivo = para a frente)
  final double ombro; // braço que soca
  final double cotovelo; // dobra do braço que soca
  final double avanco; // quanto o robô anda para a frente

  // Só o robô 3D usa estes:
  final double giro; // vira os ombros (positivo = ombro direito à frente)
  final double abertura; // abre o braço direito para o lado (negativo = fora)
  final double torcao; // deita o antebraço direito, para o gancho
  final double ombroEsq;
  final double cotoveloEsq;

  const Pose({
    required this.tronco,
    required this.ombro,
    required this.cotovelo,
    required this.avanco,
    this.giro = 0,
    this.abertura = 0,
    this.torcao = 0,
    this.ombroEsq = -0.5,
    this.cotoveloEsq = -2.0,
  });

  // Mistura duas poses: t = 0 é a pose A, t = 1 é a pose B.
  static Pose misturar(Pose a, Pose b, double t) {
    return Pose(
      tronco: lerpDouble(a.tronco, b.tronco, t)!,
      ombro: lerpDouble(a.ombro, b.ombro, t)!,
      cotovelo: lerpDouble(a.cotovelo, b.cotovelo, t)!,
      avanco: lerpDouble(a.avanco, b.avanco, t)!,
      giro: lerpDouble(a.giro, b.giro, t)!,
      abertura: lerpDouble(a.abertura, b.abertura, t)!,
      torcao: lerpDouble(a.torcao, b.torcao, t)!,
      ombroEsq: lerpDouble(a.ombroEsq, b.ombroEsq, t)!,
      cotoveloEsq: lerpDouble(a.cotoveloEsq, b.cotoveloEsq, t)!,
    );
  }
}

const guarda = Pose(tronco: 0.06, ombro: -0.35, cotovelo: -1.85, avanco: 0);
const recuo = Pose(tronco: -0.14, ombro: 0.85, cotovelo: -2.0, avanco: -14);
const impacto = Pose(tronco: 0.26, ombro: -1.8, cotovelo: -0.03, avanco: 34);

// O soco inteiro. "tempo" vai de 0 (começo) até 1 (fim).
Pose poseDoSoco(double tempo) {
  if (tempo < 0.35) {
    // Recuar: devagar, avisa que o golpe vem.
    final t = Curves.easeOut.transform(tempo / 0.35);
    return Pose.misturar(guarda, recuo, t);
  }
  if (tempo < 0.47) {
    // Bater: muito rápido e acelerando.
    final t = Curves.easeIn.transform((tempo - 0.35) / 0.12);
    return Pose.misturar(recuo, impacto, t);
  }
  if (tempo < 0.60) {
    // Segurar: a pausa que dá peso ao golpe.
    return impacto;
  }
  // Voltar: devagar, com calma.
  final t = Curves.easeInOut.transform((tempo - 0.60) / 0.40);
  return Pose.misturar(impacto, guarda, t);
}

// Jab: o braço esquerdo sai direto da guarda, quase sem aviso.
const jabArmado = Pose(
  tronco: 0.02,
  ombro: -0.4,
  cotovelo: -1.95,
  avanco: -4,
  giro: 0.15,
  ombroEsq: -0.25,
  cotoveloEsq: -2.2,
);
const jabImpacto = Pose(
  tronco: 0.16,
  ombro: -0.35,
  cotovelo: -1.95,
  avanco: 30,
  giro: -0.75,
  ombroEsq: -1.7,
  cotoveloEsq: -0.05,
);
// O mesmo jab com o direito, para quando o esquerdo já caiu.
const jabDireitoArmado = Pose(
  tronco: 0.02,
  ombro: -0.1,
  cotovelo: -2.1,
  avanco: -4,
);
const jabDireitoImpacto = Pose(
  tronco: 0.16,
  ombro: -1.7,
  cotovelo: -0.05,
  avanco: 30,
);

// Gancho: abre o braço, gira o corpo e bate de lado.
const ganchoArmado = Pose(
  tronco: 0,
  ombro: -1.3,
  cotovelo: -1.3,
  avanco: -14,
  giro: -0.55,
  abertura: -1.2,
  torcao: 1.2,
);
const ganchoImpacto = Pose(
  tronco: 0.22,
  ombro: -1.55,
  cotovelo: -1.0,
  avanco: 58,
  giro: 0.03,
  abertura: -0.95,
  torcao: 1.45,
);

// Upper: afunda o corpo e sobe com o punho por baixo da guarda.
const upperArmado = Pose(
  tronco: 0.34,
  ombro: 0.4,
  cotovelo: -1.5,
  avanco: 8,
  giro: -0.3,
);
const upperImpacto = Pose(
  tronco: -0.1,
  ombro: -1.75,
  cotovelo: -0.95,
  avanco: 60,
  giro: 0.25,
);

// Martelada: ergue o punho acima da cabeça, estica o corpo e desce com tudo.
const marteladaArmada = Pose(
  tronco: -0.3,
  ombro: -3.0,
  cotovelo: -0.55,
  avanco: -8,
  giro: -0.25,
  ombroEsq: -1.0,
  cotoveloEsq: -0.7,
);
const marteladaImpacto = Pose(
  tronco: 0.42,
  ombro: -2.0,
  cotovelo: -0.5,
  avanco: 22,
  giro: 0.2,
  ombroEsq: 0.5,
  cotoveloEsq: -1.0,
);

// Um golpe qualquer: armar, bater, segurar e voltar. "tempo" vai de 0 a 1, e
// "chega" é o momento em que o punho acerta.
Pose poseDoGolpe(Pose armado, Pose batida, double tempo, double chega) {
  final arma = chega - 0.12;
  final solta = chega + 0.12;
  if (tempo < arma) {
    return Pose.misturar(
      guarda,
      armado,
      Curves.easeOut.transform(tempo / arma),
    );
  }
  if (tempo < chega) {
    return Pose.misturar(
      armado,
      batida,
      Curves.easeIn.transform((tempo - arma) / 0.12),
    );
  }
  if (tempo < solta) return batida;
  final t = ((tempo - solta) / (1 - solta)).clamp(0.0, 1.0);
  return Pose.misturar(batida, guarda, Curves.easeInOut.transform(t));
}

// ---------------------------------------------------------------------------
// 2. CORES: troque aqui para mudar o robô inteiro
// ---------------------------------------------------------------------------
const corBlindagem = Color(0xFFB9782F);
const corAco = Color(0xFF66727C);
const corAcoEscuro = Color(0xFF343C44);
const corContorno = Color(0xFF12161A);
const corEnergia = Color(0xFFFFA63D);

// ---------------------------------------------------------------------------
// 3. DESENHO
// ---------------------------------------------------------------------------
class RoboPainter extends CustomPainter {
  final Pose pose;
  final double respiracao; // de 0 a 1, o balanço de quando está parado

  RoboPainter({this.pose = guarda, this.respiracao = 0});

  @override
  void paint(Canvas canvas, Size size) {
    _cenario(canvas, size);

    canvas.save();
    canvas.translate(190 + pose.avanco, 267); // o zero vai para o quadril

    // O que está mais longe é desenhado primeiro.
    _perna(canvas, coxa: 0.30, canela: 0.45, longe: true);
    _perna(canvas, coxa: -0.50, canela: 0.15, longe: false);

    // Tudo daqui para baixo gira junto com o tronco.
    canvas.save();
    canvas.translate(0, respiracao * 3);
    canvas.rotate(pose.tronco);
    _braco(canvas, const Offset(38, -110), -0.4, -2.5, longe: true);
    _cabeca(canvas);
    _tronco(canvas);
    _braco(
      canvas,
      const Offset(-26, -108),
      pose.ombro + respiracao * 0.05,
      pose.cotovelo,
      longe: false,
    );
    canvas.restore();

    canvas.restore();
  }

  void _cenario(Canvas canvas, Size size) {
    // Luz fraca atrás do robô.
    final centro = Offset(size.width * 0.45, size.height * 0.45);
    final luz = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0xFF2B3F4A), Color(0x00101820)],
      ).createShader(Rect.fromCircle(center: centro, radius: 230));
    canvas.drawCircle(centro, 230, luz);

    // Sombra no chão.
    final sombra = Paint()
      ..color = Colors.black54
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(185 + pose.avanco, 447),
        width: 230,
        height: 22,
      ),
      sombra,
    );
  }

  void _tronco(Canvas canvas) {
    // Cintura
    _placa(canvas, const Rect.fromLTWH(-30, -34, 60, 44), corAcoEscuro, 8);

    // Peito: um caminho ligando os cantos, largo em cima e fino embaixo.
    final peito = Path()
      ..moveTo(-50, -132)
      ..lineTo(40, -138)
      ..lineTo(62, -112)
      ..lineTo(54, -48)
      ..lineTo(32, -18)
      ..lineTo(-34, -18)
      ..lineTo(-56, -64)
      ..close();
    _forma(canvas, peito, corBlindagem);

    // Emendas da blindagem
    final emenda = Paint()
      ..color = corContorno.withValues(alpha: 0.55)
      ..strokeWidth = 2;
    canvas.drawLine(const Offset(-52, -72), const Offset(6, -72), emenda);
    canvas.drawLine(const Offset(6, -72), const Offset(14, -134), emenda);

    // Arranhões, para parecer usado
    final arranhao = Paint()
      ..color = Colors.white30
      ..strokeWidth = 1.5;
    canvas.drawLine(const Offset(26, -122), const Offset(42, -104), arranhao);
    canvas.drawLine(const Offset(33, -124), const Offset(44, -112), arranhao);

    // Motor: brilho, aro e núcleo
    const motor = Offset(26, -50);
    final brilho = Paint()
      ..color = corEnergia.withValues(alpha: 0.45 + respiracao * 0.3)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
    canvas.drawCircle(motor, 22, brilho);
    canvas.drawCircle(motor, 17, Paint()..color = corContorno);
    canvas.drawCircle(motor, 12, Paint()..color = corEnergia);
    canvas.drawCircle(motor, 5, Paint()..color = Colors.white);

    for (final p in const [
      Offset(-42, -122),
      Offset(-46, -62),
      Offset(-28, -27),
    ]) {
      _parafuso(canvas, p);
    }
  }

  void _cabeca(Canvas canvas) {
    // Pescoço
    _placa(canvas, const Rect.fromLTWH(-4, -152, 24, 26), corAcoEscuro, 4);

    // Capacete
    final capacete = Path()
      ..moveTo(-20, -152)
      ..lineTo(-24, -184)
      ..lineTo(-8, -204)
      ..lineTo(24, -204)
      ..lineTo(40, -186)
      ..lineTo(38, -160)
      ..lineTo(26, -146)
      ..lineTo(-8, -146)
      ..close();
    _forma(canvas, capacete, corAco);

    // Visor brilhando
    const visor = Rect.fromLTWH(8, -185, 33, 9);
    canvas.drawRect(
      visor.inflate(3),
      Paint()
        ..color = corEnergia.withValues(alpha: 0.6)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.drawRect(visor, Paint()..color = corEnergia);

    // Grade da boca
    final grade = Paint()
      ..color = corContorno
      ..strokeWidth = 2.5;
    for (var x = 16.0; x <= 32; x += 8) {
      canvas.drawLine(Offset(x, -167), Offset(x, -154), grade);
    }
    _parafuso(canvas, const Offset(-10, -176));
  }

  void _braco(
    Canvas canvas,
    Offset ombro,
    double anguloOmbro,
    double anguloCotovelo, {
    required bool longe,
  }) {
    canvas.save();
    canvas.translate(ombro.dx, ombro.dy); // o zero vai para o ombro
    canvas.rotate(anguloOmbro);
    _placa(canvas, const Rect.fromLTWH(-11, 0, 22, 62), _cor(corAco, longe), 7);

    canvas.save();
    canvas.translate(0, 62); // o zero vai para o cotovelo
    canvas.rotate(anguloCotovelo);
    _placa(
      canvas,
      const Rect.fromLTWH(-15, 4, 30, 54),
      _cor(corBlindagem, longe),
      8,
    );
    _placa(
      canvas,
      const Rect.fromLTWH(-20, 54, 40, 36),
      _cor(corAco, longe),
      10,
    );
    final dedos = Paint()
      ..color = corContorno
      ..strokeWidth = 2;
    for (var x = -9.0; x <= 9; x += 9) {
      canvas.drawLine(Offset(x, 74), Offset(x, 88), dedos);
    }
    _junta(canvas, 11, longe);
    canvas.restore(); // volta para o ombro

    _junta(canvas, 21, longe);
    canvas.restore(); // volta para o tronco
  }

  void _perna(
    Canvas canvas, {
    required double coxa,
    required double canela,
    required bool longe,
  }) {
    canvas.save();
    canvas.rotate(coxa);
    _placa(canvas, const Rect.fromLTWH(-16, 0, 32, 85), _cor(corAco, longe), 9);

    canvas.translate(0, 85); // o zero vai para o joelho
    canvas.rotate(canela - coxa);
    _placa(
      canvas,
      const Rect.fromLTWH(-18, 6, 36, 76),
      _cor(corBlindagem, longe),
      9,
    );
    _junta(canvas, 14, longe);

    canvas.translate(0, 85); // o zero vai para o tornozelo
    canvas.rotate(-canela); // o pé fica sempre reto no chão
    final pe = Path()
      ..moveTo(-24, 20)
      ..lineTo(-20, -4)
      ..lineTo(14, -6)
      ..lineTo(42, 8)
      ..lineTo(44, 20)
      ..close();
    _forma(canvas, pe, _cor(corAcoEscuro, longe));
    canvas.restore();
  }

  // --- Ferramentas usadas por todas as partes ------------------------------

  // Escurece o que está do outro lado do corpo.
  Color _cor(Color cor, bool longe) {
    return longe ? Color.lerp(cor, Colors.black, 0.5)! : cor;
  }

  void _placa(Canvas canvas, Rect area, Color cor, double canto) {
    final forma = Path()
      ..addRRect(RRect.fromRectAndRadius(area, Radius.circular(canto)));
    _forma(canvas, forma, cor);
  }

  // Pinta uma forma com luz de um lado, sombra do outro e contorno.
  void _forma(Canvas canvas, Path forma, Color cor) {
    final metal = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(cor, Colors.white, 0.28)!,
          cor,
          Color.lerp(cor, Colors.black, 0.5)!,
        ],
      ).createShader(forma.getBounds());
    canvas.drawPath(forma, metal);

    final contorno = Paint()
      ..color = corContorno
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(forma, contorno);
  }

  void _junta(Canvas canvas, double raio, bool longe) {
    final circulo = Path()
      ..addOval(Rect.fromCircle(center: Offset.zero, radius: raio));
    _forma(canvas, circulo, _cor(corAco, longe));
    canvas.drawCircle(Offset.zero, raio * 0.35, Paint()..color = corContorno);
  }

  void _parafuso(Canvas canvas, Offset lugar) {
    canvas.drawCircle(lugar, 3.5, Paint()..color = corContorno);
    canvas.drawCircle(lugar, 2, Paint()..color = Colors.white54);
  }

  @override
  bool shouldRepaint(covariant RoboPainter antigo) => true;
}
