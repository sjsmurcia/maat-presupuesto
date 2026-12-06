import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
import 'package:maat_presupuesto/features/tablero/presentacion/meses.dart';
import 'package:maat_presupuesto/features/tablero/presentacion/tabla_del_tablero.dart';

const _separacion = 12.0;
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

class _Tablero extends ConsumerWidget {
  const _Tablero(this.empresa);

  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!empresa.tienePermiso('tablero.ver')) return const EstadoSinPermiso();
    final anio = empresa.ejercicioActual;
    if (anio == null) return const EstadoSinEjercicio();
    // Sin mes abierto, los 12 meses del ejercicio ya se cerraron.
    final mes = empresa.mesAbierto ?? DateTime.monthsPerYear;
    final consulta = (empresa: empresa.id, anio: anio, mes: mes);
    final tablero = ref.watch(tableroProvider(consulta));
    final area = tablero.value?.areas.firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Cabecera(consulta, estaCerrado: tablero.value?.estaCerrado),
        Expanded(
          child: _Cuerpo(consulta, tablero: tablero, area: area),
        ),
      ],
    );
  }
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
      AsyncData(:final value) when area != null && area.cuentas.isNotEmpty =>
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

class _Cabecera extends StatelessWidget {
  const _Cabecera(this.consulta, {required this.estaCerrado});

  final ConsultaDelTablero consulta;

  /// Null mientras el mes no ha cargado.
  final bool? estaCerrado;

  @override
  Widget build(BuildContext context) {
    final estado = _estadosDelMes[estaCerrado];
    final mes = '${nombreDelMes(consulta.mes)} ${consulta.anio}'.toUpperCase();
    return MaatCabecera(
      titulo: 'Tablero por área',
      estado: estado == null
          ? null
          : MaatChip.conTexto('$mes · ${estado.$1}', estado.$2),
    );
  }
}

class _ConDatos extends StatelessWidget {
  const _ConDatos(this.tablero, this.area);

  final Tablero tablero;
  final AreaDelTablero area;

  @override
  Widget build(BuildContext context) {
    final mes = nombreDelMes(tablero.meses[Rango.mes]!.hasta);
    return SingleChildScrollView(
      padding: _rellenoDelContenido,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: _separacion,
        children: [
          if (!tablero.estaCerrado)
            MaatBanner(
              tono: TonoDeBanner.contexto,
              mensaje:
                  '$mes está abierto: sus cifras se recalculan con cada '
                  'carga del real y con cada cambio de regla, y se fijan al '
                  'cerrar. Los meses cerrados salen de su foto del cierre.',
            ),
          TablaDelTablero(
            meses: tablero.meses,
            cuentas: area.cuentas,
            totales: area.totales,
          ),
          Text(
            _nota,
            style: TipografiaMaat.nota.copyWith(color: context.tokens.tenue),
          ),
        ],
      ),
    );
  }
}
