import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';

const _estiloTitulo = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
const _separacion = 12.0;
const _separacionBotones = 8.0;
const _estiloBoton = ButtonStyle(
  minimumSize: WidgetStatePropertyAll(Size(0, MedidasMaat.botonDialogo)),
);

/// Pregunta antes de lo que no tiene vuelta (aprobar, cerrar un mes).
/// Devuelve true solo si se toca el verbo: Esc, el velo y «Cancelar» dan
/// false. El botón dice el verbo porque «Aceptar» no dice qué va a pasar.
Future<bool> confirmarConDialogo(
  BuildContext context, {
  required String titulo,
  required String mensaje,
  required String verbo,
}) async {
  final velo = context.tokens.velo;
  final confirmado = await showDialog<bool>(
    context: context,
    barrierColor: velo.withValues(alpha: MedidasMaat.opacidadVelo),
    builder: (_) =>
        _DialogoConfirmar(titulo: titulo, mensaje: mensaje, verbo: verbo),
  );
  return confirmado ?? false;
}

class _DialogoConfirmar extends StatelessWidget {
  const _DialogoConfirmar({
    required this.titulo,
    required this.mensaje,
    required this.verbo,
  });

  final String titulo;
  final String mensaje;
  final String verbo;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: context.tokens.surface,
      child: SizedBox(
        width: MedidasMaat.dialogoMinimo,
        child: Padding(
          padding: const EdgeInsets.all(MedidasMaat.dialogoPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: _separacion,
            children: [
              Text(titulo, style: _estiloTitulo),
              Text(mensaje, style: TipografiaMaat.celda),
              _Botones(verbo: verbo),
            ],
          ),
        ),
      ),
    );
  }
}

class _Botones extends StatelessWidget {
  const _Botones({required this.verbo});

  final String verbo;

  @override
  Widget build(BuildContext context) {
    final navegador = Navigator.of(context);
    return Align(
      alignment: Alignment.centerRight,
      child: Wrap(
        alignment: WrapAlignment.end,
        spacing: _separacionBotones,
        runSpacing: _separacionBotones,
        children: [
          OutlinedButton(
            style: _estiloBoton,
            onPressed: () => navegador.pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: _estiloBoton,
            onPressed: () => navegador.pop(true),
            child: Text(verbo),
          ),
        ],
      ),
    );
  }
}
