import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/piezas_del_dialogo.dart';

const _estiloTitulo = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);

/// Pide el motivo de una revisión, como el rechazo o la anulación de un
/// ajuste. Da el motivo sin espacios a los lados, o null si se cancela.
Future<String?> pedirMotivoConDialogo(
  BuildContext context, {
  required String titulo,
  required String explicacion,
  required String verbo,
}) {
  final velo = context.tokens.velo;
  return showDialog<String>(
    context: context,
    barrierColor: velo.withValues(alpha: MedidasMaat.opacidadVelo),
    builder: (_) => _DialogoDelMotivo(
      titulo: titulo,
      explicacion: explicacion,
      verbo: verbo,
    ),
  );
}

class _DialogoDelMotivo extends StatefulWidget {
  const _DialogoDelMotivo({
    required this.titulo,
    required this.explicacion,
    required this.verbo,
  });

  final String titulo;
  final String explicacion;
  final String verbo;

  @override
  State<_DialogoDelMotivo> createState() => _EstadoDelDialogo();
}

class _EstadoDelDialogo extends State<_DialogoDelMotivo> {
  final _motivo = TextEditingController();

  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  /// Sin motivo, el verbo se ve atenuado: el rechazo y la anulación lo
  /// llevan (D115 y D116).
  @override
  Widget build(BuildContext context) {
    final motivo = _motivo.text.trim();
    return MarcoDelDialogo(
      children: [
        Text(widget.titulo, style: _estiloTitulo),
        Text(
          widget.explicacion,
          style: TipografiaMaat.celda.copyWith(color: context.tokens.tenue),
        ),
        CampoDelDialogo(
          rotulo: 'Motivo',
          child: TextField(
            controller: _motivo,
            autofocus: true,
            style: TipografiaMaat.celda,
            decoration: decoracionDelDialogo(context),
            onChanged: (_) => setState(() {}),
          ),
        ),
        BotonesDelDialogo(
          verbo: widget.verbo,
          alConfirmar: motivo.isEmpty
              ? null
              : () => Navigator.of(context).pop(motivo),
        ),
      ],
    );
  }
}
