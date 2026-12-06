import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/features/cierre/aplicacion/meses.dart';
import 'package:maat_presupuesto/features/cierre/aplicacion/vista_del_mes.dart';
import 'package:maat_presupuesto/features/cierre/presentacion/nombres_de_mes.dart';

const _alto = 44.0;
const _separacion = 4.0;
const _abajo = 14.0;
const _relleno = EdgeInsets.fromLTRB(
  MedidasMaat.margenLateral,
  0,
  MedidasMaat.margenLateral,
  _abajo,
);
const _rellenoDelMes = EdgeInsets.symmetric(horizontal: 8);
const _opacidadElegido = 0.1;
const _estiloNombre = TextStyle(fontSize: 12, fontWeight: FontWeight.w500);
const _estiloEstado = TextStyle(fontSize: 9.5, letterSpacing: 0.6);

typedef _Tinta = Color Function(TokensMaat tokens);

/// Los colores de cada estado. Un futuro se ve a 0.6 y no se elige: todavía
/// no tiene foto (D46).
final Map<EstadoDelMes, ({_Tinta tinta, _Tinta fondo, double opacidad})>
_pinturas = {
  EstadoDelMes.cerrado: (
    tinta: (t) => t.inmutable,
    fondo: (t) => t.inmutableFondo,
    opacidad: 1,
  ),
  EstadoDelMes.abierto: (
    tinta: (t) => t.cuadra,
    fondo: (t) => t.surface,
    opacidad: 1,
  ),
  EstadoDelMes.futuro: (
    tinta: (t) => t.tenue,
    fondo: (t) => t.surface,
    opacidad: 0.6,
  ),
};

/// Los 12 meses del ejercicio, para elegir el abierto o uno cerrado.
class TiraDeMeses extends ConsumerWidget {
  const TiraDeMeses({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estados = ref.watch(estadosDeLosMesesProvider);
    final elegido = ref.watch(mesElegidoProvider);
    return Padding(
      padding: _relleno,
      child: Row(
        spacing: _separacion,
        children: [
          for (final (indice, estado) in estados.indexed)
            Expanded(
              child: _Mes(
                mes: indice + 1,
                estado: estado,
                esElegido: indice + 1 == elegido,
              ),
            ),
        ],
      ),
    );
  }
}

class _Mes extends ConsumerWidget {
  const _Mes({
    required this.mes,
    required this.estado,
    required this.esElegido,
  });

  final int mes;
  final EstadoDelMes estado;
  final bool esElegido;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sePuedeElegir = estado != EstadoDelMes.futuro;
    return Opacity(
      opacity: _pinturas[estado]!.opacidad,
      child: InkWell(
        onTap: sePuedeElegir
            ? () => ref.read(mesElegidoProvider.notifier).mes = mes
            : null,
        child: _Caja(mes: mes, estado: estado, esElegido: esElegido),
      ),
    );
  }
}

class _Caja extends StatelessWidget {
  const _Caja({
    required this.mes,
    required this.estado,
    required this.esElegido,
  });

  final int mes;
  final EstadoDelMes estado;
  final bool esElegido;

  @override
  Widget build(BuildContext context) {
    final pintura = _pinturas[estado]!;
    final tokens = context.tokens;
    return Container(
      height: _alto,
      padding: _rellenoDelMes,
      decoration: BoxDecoration(
        color: esElegido
            ? tokens.accion.withValues(alpha: _opacidadElegido)
            : pintura.fondo(tokens),
        border: Border.all(color: esElegido ? tokens.accion : tokens.bordeVar),
        borderRadius: BorderRadius.circular(MedidasMaat.radio),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(nombreConMayuscula(mes).substring(0, 3), style: _estiloNombre),
          Text(
            estado.rotulo,
            style: _estiloEstado.copyWith(color: pintura.tinta(tokens)),
          ),
        ],
      ),
    );
  }
}
