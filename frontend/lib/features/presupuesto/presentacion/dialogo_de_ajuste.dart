import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/features/presupuesto/aplicacion/registrar_ajuste.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ajustes_api.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/campos_del_ajuste.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/piezas_del_dialogo.dart';

const _separacion = 12.0;
const _separacionCorta = 4.0;
const _estiloTitulo = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);

const _explicacion =
    'El presupuesto original no cambia: el ajuste se suma y el tablero '
    'compara contra el vigente. Solo se ajustan meses abiertos.';

/// De qué ejercicio es el ajuste y entre qué líneas se elige: cada id con
/// el texto que se ve.
typedef DatosDelAjuste = ({
  EjercicioDeLosAjustes ejercicio,
  String estado,
  Map<String, String> lineas,
  int? mesAbierto,
});

/// Abre el diálogo «Ajuste presupuestario». Da true solo si el ajuste quedó
/// registrado: Esc, el velo y «Cancelar» dan false.
Future<bool> registrarAjusteConDialogo(
  BuildContext context,
  DatosDelAjuste datos,
) async {
  final velo = context.tokens.velo;
  final registrado = await showDialog<bool>(
    context: context,
    barrierColor: velo.withValues(alpha: MedidasMaat.opacidadVelo),
    builder: (_) => _DialogoDeAjuste(datos),
  );
  return registrado ?? false;
}

class _DialogoDeAjuste extends ConsumerStatefulWidget {
  const _DialogoDeAjuste(this.datos);

  final DatosDelAjuste datos;

  @override
  ConsumerState<_DialogoDeAjuste> createState() => _EstadoDelDialogo();
}

class _EstadoDelDialogo extends ConsumerState<_DialogoDeAjuste> {
  final _monto = TextEditingController();
  final _motivo = TextEditingController();
  var _tipo = 'TRASLADO';
  late LineaYMes _desde = (linea: null, mes: widget.datos.mesAbierto);
  late LineaYMes _hacia = _desde;

  FormularioDeAjuste get _formulario => (
    tipo: _tipo,
    desdeLinea: _desde.linea,
    desdeMes: _desde.mes,
    haciaLinea: _hacia.linea,
    haciaMes: _hacia.mes,
    monto: _monto.text,
    motivo: _motivo.text,
  );

  @override
  void dispose() {
    _monto.dispose();
    _motivo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(registrarAjusteProvider, (_, registro) {
      if (registro is AjusteRegistrado) Navigator.of(context).pop(true);
    });
    final registro = ref.watch(registrarAjusteProvider);
    return MarcoDelDialogo(
      children: [
        _Titulo(widget.datos),
        TiposDeAjuste(_tipo, alElegir: (tipo) => setState(() => _tipo = tipo)),
        ..._lados(),
        MontoYMotivo(
          monto: _monto,
          motivo: _motivo,
          alCambiar: () => setState(() {}),
        ),
        if (registro case AjusteRechazado(:final mensaje))
          MaatBanner(tono: TonoDeBanner.bloqueo, mensaje: mensaje),
        BotonesDelDialogo(
          verbo: 'Registrar el ajuste',
          alConfirmar: registro is AjusteEnCamino
              ? null
              : _registrarSiEstaListo,
        ),
      ],
    );
  }

  List<Widget> _lados() {
    final lados = ladosDelTipo[_tipo]!;
    final lineas = widget.datos.lineas;
    return [
      if (lados.sale)
        CamposDelLado(
          rotulo: 'Desde la línea',
          lado: _desde,
          lineas: lineas,
          alCambiar: (lado) => setState(() => _desde = lado),
        ),
      if (lados.llega)
        CamposDelLado(
          rotulo: 'Hacia la línea',
          lado: _hacia,
          lineas: lineas,
          alCambiar: (lado) => setState(() => _hacia = lado),
        ),
    ];
  }

  /// Null mientras le falta algo al formulario: el botón se ve atenuado.
  VoidCallback? get _registrarSiEstaListo {
    final formulario = _formulario;
    if (movimientosDelFormulario(formulario) == null) return null;
    final registro = ref.read(registrarAjusteProvider.notifier);
    return () =>
        unawaited(registro.registrar(widget.datos.ejercicio, formulario));
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.datos);

  final DatosDelAjuste datos;

  @override
  Widget build(BuildContext context) {
    final tenue = TipografiaMaat.celda.copyWith(color: context.tokens.tenue);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: _separacionCorta,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: _separacion,
          children: [
            const Text('Ajuste presupuestario', style: _estiloTitulo),
            Text(
              'Ejercicio ${datos.ejercicio.anio} · ${datos.estado}',
              style: tenue,
            ),
          ],
        ),
        Text(_explicacion, style: tenue),
      ],
    );
  }
}
