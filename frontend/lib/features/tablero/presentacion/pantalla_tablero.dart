import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/fechas/meses.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/con_empresa.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/maat_cabecera.dart';
import 'package:maat_presupuesto/core/widgets/maat_chip.dart';
import 'package:maat_presupuesto/features/tablero/aplicacion/tablero_provider.dart';
import 'package:maat_presupuesto/features/tablero/datos/tablero.dart';
import 'package:maat_presupuesto/features/tablero/datos/tablero_api.dart';
import 'package:maat_presupuesto/features/tablero/presentacion/estados_del_tablero.dart';
import 'package:maat_presupuesto/features/tablero/presentacion/filtro_de_cabecera.dart';
import 'package:maat_presupuesto/features/tablero/presentacion/tabla_del_tablero.dart';

const _separacion = 12.0;
const _anchoDelArea = 230.0;
const _anchoDelMes = 150.0;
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

const _nota =
    'El presupuesto controla, no bloquea: un sobregiro se ve aquí y lo '
    'explica el responsable, pero ningún gasto se rechazó por pasarse. '
    '«Presup.» es el vigente: el original más los ajustes. En una cuenta de '
    'ingreso se lee al revés: cobrar de más es bueno y cobrar de menos es lo '
    'que se explica.';

/// Lo ejecutado contra lo presupuestado de cada área, por cuenta (D19).
class PantallaTablero extends StatelessWidget {
  const PantallaTablero({super.key});

  @override
  Widget build(BuildContext context) {
    return const ConEmpresa(pantalla: _Tablero.new);
  }
}

class _Tablero extends ConsumerStatefulWidget {
  const _Tablero(this.empresa);

  final EmpresaElegida empresa;

  @override
  ConsumerState<_Tablero> createState() => _EstadoDelTablero();
}

class _EstadoDelTablero extends ConsumerState<_Tablero> {
  /// Null hasta que se eligen: el último mes y la primera área.
  int? _mes;
  String? _areaId;

  @override
  Widget build(BuildContext context) {
    final empresa = widget.empresa;
    if (!empresa.tienePermiso('tablero.ver')) return const EstadoSinPermiso();
    final anio = empresa.ejercicioActual;
    if (anio == null) return const EstadoSinEjercicio();
    final consulta = (empresa: empresa.id, anio: anio, mes: _mes ?? _ultimo);
    final tablero = ref.watch(tableroProvider(consulta));
    final areas = tablero.value?.areas ?? const <AreaDelTablero>[];
    final area =
        areas.where((area) => area.id == _areaId).firstOrNull ??
        areas.firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Cabecera(
          consulta,
          estaCerrado: tablero.value?.estaCerrado,
          filtros: _filtros(consulta, areas, area?.id),
        ),
        Expanded(
          child: _Cuerpo(consulta, tablero: tablero, area: area),
        ),
      ],
    );
  }

  /// Sin mes abierto, los 12 meses del ejercicio ya se cerraron (D105).
  int get _ultimo => widget.empresa.mesAbierto ?? DateTime.monthsPerYear;

  /// Cambiar de área no pide nada; cambiar de mes pide su tablero.
  List<Widget> _filtros(
    ConsultaDelTablero consulta,
    List<AreaDelTablero> areas,
    String? areaId,
  ) => [
    FiltroDeCabecera<String>(
      rotulo: 'Área',
      ancho: _anchoDelArea,
      valor: areaId,
      opciones: {for (final area in areas) area.id: area.nombre},
      alElegir: (id) => setState(() => _areaId = id),
    ),
    FiltroDeCabecera<int>(
      rotulo: 'Mes',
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

class _Cuerpo extends ConsumerWidget {
  const _Cuerpo(this.consulta, {required this.tablero, required this.area});

  final ConsultaDelTablero consulta;
  final AsyncValue<Tablero> tablero;
  final AreaDelTablero? area;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final area = this.area;
    return switch (tablero) {
      AsyncData(:final value) when area != null && _tieneQueComparar(area) =>
        _ConDatos(value, area),
      AsyncData() => EstadoVacio(anio: consulta.anio, area: area?.nombre),
      AsyncError(:final error) => EstadoDeFallo(
        error,
        alReintentar: () => ref.invalidate(tableroProvider(consulta)),
      ),
      _ => const Align(
        alignment: Alignment.topCenter,
        child: LinearProgressIndicator(),
      ),
    };
  }
}

/// Un área superior sin nada propio igual tiene su total con sus sub-áreas.
bool _tieneQueComparar(AreaDelTablero area) =>
    area.cuentas.isNotEmpty || area.totalesConSubAreas != null;

class _Cabecera extends StatelessWidget {
  const _Cabecera(
    this.consulta, {
    required this.estaCerrado,
    required this.filtros,
  });

  final ConsultaDelTablero consulta;

  /// Null mientras el mes no ha cargado.
  final bool? estaCerrado;
  final List<Widget> filtros;

  @override
  Widget build(BuildContext context) {
    final estado = _estadosDelMes[estaCerrado];
    final mes = mesYAnio(consulta.mes, consulta.anio).toUpperCase();
    return MaatCabecera(
      titulo: 'Tablero por área',
      estado: estado == null
          ? null
          : MaatChip.conTexto('$mes · ${estado.$1}', estado.$2),
      filtros: filtros,
    );
  }
}

class _ConDatos extends StatelessWidget {
  const _ConDatos(this.tablero, this.area);

  final Tablero tablero;
  final AreaDelTablero area;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: _rellenoDelContenido,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: _separacion,
        children: [
          if (!tablero.estaCerrado) _mesAbierto(),
          TablaDelTablero(
            meses: tablero.meses,
            cuentas: area.cuentas,
            totales: area.totales,
            avisos: area.avisos,
            totalesConSubAreas: area.totalesConSubAreas,
          ),
          Text(
            _nota,
            style: TipografiaMaat.nota.copyWith(color: context.tokens.tenue),
          ),
        ],
      ),
    );
  }

  /// Mientras el mes está abierto, nada de lo que se ve está guardado.
  MaatBanner _mesAbierto() {
    final mes = nombreConMayuscula(tablero.meses[Rango.mes]!.hasta);
    return MaatBanner(
      tono: TonoDeBanner.contexto,
      mensaje:
          '$mes está abierto: sus cifras se recalculan con cada carga del '
          'real y con cada cambio de regla, y se fijan al cerrar. Los meses '
          'cerrados salen de su foto del cierre.',
    );
  }
}
