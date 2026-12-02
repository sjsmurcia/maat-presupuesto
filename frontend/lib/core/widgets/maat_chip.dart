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

typedef _Tinta = Color Function(TokensMaat tokens);

typedef _Estilo = ({
  String texto,
  _Tinta tinta,
  _Tinta? fondo,
  BoxBorder Function(TokensMaat tokens)? borde,
});

const _relleno = EdgeInsets.symmetric(horizontal: 6, vertical: 2);

// Guarda funciones y no colores porque el color cambia entre claro y oscuro.
final Map<EstadoChip, _Estilo> _estilos = {
  EstadoChip.abierto: (
    texto: 'ABIERTO',
    tinta: (t) => t.cuadra,
    fondo: (t) => t.cuadraFondo,
    borde: null,
  ),
  EstadoChip.inactiva: (
    texto: 'INACTIVA',
    tinta: (t) => t.inmutable,
    fondo: (t) => t.inmutableFondo,
    borde: null,
  ),
  EstadoChip.especifico: (
    texto: 'ESPECÍFICO',
    tinta: (t) => t.texto,
    fondo: null,
    borde: (t) => Border.all(color: t.borde),
  ),
  EstadoChip.generico: (
    texto: 'GENÉRICO',
    tinta: (t) => t.accion,
    fondo: null,
    borde: (t) => Border.all(color: t.accion),
  ),
  EstadoChip.institucional: (
    texto: 'INSTITUCIONAL',
    tinta: (t) => t.inmutable,
    fondo: (t) => t.inmutableFondo,
    borde: null,
  ),
  EstadoChip.cebe: (
    texto: 'CEBE',
    tinta: (t) => t.texto,
    fondo: null,
    borde: (t) => Border.all(color: t.borde),
  ),
  EstadoChip.sinRegla: (
    texto: 'SIN REGLA',
    tinta: (t) => t.borrador,
    fondo: (t) => t.borradorFondo,
    borde: null,
  ),
};

/// Un chip de estado. Su texto y sus colores salen de la tabla `_estilos`:
/// un estado nuevo es una fila más, no un `if`.
class MaatChip extends StatelessWidget {
  const MaatChip(this.estado, {super.key});

  final EstadoChip estado;

  @override
  Widget build(BuildContext context) {
    final estilo = _estilos[estado]!;
    final tokens = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: estilo.fondo?.call(tokens),
        border: estilo.borde?.call(tokens),
        borderRadius: BorderRadius.circular(MedidasMaat.radio),
      ),
      child: Padding(
        padding: _relleno,
        child: Text(
          estilo.texto,
          style: TipografiaMaat.chip.copyWith(color: estilo.tinta(tokens)),
        ),
      ),
    );
  }
}
