import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/fechas/meses.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/lineas_a_mano_api.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/campos_del_ajuste.dart';

const _separacion = 12.0;
const _separacionCorta = 4.0;
const _anchoDelMes = 135.0;
const _meses = 12;

const _formasDeCapturar = {false: 'Total del año', true: 'Mes por mes'};
const _pistasDeLaForma = {
  false:
      'El sistema reparte el total parejo en los 12 meses, sin perder ni '
      'inventar un centavo.',
  true: 'Cada mes queda como lo escribas; un mes en blanco va en cero.',
};
const _pistaDelCompartido =
    'En un gasto compartido, el responsable es el dueño del genérico. Al '
    'aprobarse, la regla del genérico reparte la línea entre las áreas.';

/// Lo que se elige de una línea nueva; null mientras no se elige.
typedef EleccionDeLaLinea = ({
  String? cuenta,
  bool esCompartido,
  String? generico,
  String? areaId,
});

const EleccionDeLaLinea sinElegir = (
  cuenta: null,
  esCompartido: false,
  generico: null,
  areaId: null,
);

/// Cada opción con su código delante, como se lee en el catálogo.
Map<String, String> _conCodigo<T>(
  Map<String, T> opciones,
  String Function(T) nombre,
) => {
  for (final MapEntry(:key, :value) in opciones.entries)
    key: '$key · ${nombre(value)}',
};

/// Cómo cambia la elección con cada lista.
extension _Cambios on EleccionDeLaLinea {
  /// Otra cuenta puede no repartirse: el genérico se elige de nuevo.
  EleccionDeLaLinea conCuenta(String cuenta) =>
      (cuenta: cuenta, esCompartido: false, generico: null, areaId: areaId);

  EleccionDeLaLinea conCompartido({required bool esCompartido}) => (
    cuenta: cuenta,
    esCompartido: esCompartido,
    generico: null,
    areaId: areaId,
  );

  /// El genérico trae a su dueño como responsable (D9).
  EleccionDeLaLinea conGenerico(String generico, {required String dueno}) =>
      (cuenta: cuenta, esCompartido: true, generico: generico, areaId: dueno);

  EleccionDeLaLinea conArea(String area) => (
    cuenta: cuenta,
    esCompartido: esCompartido,
    generico: generico,
    areaId: area,
  );
}

/// La cuenta, la descripción, el genérico si es un gasto compartido y el
/// responsable de una línea nueva (D6 y D29).
class CamposDeLaLinea extends StatelessWidget {
  const CamposDeLaLinea({
    required this.opciones,
    required this.eleccion,
    required this.descripcion,
    required this.alElegir,
    required this.alCambiar,
    super.key,
  });

  final OpcionesDeLaLinea opciones;
  final EleccionDeLaLinea eleccion;
  final TextEditingController descripcion;
  final ValueChanged<EleccionDeLaLinea> alElegir;
  final VoidCallback alCambiar;

  @override
  Widget build(BuildContext context) {
    final e = eleccion;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: _separacion,
      children: [
        _Lista(
          'Cuenta de detalle',
          valor: e.cuenta,
          opciones: _conCodigo(opciones.cuentas, (c) => c.nombre),
          pista: 'Elige una cuenta',
          alElegir: (cuenta) => alElegir(e.conCuenta(cuenta)),
        ),
        _Descripcion(descripcion, alCambiar: alCambiar),
        if (opciones.cuentas[e.cuenta]?.seReparte ?? false)
          _Compartido(opciones.genericos, eleccion: e, alElegir: alElegir),
        _Lista(
          'Responsable',
          valor: e.areaId,
          opciones: opciones.areas,
          pista: 'Elige un área',
          alElegir: (area) => alElegir(e.conArea(area)),
        ),
      ],
    );
  }
}

class _Lista extends StatelessWidget {
  const _Lista(
    this.rotulo, {
    required this.valor,
    required this.opciones,
    required this.pista,
    required this.alElegir,
  });

  final String rotulo;
  final String? valor;
  final Map<String, String> opciones;
  final String pista;
  final ValueChanged<String> alElegir;

  @override
  Widget build(BuildContext context) => CampoDelDialogo(
    rotulo: rotulo,
    child: ListaDelDialogo<String>(
      valor: valor,
      opciones: opciones,
      pista: pista,
      alElegir: alElegir,
    ),
  );
}

class _Descripcion extends StatelessWidget {
  const _Descripcion(this.descripcion, {required this.alCambiar});

  final TextEditingController descripcion;
  final VoidCallback alCambiar;

  @override
  Widget build(BuildContext context) => CampoDelDialogo(
    rotulo: 'Línea de detalle',
    child: TextField(
      controller: descripcion,
      style: TipografiaMaat.celda,
      decoration: decoracionDelDialogo(context),
      onChanged: (_) => alCambiar(),
    ),
  );
}

/// Si es un gasto compartido y de qué genérico. El responsable que trae el
/// genérico se puede cambiar: si vale lo dice la API.
class _Compartido extends StatelessWidget {
  const _Compartido(
    this.genericos, {
    required this.eleccion,
    required this.alElegir,
  });

  final Map<String, ({String nombre, String areaId})> genericos;
  final EleccionDeLaLinea eleccion;
  final ValueChanged<EleccionDeLaLinea> alElegir;

  @override
  Widget build(BuildContext context) {
    final e = eleccion;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: _separacionCorta,
      children: [
        CheckboxListTile(
          value: e.esCompartido,
          title: const Text('Es un gasto compartido'),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          onChanged: (marcado) =>
              alElegir(e.conCompartido(esCompartido: marcado!)),
        ),
        if (e.esCompartido) ...[
          _Lista(
            'Genérico',
            valor: e.generico,
            opciones: _conCodigo(genericos, (g) => g.nombre),
            pista: 'Elige un genérico',
            alElegir: (generico) => alElegir(
              e.conGenerico(generico, dueno: genericos[generico]!.areaId),
            ),
          ),
          const _Nota(_pistaDelCompartido),
        ],
      ],
    );
  }
}

/// El total del año o los 12 meses de una línea nueva (D56).
class MontosDeLaLinea extends StatelessWidget {
  const MontosDeLaLinea({
    required this.esPorMes,
    required this.total,
    required this.meses,
    required this.alElegir,
    required this.alCambiar,
    super.key,
  });

  final bool esPorMes;
  final TextEditingController total;
  final List<TextEditingController> meses;
  final ValueChanged<bool> alElegir;
  final VoidCallback alCambiar;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: _separacion,
      children: [
        SegmentadoDelDialogo<bool>(
          valor: esPorMes,
          opciones: _formasDeCapturar,
          alElegir: alElegir,
        ),
        if (esPorMes)
          DoceMeses(meses, alCambiar: alCambiar)
        else
          CampoDelDialogo(
            rotulo: 'Total del año (L)',
            child: CampoDeMonto(total, alCambiar: alCambiar),
          ),
        _Nota(_pistasDeLaForma[esPorMes]!),
      ],
    );
  }
}

class _Nota extends StatelessWidget {
  const _Nota(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Text(
    texto,
    style: TipografiaMaat.nota.copyWith(color: context.tokens.tenue),
  );
}

/// Los 12 meses de una línea, de cuatro en cuatro.
class DoceMeses extends StatelessWidget {
  const DoceMeses(this.meses, {required this.alCambiar, super.key});

  final List<TextEditingController> meses;
  final VoidCallback alCambiar;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: _separacion,
    runSpacing: _separacion,
    children: [
      for (var mes = 1; mes <= _meses; mes++)
        SizedBox(
          width: _anchoDelMes,
          child: CampoDelDialogo(
            rotulo: nombreConMayuscula(mes),
            child: CampoDeMonto(meses[mes - 1], alCambiar: alCambiar),
          ),
        ),
    ],
  );
}
