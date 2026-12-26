import 'package:flutter/services.dart';

// No celular, esconde as barras do sistema durante o filme.
void telaCheia(bool sim) => SystemChrome.setEnabledSystemUIMode(
  sim ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
);

// Só o navegador tem a tela de espera.
void avisarPronto() {}
void avisarFalha() {}
