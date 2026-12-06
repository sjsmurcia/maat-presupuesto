import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/features/reglas/aplicacion/reglas_provider.dart';
import 'package:maat_presupuesto/features/reglas/presentacion/caja_elegible.dart';
import 'package:maat_presupuesto/features/reglas/presentacion/textos.dart';

const _relleno = EdgeInsets.fromLTRB(24, 12, 14, 12);
const _altoDelGasto = 26.0;
const _separacion = 6.0;
const _tamanoDelCodigo = 12.0;

/// Cada genérico con sus gastos: una regla por gasto (D42), con el mes
/// desde el que vale cada versión vigente.
class ListaDeReglas extends StatelessWidget {
  const ListaDeReglas({
    required this.reglas,
    required this.elegida,
    required this.alElegir,
    super.key,
  });

  final List<ReglaDeUnGasto> reglas;
  final ReglaDeUnGasto elegida;
  final ValueChanged<ReglaDeUnGasto> alElegir;

  @override
  Widget build(BuildContext context) {
    final porGenerico = <String, List<ReglaDeUnGasto>>{};
    for (final regla in reglas) {
      porGenerico.putIfAbsent(regla.generico, () => []).add(regla);
    }
    return ListView(
      children: [
        for (final MapEntry(key: generico, value: gastos)
            in porGenerico.entries)
          _Generico(generico: generico, gastos: gastos, lista: this),
      ],
    );
  }
}

class _Generico extends StatelessWidget {
  const _Generico({
    required this.generico,
    required this.gastos,
    required this.lista,
  });

  final String generico;
  final List<ReglaDeUnGasto> gastos;
  final ListaDeReglas lista;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      padding: _relleno,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: tokens.bordeVar)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: _separacion,
        children: [
          Text(
            generico,
            style: TipografiaMaat.codigo.copyWith(
              fontSize: _tamanoDelCodigo,
              color: tokens.tenue,
            ),
          ),
          Wrap(
            spacing: _separacion,
            runSpacing: _separacion,
            children: [for (final gasto in gastos) _Gasto(gasto, lista)],
          ),
        ],
      ),
    );
  }
}

class _Gasto extends StatelessWidget {
  const _Gasto(this.regla, this.lista);

  final ReglaDeUnGasto regla;
  final ListaDeReglas lista;

  @override
  Widget build(BuildContext context) {
    final meses = [
      for (final version in regla.vigentes) mesCorto(version.mesDesde),
    ];
    return CajaElegible(
      alto: _altoDelGasto,
      esElegida: regla.clave == lista.elegida.clave,
      alTocar: () => lista.alElegir(regla),
      piezas: [
        Text(
          regla.cuenta,
          style: TipografiaMaat.codigo.copyWith(fontSize: _tamanoDelCodigo),
        ),
        Text(
          'desde ${meses.join(', ')}',
          style: TipografiaMaat.nota.copyWith(color: context.tokens.tenue),
        ),
      ],
    );
  }
}
