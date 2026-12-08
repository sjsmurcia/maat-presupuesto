import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/fechas/meses.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/widgets/accion_atenuable.dart';
import 'package:maat_presupuesto/core/widgets/envio_del_dialogo.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/presupuesto/aplicacion/presupuesto_provider.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ciclo_api.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/vista_del_presupuesto.dart';
import 'package:material_symbols_icons/symbols.dart';

const _permisoEditar = 'presupuesto.editar';
const _estiloTitulo = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);
const _separacion = 12.0;
const _ultimoMes = 12;
const _propios = 'PROPIOS';
const _nota =
    'Los meses van seguidos, sin traslaparse y cubriendo los 12. Al aprobar '
    'el presupuesto quedan fijos.';

/// Las opciones rápidas de la D33, con el código que espera la API, y los
/// rangos propios.
const Map<String, String> _agrupaciones = {
  'MENSUAL': 'Mensual',
  'BIMESTRAL': 'Bimestral',
  'TRIMESTRAL': 'Trimestral',
  'CUATRIMESTRAL': 'Cuatrimestral',
  'SEMESTRAL': 'Semestral',
  'ANUAL': 'Anual',
  _propios: 'Propios',
};

final Map<int, String> _meses = {
  for (var mes = 1; mes <= _ultimoMes; mes++) mes: nombreConMayuscula(mes),
};

/// «Definir los períodos» del borrador (D33). Sin presupuesto.editar se ve
/// atenuado: nunca se esconde (D52).
class BotonDePeriodos extends ConsumerWidget {
  const BotonDePeriodos({
    required this.ejercicio,
    required this.periodos,
    required this.empresa,
    super.key,
  });

  final ClaveDelEjercicio ejercicio;

  /// Los que tiene hoy el ejercicio, como los trae la vista.
  final List<Periodo> periodos;
  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AccionAtenuable(
      texto: 'Definir los períodos',
      icono: Symbols.date_range,
      alto: MedidasMaat.botonCabecera,
      esSecundaria: true,
      alTocar: empresa.tienePermiso(_permisoEditar)
          ? () => unawaited(_abrir(context, ref))
          : null,
    );
  }

  Future<void> _abrir(BuildContext context, WidgetRef ref) async {
    final dialogo = _DialogoDePeriodos(
      ejercicio: ejercicio,
      actuales: periodos,
      api: ref.read(cicloApiProvider),
    );
    final definidos = await abrirDialogo<bool>(context, dialogo);
    if ((definidos ?? false) && context.mounted) {
      ref.invalidate(presupuestoProvider(ejercicio));
    }
  }
}

/// Un período se muestra por sus meses, sin nombre: «Ene – Abr» (D57).
String rangoDeMeses(Periodo periodo) => periodo.desde == periodo.hasta
    ? _corto(periodo.desde)
    : '${_corto(periodo.desde)} – ${_corto(periodo.hasta)}';

String _corto(int mes) {
  final corto = mesCorto(mes);
  return '${corto[0].toUpperCase()}${corto.substring(1)}';
}

String _ahora(List<Periodo> periodos) => periodos.isEmpty
    ? 'Todavía no tiene períodos.'
    : 'Ahora: ${periodos.map(rangoDeMeses).join(' · ')}';

class _DialogoDePeriodos extends StatefulWidget {
  const _DialogoDePeriodos({
    required this.ejercicio,
    required this.actuales,
    required this.api,
  });

  final ClaveDelEjercicio ejercicio;
  final List<Periodo> actuales;
  final CicloApi api;

  @override
  State<_DialogoDePeriodos> createState() => _EstadoDelDialogo();
}

/// Empieza en los propios con los de hoy, o con uno de enero a diciembre.
class _EstadoDelDialogo extends State<_DialogoDePeriodos> with EnvioDelDialogo {
  String _agrupacion = _propios;
  late final List<Periodo> _filas = widget.actuales.isEmpty
      ? [(desde: 1, hasta: _ultimoMes)]
      : [...widget.actuales];

  @override
  Widget build(BuildContext context) => MarcoDelDialogo(
    children: [
      Text('Períodos del ${widget.ejercicio.anio}', style: _estiloTitulo),
      Text(_ahora(widget.actuales), style: TipografiaMaat.celda),
      CampoDelDialogo(
        rotulo: 'Agrupación',
        child: ListaDelDialogo<String>(
          valor: _agrupacion,
          opciones: _agrupaciones,
          alElegir: (elegida) => setState(() => _agrupacion = elegida),
        ),
      ),
      if (_agrupacion == _propios) ..._propiosEditables(),
      const Text(_nota, style: TipografiaMaat.celda),
      if (rechazo case final rechazo?)
        MaatBanner(tono: TonoDeBanner.bloqueo, mensaje: rechazo),
      BotonesDelDialogo(
        verbo: 'Guardar los períodos',
        alConfirmar: estaEnviando ? null : () => unawaited(enviar(_definir)),
      ),
    ],
  );

  List<Widget> _propiosEditables() => [
    for (final (indice, periodo) in _filas.indexed)
      _Fila(
        periodo: periodo,
        alCambiar: (nuevo) => setState(() => _filas[indice] = nuevo),
        alQuitar: _filas.length > 1
            ? () => setState(() => _filas.removeAt(indice))
            : null,
      ),
    Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: () => setState(() => _filas.add(_siguiente())),
        icon: const Icon(Symbols.add),
        label: const Text('Agregar un período'),
      ),
    ),
  ];

  /// La fila nueva arranca en el mes que sigue a la última: solo ahorra
  /// clics, los rangos los valida la API.
  Periodo _siguiente() =>
      (desde: min(_filas.last.hasta + 1, _ultimoMes), hasta: _ultimoMes);

  Future<void> _definir() {
    final sonPropios = _agrupacion == _propios;
    return widget.api.definirPeriodos(
      empresaId: widget.ejercicio.empresaId,
      anio: widget.ejercicio.anio,
      opcion: sonPropios ? null : _agrupacion,
      propios: sonPropios ? _filas : null,
    );
  }
}

/// Un rango propio: desde qué mes y hasta cuál, los dos incluidos.
class _Fila extends StatelessWidget {
  const _Fila({
    required this.periodo,
    required this.alCambiar,
    required this.alQuitar,
  });

  final Periodo periodo;
  final ValueChanged<Periodo> alCambiar;

  /// Null en la única fila: sin períodos no hay nada que guardar.
  final VoidCallback? alQuitar;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: _separacion,
      children: [
        Expanded(child: _Mes('Desde', periodo.desde, _conDesde)),
        Expanded(child: _Mes('Hasta', periodo.hasta, _conHasta)),
        IconButton(
          tooltip: 'Quitar el período',
          onPressed: alQuitar,
          icon: const Icon(Symbols.close),
        ),
      ],
    );
  }

  void _conDesde(int mes) => alCambiar((desde: mes, hasta: periodo.hasta));

  void _conHasta(int mes) => alCambiar((desde: periodo.desde, hasta: mes));
}

class _Mes extends StatelessWidget {
  const _Mes(this.rotulo, this.mes, this.alElegir);

  final String rotulo;
  final int mes;
  final ValueChanged<int> alElegir;

  @override
  Widget build(BuildContext context) => CampoDelDialogo(
    rotulo: rotulo,
    child: ListaDelDialogo<int>(
      valor: mes,
      opciones: _meses,
      alElegir: alElegir,
    ),
  );
}
