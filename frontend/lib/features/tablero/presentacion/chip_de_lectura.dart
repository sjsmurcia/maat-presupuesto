import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/features/tablero/datos/tablero.dart';
import 'package:material_symbols_icons/symbols.dart';

const _relleno = EdgeInsets.symmetric(horizontal: 6, vertical: 1);
const _tamanoIcono = 13.0;
const _separacion = 3.0;

/// Sin presupuesto no hay porcentaje (D100).
const _sinPorcentaje = '—';

// La tinta y el fondo de cada tono: cambian entre claro y oscuro.
(Color, Color) _descuadre(TokensMaat t) => (t.descuadre, t.descuadreFondo);
(Color, Color) _borrador(TokensMaat t) => (t.borrador, t.borradorFondo);
(Color, Color) _cuadra(TokensMaat t) => (t.cuadra, t.cuadraFondo);

// La lectura la manda la API (D47 y D101) y aquí solo se pinta; el color
// nunca va solo, lleva su ícono. Las dos de ingresos son una propuesta: el
// lienzo no las dibuja.
const Map<String, (String, IconData, (Color, Color) Function(TokensMaat))>
_lecturas = {
  'SOBREGIRO': ('SOBREGIRO', Symbols.arrow_upward, _descuadre),
  'SUBEJECUCION': ('SUBEJECUCIÓN', Symbols.arrow_downward, _borrador),
  'DENTRO': ('DENTRO', Symbols.check, _cuadra),
  'MAYOR_INGRESO': ('MAYOR INGRESO', Symbols.arrow_upward, _cuadra),
  'MENOR_INGRESO': ('MENOR INGRESO', Symbols.arrow_downward, _descuadre),
};

/// La lectura de una celda: su ícono, su porcentaje y, si [conPalabra], la
/// palabra, como en la columna del acumulado.
class ChipDeLectura extends StatelessWidget {
  const ChipDeLectura(this.celda, {this.conPalabra = false, super.key});

  final Celda celda;
  final bool conPalabra;

  @override
  Widget build(BuildContext context) {
    final (palabra, icono, tono) = _lecturas[celda.lectura]!;
    final (tinta, fondo) = tono(context.tokens);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(MedidasMaat.radio),
      ),
      child: Padding(
        padding: _relleno,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: _separacion,
          children: [
            Icon(icono, size: _tamanoIcono, color: tinta),
            Flexible(child: _texto(palabra, tinta)),
          ],
        ),
      ),
    );
  }

  /// El porcentaje y, si se pide, la palabra de la lectura, en una línea.
  Widget _texto(String palabra, Color tinta) {
    final porcentaje = switch (celda.porcentaje) {
      null => _sinPorcentaje,
      final valor => '$valor %',
    };
    return Text(
      conPalabra ? '$porcentaje $palabra' : porcentaje,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TipografiaMaat.chip.copyWith(
        color: tinta,
        fontFeatures: TipografiaMaat.cifras,
      ),
    );
  }
}
