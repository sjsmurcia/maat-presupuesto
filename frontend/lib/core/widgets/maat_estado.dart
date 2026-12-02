import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';

const _tamanoIcono = 24.0;
const _separacion = 8.0;
const _estiloTitulo = TextStyle(fontSize: 14, fontWeight: FontWeight.w600);
const _estiloCuerpo = TextStyle(fontSize: 12.5);

/// Lo que se ve en lugar de los datos: vacío, sin acceso o fallo de carga.
/// Va arriba a la izquierda, donde estarían los datos, nunca centrado.
class MaatEstado extends StatelessWidget {
  const MaatEstado({
    required this.icono,
    required this.titulo,
    required this.cuerpo,
    this.acciones = const [],
    super.key,
  });

  final IconData icono;
  final String titulo;
  final String cuerpo;

  /// Las salidas del estado; «Catálogo vacío» tiene dos.
  final List<Widget> acciones;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: _separacion,
      children: [
        Icon(icono, size: _tamanoIcono, color: tokens.tenue),
        Text(titulo, style: _estiloTitulo.copyWith(color: tokens.texto)),
        Text(cuerpo, style: _estiloCuerpo.copyWith(color: tokens.tenue)),
        if (acciones.isNotEmpty)
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: MedidasMaat.cabeceraGap,
            children: acciones,
          ),
      ],
    );
  }
}
