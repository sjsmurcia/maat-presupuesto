import 'dart:async';

import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/envio_del_dialogo.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';

const _estiloTitulo = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);

/// Pide el nombre nuevo, que empieza en el [nombre] de hoy, y lo [guardar]
/// con el diálogo abierto, para corregirlo si la API lo rechaza. Da true
/// solo si la API lo aceptó. Con [nombre] vacío sirve para dar un nombre
/// nuevo, con su [verbo].
Future<bool> renombrarConDialogo(
  BuildContext context, {
  required String titulo,
  required String nombre,
  required String nota,
  required Future<void> Function(String nombre) guardar,
  String verbo = 'Guardar el nombre',
}) async {
  final renombrado = await abrirDialogo<bool>(
    context,
    _Dialogo(
      titulo: titulo,
      nombre: nombre,
      nota: nota,
      guardar: guardar,
      verbo: verbo,
    ),
  );
  return renombrado ?? false;
}

class _Dialogo extends StatefulWidget {
  const _Dialogo({
    required this.titulo,
    required this.nombre,
    required this.nota,
    required this.guardar,
    required this.verbo,
  });

  final String titulo;
  final String nombre;
  final String nota;
  final Future<void> Function(String nombre) guardar;
  final String verbo;

  @override
  State<_Dialogo> createState() => _EstadoDelDialogo();
}

/// Vacío o igual al de hoy, no hay nada que guardar: el verbo se atenúa.
class _EstadoDelDialogo extends State<_Dialogo> with EnvioDelDialogo {
  late final _nombre = TextEditingController(text: widget.nombre);

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MarcoDelDialogo(
    children: [
      Text(widget.titulo, style: _estiloTitulo),
      CampoDelDialogo(
        rotulo: 'Nombre',
        child: TextField(
          controller: _nombre,
          autofocus: true,
          style: TipografiaMaat.celda,
          decoration: decoracionDelDialogo(context),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _guardar()?.call(),
        ),
      ),
      Text(
        widget.nota,
        style: TipografiaMaat.nota.copyWith(color: context.tokens.tenue),
      ),
      if (rechazo case final rechazo?)
        MaatBanner(tono: TonoDeBanner.bloqueo, mensaje: rechazo),
      BotonesDelDialogo(verbo: widget.verbo, alConfirmar: _guardar()),
    ],
  );

  VoidCallback? _guardar() {
    final nombre = _nombre.text.trim();
    if (estaEnviando || nombre.isEmpty || nombre == widget.nombre) return null;
    return () => unawaited(enviar(() => widget.guardar(nombre)));
  }
}
