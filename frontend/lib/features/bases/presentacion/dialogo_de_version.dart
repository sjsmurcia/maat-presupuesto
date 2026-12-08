import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:maat_presupuesto/core/fechas/meses.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/envio_del_dialogo.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/bases/datos/base_de_reparto.dart';
import 'package:maat_presupuesto/features/bases/datos/bases_de_reparto_api.dart';

const _estiloTitulo = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);
const _anchoDelCodigo = 90.0;
const _anchoDelValor = 140.0;
final _soloCifras = FilteringTextInputFormatter.allow(RegExp('[0-9.]'));

typedef GuardarVersion =
    Future<void> Function(int mesDesde, List<ValorEscrito> valores);

/// Pide desde qué mes vale la versión nueva de [base] y el valor de cada
/// centro, y los manda con [guardar]. Así se corrige una base: no se
/// sobrescribe (D79). Da true si la API la aceptó.
Future<bool> cargarVersionConDialogo(
  BuildContext context, {
  required BaseDeReparto base,
  required List<CentroQueRecibe> centros,
  required int mesAbierto,
  required GuardarVersion guardar,
}) async {
  final esGuardada = await abrirDialogo<bool>(
    context,
    _Dialogo(base, centros, mesAbierto: mesAbierto, guardar: guardar),
  );
  return esGuardada ?? false;
}

class _Dialogo extends StatefulWidget {
  const _Dialogo(
    this.base,
    this.centros, {
    required this.mesAbierto,
    required this.guardar,
  });

  final BaseDeReparto base;
  final List<CentroQueRecibe> centros;
  final int mesAbierto;
  final GuardarVersion guardar;

  @override
  State<_Dialogo> createState() => _EstadoDelDialogo();
}

/// Empieza con los valores de la última versión vigente, para cambiar solo
/// lo que cambió.
class _EstadoDelDialogo extends State<_Dialogo> with EnvioDelDialogo {
  late int _mes = widget.mesAbierto;
  late final Map<String, TextEditingController> _valores = {
    for (final centro in widget.centros)
      centro.codigo: TextEditingController(text: _deHoy[centro.codigo]),
  };

  Map<String, String> get _deHoy => {
    for (final valor
        in widget.base.versiones
                .where((version) => version.esVigente)
                .lastOrNull
                ?.valores ??
            <ValorDeBase>[])
      valor.destino: '${valor.valor}',
  };

  @override
  void dispose() {
    for (final valor in _valores.values) {
      valor.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MarcoDelDialogo(
    children: [
      Text('Nueva versión de ${widget.base.nombre}', style: _estiloTitulo),
      CampoDelDialogo(
        rotulo: 'Desde',
        child: ListaDelDialogo<int>(
          valor: _mes,
          opciones: {
            for (
              var mes = widget.mesAbierto;
              mes <= DateTime.monthsPerYear;
              mes++
            )
              mes: nombreConMayuscula(mes),
          },
          alElegir: (mes) => setState(() => _mes = mes),
        ),
      ),
      for (final centro in widget.centros)
        _ValorDelCentro(centro, _valores[centro.codigo]!),
      Text(
        'Vale desde ese mes hasta la versión siguiente. Un centro en blanco '
        'queda fuera de la base.',
        style: TipografiaMaat.nota.copyWith(color: context.tokens.tenue),
      ),
      if (rechazo case final rechazo?)
        MaatBanner(tono: TonoDeBanner.bloqueo, mensaje: rechazo),
      BotonesDelDialogo(verbo: 'Guardar la versión', alConfirmar: _guardar()),
    ],
  );

  VoidCallback? _guardar() {
    if (estaEnviando) return null;
    return () => unawaited(enviar(() => widget.guardar(_mes, _escritos())));
  }

  /// Se leen al guardar: escribir un valor no redibuja el diálogo.
  List<ValorEscrito> _escritos() => [
    for (final MapEntry(:key, :value) in _valores.entries)
      if (value.text.trim() case final valor when valor.isNotEmpty)
        (destino: key, valor: valor),
  ];
}

class _ValorDelCentro extends StatelessWidget {
  const _ValorDelCentro(this.centro, this.valor);

  final CentroQueRecibe centro;
  final TextEditingController valor;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(
        width: _anchoDelCodigo,
        child: Text(centro.codigo, style: TipografiaMaat.codigo),
      ),
      Expanded(child: Text(centro.nombre, style: TipografiaMaat.celda)),
      SizedBox(
        width: _anchoDelValor,
        child: TextField(
          key: ValueKey(centro.codigo),
          controller: valor,
          textAlign: TextAlign.end,
          style: TipografiaMaat.monto,
          inputFormatters: [_soloCifras],
          decoration: decoracionDelDialogo(context),
        ),
      ),
    ],
  );
}
