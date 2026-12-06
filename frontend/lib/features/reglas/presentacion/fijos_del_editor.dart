import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/reglas/presentacion/tramos_de_la_version.dart';
import 'package:material_symbols_icons/symbols.dart';

const _separacion = 8.0;
const _anchoDelMonto = 150.0;

/// Un monto fijo mientras se escribe: el centro elegido (null en uno nuevo)
/// y el monto como se teclea. Lo revisa la API al guardar.
class FijoEnEdicion {
  FijoEnEdicion({this.centro, String monto = ''})
    : monto = TextEditingController(text: monto);

  String? centro;
  final TextEditingController monto;

  /// Sin centro o sin monto no hay nada que mandar.
  bool get estaCompleto => centro != null && monto.text.isNotEmpty;

  void dispose() => monto.dispose();
}

/// El tramo 1 del editor: los montos fijos al mes (D78), cada uno con su
/// centro y su monto, y «Agregar un monto fijo» al pie.
class FijosDelEditor extends StatelessWidget {
  const FijosDelEditor({
    required this.fijos,
    required this.receptores,
    required this.alAgregar,
    required this.alQuitar,
    required this.alCambiar,
    super.key,
  });

  final List<FijoEnEdicion> fijos;

  /// Los centros que pueden recibir, cada código con el texto que se ve.
  final Map<String, String> receptores;
  final VoidCallback alAgregar;
  final ValueChanged<FijoEnEdicion> alQuitar;

  /// Se llama al elegir un centro o al escribir un monto.
  final VoidCallback alCambiar;

  @override
  Widget build(BuildContext context) {
    return MarcoDelTramo(tituloDeLosFijos, [
      for (final fijo in fijos)
        _FilaFija(
          fijo,
          receptores: receptores,
          alQuitar: () => alQuitar(fijo),
          alCambiar: alCambiar,
        ),
      if (fijos.isEmpty) const SinFijos(),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: alAgregar,
          icon: const Icon(Symbols.add),
          label: const Text('Agregar un monto fijo'),
        ),
      ),
    ]);
  }
}

class _FilaFija extends StatelessWidget {
  const _FilaFija(
    this.fijo, {
    required this.receptores,
    required this.alQuitar,
    required this.alCambiar,
  });

  final FijoEnEdicion fijo;
  final Map<String, String> receptores;
  final VoidCallback alQuitar;
  final VoidCallback alCambiar;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: _separacion,
      children: [
        Expanded(
          child: ListaDelDialogo<String>(
            valor: fijo.centro,
            opciones: _opciones,
            pista: 'Elige el centro',
            alElegir: (centro) {
              fijo.centro = centro;
              alCambiar();
            },
          ),
        ),
        SizedBox(width: _anchoDelMonto, child: _Monto(fijo, alCambiar)),
        IconButton(
          onPressed: alQuitar,
          tooltip: 'Quitar este monto fijo',
          icon: const Icon(Symbols.close),
        ),
      ],
    );
  }

  /// Un centro copiado que ya no recibe sigue en la lista, para que se vea:
  /// al guardar, la API lo rechaza nombrándolo (D86).
  Map<String, String> get _opciones {
    final centro = fijo.centro;
    final faltaElCopiado = centro != null && !receptores.containsKey(centro);
    return {if (faltaElCopiado) centro: centro, ...receptores};
  }
}

/// Solo cifras y el punto: el monto va a la API como se escribe.
class _Monto extends StatelessWidget {
  const _Monto(this.fijo, this.alCambiar);

  final FijoEnEdicion fijo;
  final VoidCallback alCambiar;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: fijo.monto,
      textAlign: TextAlign.end,
      style: TipografiaMaat.monto,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9.]'))],
      decoration: decoracionDelDialogo(context).copyWith(hintText: '0.00'),
      onChanged: (_) => alCambiar(),
    );
  }
}
