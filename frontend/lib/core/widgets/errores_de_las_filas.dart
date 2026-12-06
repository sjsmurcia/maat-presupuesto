import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/archivos/error_de_fila.dart';
import 'package:maat_presupuesto/core/montos/montos.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';

const _separacion = 12.0;
const _anchoDeLaFila = 56.0;
const _altoDeFilaDeError = 40.0;
const _estiloTenue = TextStyle(fontSize: 12.5);

/// El encabezado de la tabla de errores de un archivo: «Fila» y «Qué pasa».
class EncabezadoDeErrores extends StatelessWidget {
  const EncabezadoDeErrores({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final linea = BorderSide(color: tokens.borde);
    final estilo = TipografiaMaat.encabezado.copyWith(color: tokens.tenue);
    return Container(
      height: MedidasMaat.encabezadoTabla,
      margin: const EdgeInsets.only(top: _separacion * 2),
      decoration: BoxDecoration(
        border: Border(top: linea, bottom: linea),
      ),
      child: Row(
        spacing: _separacion,
        children: [
          SizedBox(
            width: _anchoDeLaFila,
            child: Text('FILA', textAlign: TextAlign.right, style: estilo),
          ),
          Text('QUÉ PASA', style: estilo),
        ],
      ),
    );
  }
}

/// Una fila con error: su número y el mensaje tal cual lo manda la API.
class FilaDeError extends StatelessWidget {
  const FilaDeError(this.error, {super.key});

  final ErrorDeFila error;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      height: _altoDeFilaDeError,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: tokens.bordeVar)),
      ),
      child: Row(
        spacing: _separacion,
        children: [
          SizedBox(
            width: _anchoDeLaFila,
            child: Text(
              formatearCantidad(error.fila),
              textAlign: TextAlign.right,
              style: TipografiaMaat.codigo.copyWith(color: tokens.tenue),
            ),
          ),
          Expanded(
            child: Text(
              error.mensaje,
              style: _estiloTenue.copyWith(color: tokens.descuadre),
            ),
          ),
        ],
      ),
    );
  }
}
