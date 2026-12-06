import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/fechas/meses.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/accion_atenuable.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/maat_chip.dart';
import 'package:maat_presupuesto/features/reglas/aplicacion/reglas_provider.dart';
import 'package:maat_presupuesto/features/reglas/datos/regla.dart';
import 'package:maat_presupuesto/features/reglas/presentacion/caja_elegible.dart';
import 'package:maat_presupuesto/features/reglas/presentacion/textos.dart';
import 'package:maat_presupuesto/features/reglas/presentacion/tramos_de_la_version.dart';
import 'package:material_symbols_icons/symbols.dart';

const _relleno = EdgeInsets.fromLTRB(24, 16, 24, 24);
const _separacion = 12.0;
const _separacionDelTitulo = 3.0;
const _altoDeLaVersion = 30.0;
const _estiloTitulo = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
const _estiloExplicacion = TextStyle(fontSize: 12.5);

const Map<bool, (String, TonoDeChip)> _chipPorReemplazo = {
  false: ('VIGENTE', TonoDeChip.cuadra),
  true: ('REEMPLAZADA', TonoDeChip.inmutable),
};

/// La regla de un gasto: sus versiones y los tramos de la que se mira.
/// Empieza en la vigente más nueva, la del mes más alto.
class DetalleDeRegla extends StatefulWidget {
  const DetalleDeRegla({
    required this.regla,
    required this.nombresDeBases,
    required this.alCrearVersion,
    super.key,
  });

  final ReglaDeUnGasto regla;
  final Map<String, String> nombresDeBases;

  /// Abre el editor con una copia de la versión que se mira; sin él,
  /// «Nueva versión» se ve atenuada.
  final ValueChanged<VersionDeRegla>? alCrearVersion;

  @override
  State<DetalleDeRegla> createState() => _DetalleDeReglaState();
}

class _DetalleDeReglaState extends State<DetalleDeRegla> {
  late VersionDeRegla _version =
      widget.regla.vigentes.lastOrNull ?? widget.regla.versiones.first;

  @override
  Widget build(BuildContext context) {
    final reemplazada = _version.reemplazadaEn;
    final alCrearVersion = widget.alCrearVersion;
    return SingleChildScrollView(
      padding: _relleno,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: _separacion,
        children: [
          _Encabezado(widget.regla),
          _Versiones(
            versiones: widget.regla.versiones,
            elegida: _version,
            alElegir: (version) => setState(() => _version = version),
            alCrearVersion: alCrearVersion == null
                ? null
                : () => alCrearVersion(_version),
          ),
          if (reemplazada != null) _AvisoDeReemplazo(reemplazada),
          _Autoria(_version),
          TramosDeLaVersion(
            version: _version,
            nombresDeBases: widget.nombresDeBases,
          ),
          const _Nota(),
        ],
      ),
    );
  }
}

class _Encabezado extends StatelessWidget {
  const _Encabezado(this.regla);

  final ReglaDeUnGasto regla;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: _separacionDelTitulo,
      children: [
        Text(
          'Regla del gasto ${regla.cuenta} en ${regla.generico}',
          style: _estiloTitulo,
        ),
        Text(
          'Reparte el gasto ${regla.cuenta} que cae en el genérico '
          '${regla.generico}. Cada versión vale desde su mes hasta la '
          'siguiente, y los meses cerrados no cambian.',
          style: _estiloExplicacion.copyWith(color: context.tokens.tenue),
        ),
      ],
    );
  }
}

class _Versiones extends StatelessWidget {
  const _Versiones({
    required this.versiones,
    required this.elegida,
    required this.alElegir,
    required this.alCrearVersion,
  });

  final List<VersionDeRegla> versiones;
  final VersionDeRegla elegida;
  final ValueChanged<VersionDeRegla> alElegir;
  final VoidCallback? alCrearVersion;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: _separacion,
      runSpacing: _separacion,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'VERSIONES',
          style: TipografiaMaat.encabezado.copyWith(
            color: context.tokens.tenue,
          ),
        ),
        for (final version in versiones) _caja(version),
        AccionAtenuable(
          texto: 'Nueva versión',
          icono: Symbols.add,
          alto: _altoDeLaVersion,
          alTocar: alCrearVersion,
        ),
      ],
    );
  }

  Widget _caja(VersionDeRegla version) => CajaElegible(
    alto: _altoDeLaVersion,
    esElegida: version.id == elegida.id,
    alTocar: () => alElegir(version),
    piezas: [
      Text('desde ${nombreDelMes(version.mesDesde)}'),
      _ChipDeLaVersion(version),
    ],
  );
}

class _ChipDeLaVersion extends StatelessWidget {
  const _ChipDeLaVersion(this.version);

  final VersionDeRegla version;

  @override
  Widget build(BuildContext context) {
    final (texto, tono) = _chipPorReemplazo[version.estaReemplazada]!;
    return MaatChip.conTexto(texto, tono);
  }
}

class _AvisoDeReemplazo extends StatelessWidget {
  const _AvisoDeReemplazo(this.reemplazada);

  final DateTime reemplazada;

  @override
  Widget build(BuildContext context) {
    return MaatBanner(
      tono: TonoDeBanner.contexto,
      mensaje:
          'Esta versión quedó reemplazada el ${formatearFecha(reemplazada)} '
          'por otra del mismo mes: ya no reparte y se guarda para '
          'consultarla.',
    );
  }
}

class _Autoria extends StatelessWidget {
  const _Autoria(this.version);

  final VersionDeRegla version;

  @override
  Widget build(BuildContext context) {
    return Text(
      'Creada por ${version.creadaPor ?? '—'} el '
      '${formatearFecha(version.creadaEn)}',
      style: _estiloExplicacion.copyWith(color: context.tokens.tenue),
    );
  }
}

class _Nota extends StatelessWidget {
  const _Nota();

  @override
  Widget build(BuildContext context) {
    return Text(
      'Primero los montos fijos; lo que queda se parte en pedazos por '
      'porcentaje, que suman 100 %, y cada pedazo va entero a un centro o se '
      'reparte según una base. Si un centro recibe en los dos tramos, sus '
      'partes se suman. La misma regla reparte el presupuesto de la cuenta y '
      'lo real de cada cierre.',
      style: TipografiaMaat.nota.copyWith(color: context.tokens.tenue),
    );
  }
}
