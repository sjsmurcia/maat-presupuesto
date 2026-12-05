import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';

/// Los estados que se muestran como chip. Cada pantalla traduce su dato
/// (el tipo de un centro, si una cuenta está activa) a uno de estos.
enum EstadoChip {
  abierto,
  inactiva,
  especifico,
  generico,
  institucional,
  cebe,
  sinRegla,
}

/// Los colores de un chip. Una pantalla con estados propios los traduce a
/// `(texto, tono)` con su tabla y usa `MaatChip.conTexto`.
enum TonoDeChip {
  cuadra,
  descuadre,
  borrador,
  inmutable,
  info,
  contorno,
  contornoAccion,
}

typedef _Tinta = Color Function(TokensMaat tokens);

typedef _Pintura = ({
  _Tinta tinta,
  _Tinta? fondo,
  BoxBorder Function(TokensMaat tokens)? borde,
});

const _relleno = EdgeInsets.symmetric(horizontal: 6, vertical: 2);

const Map<EstadoChip, (String, TonoDeChip)> _estados = {
  EstadoChip.abierto: ('ABIERTO', TonoDeChip.cuadra),
  EstadoChip.inactiva: ('INACTIVA', TonoDeChip.inmutable),
  EstadoChip.especifico: ('ESPECÍFICO', TonoDeChip.contorno),
  EstadoChip.generico: ('GENÉRICO', TonoDeChip.contornoAccion),
  EstadoChip.institucional: ('INSTITUCIONAL', TonoDeChip.inmutable),
  EstadoChip.cebe: ('CEBE', TonoDeChip.contorno),
  EstadoChip.sinRegla: ('SIN REGLA', TonoDeChip.borrador),
};

// Guarda funciones y no colores porque el color cambia entre claro y oscuro.
final Map<TonoDeChip, _Pintura> _pinturas = {
  TonoDeChip.cuadra: (
    tinta: (t) => t.cuadra,
    fondo: (t) => t.cuadraFondo,
    borde: null,
  ),
  TonoDeChip.descuadre: (
    tinta: (t) => t.descuadre,
    fondo: (t) => t.descuadreFondo,
    borde: null,
  ),
  TonoDeChip.borrador: (
    tinta: (t) => t.borrador,
    fondo: (t) => t.borradorFondo,
    borde: null,
  ),
  TonoDeChip.inmutable: (
    tinta: (t) => t.inmutable,
    fondo: (t) => t.inmutableFondo,
    borde: null,
  ),
  TonoDeChip.info: (
    tinta: (t) => t.info,
    fondo: (t) => t.infoFondo,
    borde: null,
  ),
  TonoDeChip.contorno: (
    tinta: (t) => t.texto,
    fondo: null,
    borde: (t) => Border.all(color: t.borde),
  ),
  TonoDeChip.contornoAccion: (
    tinta: (t) => t.accion,
    fondo: null,
    borde: (t) => Border.all(color: t.accion),
  ),
};

/// Un chip de estado. Su texto sale de `_estados` y sus colores, de
/// `_pinturas`: un estado o un tono nuevo es una fila más, no un `if`.
class MaatChip extends StatelessWidget {
  const MaatChip(EstadoChip this.estado, {super.key}) : _propio = null;

  const MaatChip.conTexto(String texto, TonoDeChip tono, {super.key})
    : estado = null,
      _propio = (texto, tono);

  final EstadoChip? estado;
  final (String, TonoDeChip)? _propio;

  @override
  Widget build(BuildContext context) {
    final (texto, tono) = _propio ?? _estados[estado]!;
    final pintura = _pinturas[tono]!;
    final tokens = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: pintura.fondo?.call(tokens),
        border: pintura.borde?.call(tokens),
        borderRadius: BorderRadius.circular(MedidasMaat.radio),
      ),
      child: Padding(
        padding: _relleno,
        child: Text(
          texto,
          style: TipografiaMaat.chip.copyWith(color: pintura.tinta(tokens)),
        ),
      ),
    );
  }
}
