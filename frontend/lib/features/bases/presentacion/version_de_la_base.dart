import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:maat_presupuesto/core/fechas/meses.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/maat_chip.dart';
import 'package:maat_presupuesto/features/bases/datos/base_de_reparto.dart';

final _fecha = DateFormat('dd/MM/yyyy');
const _anchoDelMes = 130.0;
const _anchoDelEstado = 130.0;
const _rellenoDeLaFila = EdgeInsets.symmetric(vertical: 8);
const _entreValores = 18.0;
const _entreCodigoYValor = 6.0;

/// Una fila por versión: desde qué mes vale, si sigue vigente, el valor de
/// cada centro y quién la cargó. Una reemplazada va atenuada: ya no reparte,
/// pero se puede consultar (D79).
class VersionDeLaBase extends StatelessWidget {
  const VersionDeLaBase(this.version, {super.key});

  final VersionDeBase version;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final tinta = version.esVigente ? tokens.texto : tokens.tenue;
    return Container(
      padding: _rellenoDeLaFila,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: tokens.bordeVar)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: _anchoDelMes,
            child: Text('Desde ${nombreDelMes(version.mesDesde)}'),
          ),
          SizedBox(width: _anchoDelEstado, child: _Estado(version)),
          Expanded(child: _Valores(version.valores, tinta: tinta)),
          Text(
            _quienYCuando(version),
            style: TipografiaMaat.nota.copyWith(color: tokens.tenue),
          ),
        ],
      ),
    );
  }
}

String _quienYCuando(VersionDeBase version) =>
    '${version.creadaPor ?? 'Sin usuario'} · '
    '${_fecha.format(version.creadaEn.toLocal())}';

class _Estado extends StatelessWidget {
  const _Estado(this.version);

  final VersionDeBase version;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: version.esVigente
        ? const MaatChip.conTexto('VIGENTE', TonoDeChip.cuadra)
        : const MaatChip.conTexto('REEMPLAZADA', TonoDeChip.inmutable),
  );
}

class _Valores extends StatelessWidget {
  const _Valores(this.valores, {required this.tinta});

  final List<ValorDeBase> valores;
  final Color tinta;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: _entreValores,
    children: [
      for (final valor in valores)
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: _entreCodigoYValor,
          children: [
            Text(
              valor.destino,
              style: TipografiaMaat.codigo.copyWith(
                color: context.tokens.tenue,
              ),
            ),
            Text(
              '${valor.valor}',
              style: TipografiaMaat.monto.copyWith(color: tinta),
            ),
          ],
        ),
    ],
  );
}
