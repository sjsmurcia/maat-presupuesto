import 'dart:async';

import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/widgets/envio_del_dialogo.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';

const _estiloTitulo = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);

/// Pregunta antes de [enviar] y lo manda con el diálogo abierto, para que un
/// rechazo de la API, como el 409 de una inactivación, se lea junto a lo que
/// se pidió. Da true solo si la API lo aceptó.
Future<bool> confirmarYEnviar(
  BuildContext context, {
  required String titulo,
  required String mensaje,
  required String verbo,
  required Future<void> Function() enviar,
}) async {
  final enviado = await abrirDialogo<bool>(
    context,
    _Dialogo(titulo: titulo, mensaje: mensaje, verbo: verbo, envio: enviar),
  );
  return enviado ?? false;
}

class _Dialogo extends StatefulWidget {
  const _Dialogo({
    required this.titulo,
    required this.mensaje,
    required this.verbo,
    required this.envio,
  });

  final String titulo;
  final String mensaje;
  final String verbo;
  final Future<void> Function() envio;

  @override
  State<_Dialogo> createState() => _EstadoDelDialogo();
}

class _EstadoDelDialogo extends State<_Dialogo> with EnvioDelDialogo {
  @override
  Widget build(BuildContext context) => MarcoDelDialogo(
    children: [
      Text(widget.titulo, style: _estiloTitulo),
      Text(widget.mensaje, style: TipografiaMaat.celda),
      if (rechazo case final rechazo?)
        MaatBanner(tono: TonoDeBanner.bloqueo, mensaje: rechazo),
      BotonesDelDialogo(
        verbo: widget.verbo,
        alConfirmar: estaEnviando
            ? null
            : () => unawaited(enviar(widget.envio)),
      ),
    ],
  );
}
