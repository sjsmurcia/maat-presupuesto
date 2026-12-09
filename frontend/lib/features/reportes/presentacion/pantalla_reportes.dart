import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/arbol/ordenar_en_arbol.dart';
import 'package:maat_presupuesto/core/fechas/meses.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/con_empresa.dart';
import 'package:maat_presupuesto/core/widgets/filtro_de_cabecera.dart';
import 'package:maat_presupuesto/core/widgets/maat_cabecera.dart';
import 'package:maat_presupuesto/core/widgets/maat_chip.dart';
import 'package:maat_presupuesto/features/reportes/aplicacion/reportes_provider.dart';
import 'package:maat_presupuesto/features/reportes/datos/ejecucion_por_area.dart';
import 'package:maat_presupuesto/features/reportes/datos/reportes_api.dart';
import 'package:maat_presupuesto/features/reportes/presentacion/estados_de_los_reportes.dart';
import 'package:maat_presupuesto/features/reportes/presentacion/grafica_de_la_serie.dart';
import 'package:maat_presupuesto/features/reportes/presentacion/mayores_variaciones.dart';
import 'package:maat_presupuesto/features/reportes/presentacion/resumen_del_acumulado.dart';
import 'package:maat_presupuesto/features/reportes/presentacion/tabla_de_cuentas.dart';

const _separacion = 20.0;
const _anchoDelArea = 230.0;
const _anchoDeLaNaturaleza = 130.0;
const _anchoDelMes = 150.0;
const _sangriaPorNivel = '    ';
const _rellenoDelContenido = EdgeInsets.fromLTRB(
  MedidasMaat.margenLateral,
  0,
  MedidasMaat.margenLateral,
  MedidasMaat.margenLateral,
);

const Map<bool, (String, TonoDeChip)> _estadosDelMes = {
  false: ('ABIERTO', TonoDeChip.cuadra),
  true: ('CERRADO', TonoDeChip.inmutable),
};

const Map<String, String> _nombresDeNaturaleza = {
  'INGRESO': 'Ingresos',
  'COSTO': 'Costos',
  'GASTO': 'Gastos',
};

const _nota =
    'El presupuesto controla, no bloquea: un sobregiro se ve aquí y lo '
    'explica el responsable. «Presup.» es el vigente: el original más los '
    'ajustes. Un área se ve con sus sub-áreas. En una cuenta de ingreso se '
    'lee al revés: cobrar de más es bueno.';

/// La ejecución de un área contra su presupuesto, de enero al mes elegido
/// (D136).
class PantallaReportes extends StatelessWidget {
  const PantallaReportes({super.key});

  @override
  Widget build(BuildContext context) {
    return const ConEmpresa(pantalla: _Reportes.new);
  }
}

class _Reportes extends ConsumerStatefulWidget {
  const _Reportes(this.empresa);

  final EmpresaElegida empresa;

  @override
  ConsumerState<_Reportes> createState() => _EstadoDeLosReportes();
}

class _EstadoDeLosReportes extends ConsumerState<_Reportes> {
  /// Null hasta que se eligen: el último mes, la primera área con algo y su
  /// primera naturaleza.
  int? _mes;
  String? _areaId;
  String? _naturaleza;

  /// Mientras carga otra área, el filtro sigue con las que ya llegaron.
  List<AreaDelReporte> _areas = const [];

  @override
  Widget build(BuildContext context) {
    final empresa = widget.empresa;
    if (!empresa.tienePermiso('reportes.ver')) return const EstadoSinPermiso();
    final anio = empresa.ejercicioActual;
    if (anio == null) return const EstadoSinEjercicio();
    final consulta = (
      empresa: empresa.id,
      anio: anio,
      mes: _mes ?? _ultimo,
      areaId: _areaId,
    );
    final reporte = ref.watch(ejecucionPorAreaProvider(consulta));
    _areas = reporte.value?.areas ?? _areas;
    final naturaleza = _naturalezaElegida(reporte.value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Cabecera(
          consulta,
          estaCerrado: reporte.value?.estaCerrado,
          filtros: _filtros(consulta, reporte.value, naturaleza),
        ),
        Expanded(child: _Cuerpo(consulta, reporte, naturaleza)),
      ],
    );
  }

  /// Sin mes abierto, los 12 meses del ejercicio ya se cerraron (D105).
  int get _ultimo => widget.empresa.mesAbierto ?? DateTime.monthsPerYear;

  NaturalezaDelReporte? _naturalezaElegida(EjecucionPorArea? reporte) {
    final bloques = reporte?.naturalezas ?? const <NaturalezaDelReporte>[];
    return bloques.where((b) => b.naturaleza == _naturaleza).firstOrNull ??
        bloques.firstOrNull;
  }

  /// Cambiar de área o de mes pide otro reporte; cambiar de naturaleza no.
  List<Widget> _filtros(
    ConsultaDelReporte consulta,
    EjecucionPorArea? reporte,
    NaturalezaDelReporte? naturaleza,
  ) => [
    FiltroDeCabecera<String>(
      rotulo: 'Área',
      ancho: _anchoDelArea,
      valor: reporte?.areaId ?? _areaId,
      opciones: _opcionesDeArea(_areas),
      alElegir: (id) => setState(() => _areaId = id),
    ),
    FiltroDeCabecera<String>(
      rotulo: 'Naturaleza',
      ancho: _anchoDeLaNaturaleza,
      valor: naturaleza?.naturaleza,
      opciones: {
        for (final bloque in reporte?.naturalezas ?? <NaturalezaDelReporte>[])
          bloque.naturaleza: _nombresDeNaturaleza[bloque.naturaleza]!,
      },
      alElegir: (elegida) => setState(() => _naturaleza = elegida),
    ),
    FiltroDeCabecera<int>(
      rotulo: 'Hasta',
      ancho: _anchoDelMes,
      valor: consulta.mes,
      opciones: {
        for (var mes = _ultimo; mes >= 1; mes--)
          mes: '${nombreConMayuscula(mes)} ${consulta.anio}',
      },
      alElegir: (mes) => setState(() => _mes = mes),
    ),
  ];
}

/// Cada sub-área va debajo de la suya, con sangría (D109).
Map<String, String> _opcionesDeArea(List<AreaDelReporte> areas) => {
  for (final (:elemento, :nivel) in ordenarEnArbol(
    areas,
    clave: (area) => area.id,
    superior: (area) => area.areaSuperiorId,
  ))
    elemento.id: '${_sangriaPorNivel * nivel}${elemento.nombre}',
};

class _Cabecera extends StatelessWidget {
  const _Cabecera(
    this.consulta, {
    required this.estaCerrado,
    required this.filtros,
  });

  final ConsultaDelReporte consulta;

  /// Null mientras el reporte no ha cargado.
  final bool? estaCerrado;
  final List<Widget> filtros;

  @override
  Widget build(BuildContext context) {
    final estado = _estadosDelMes[estaCerrado];
    final mes = mesYAnio(consulta.mes, consulta.anio).toUpperCase();
    return MaatCabecera(
      titulo: 'Ejecución por área',
      estado: estado == null
          ? null
          : MaatChip.conTexto('$mes · ${estado.$1}', estado.$2),
      filtros: filtros,
    );
  }
}

class _Cuerpo extends ConsumerWidget {
  const _Cuerpo(this.consulta, this.reporte, this.naturaleza);

  final ConsultaDelReporte consulta;
  final AsyncValue<EjecucionPorArea> reporte;

  /// Null cuando el área no tiene nada que comparar.
  final NaturalezaDelReporte? naturaleza;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final naturaleza = this.naturaleza;
    return switch (reporte) {
      AsyncData() when naturaleza != null => _ConDatos(consulta, naturaleza),
      AsyncData() => EstadoVacio(anio: consulta.anio),
      AsyncError(:final error) => EstadoDeFallo(
        error,
        alReintentar: () => ref.invalidate(ejecucionPorAreaProvider(consulta)),
      ),
      _ => const Align(
        alignment: Alignment.topCenter,
        child: LinearProgressIndicator(),
      ),
    };
  }
}

class _ConDatos extends StatelessWidget {
  const _ConDatos(this.consulta, this.naturaleza);

  final ConsultaDelReporte consulta;
  final NaturalezaDelReporte naturaleza;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: _rellenoDelContenido,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: _separacion,
        children: [
          ResumenDelAcumulado(naturaleza.total, mes: consulta.mes),
          GraficaDeLaSerie(naturaleza.serie),
          MayoresVariaciones(
            naturaleza.mayoresVariaciones,
            mes: consulta.mes,
          ),
          TablaDeCuentas(naturaleza.cuentas, mes: consulta.mes),
          Text(
            _nota,
            style: TipografiaMaat.nota.copyWith(color: context.tokens.tenue),
          ),
        ],
      ),
    );
  }
}
