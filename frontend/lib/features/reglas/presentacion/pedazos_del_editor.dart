import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/reglas/datos/regla.dart';
import 'package:maat_presupuesto/features/reglas/presentacion/tramos_de_la_version.dart';
import 'package:material_symbols_icons/symbols.dart';

const _separacion = 8.0;
const _anchoDeLaLetra = 18.0;
const _anchoDelPorcentaje = 90.0;

/// Un pedazo mientras se edita: su porcentaje como se teclea y a dónde va,
/// entero a un centro o por una base, toda o algunos destinos (D43 y D80).
class PedazoEnEdicion {
  PedazoEnEdicion({
    String porcentaje = '',
    this.centro,
    this.baseId,
    this.todaLaBase = true,
    Iterable<String> destinos = const [],
  }) : porcentaje = TextEditingController(text: porcentaje),
       esPorBase = baseId != null,
       destinos = [...destinos];

  PedazoEnEdicion.copiaDe(Pedazo pedazo)
    : this(
        porcentaje: pedazo.porcentaje,
        centro: pedazo.centro,
        baseId: pedazo.baseId,
        todaLaBase: pedazo.baseId == null || pedazo.todaLaBase,
        destinos: pedazo.destinos,
      );

  final TextEditingController porcentaje;
  bool esPorBase;
  String? centro;
  String? baseId;
  bool todaLaBase;
  final List<String> destinos;

  /// Sin porcentaje, o sin el centro o la base de su forma, no hay nada que
  /// mandar. Lo demás lo revisa la API al guardar.
  bool get estaCompleto =>
      porcentaje.text.isNotEmpty &&
      (esPorBase ? baseId != null : centro != null);

  Pedazo aPedazo() => esPorBase
      ? Pedazo(
          porcentaje: porcentaje.text,
          baseId: baseId,
          todaLaBase: todaLaBase,
          destinos: todaLaBase ? const [] : [...destinos],
        )
      : Pedazo(porcentaje: porcentaje.text, centro: centro);

  void dispose() => porcentaje.dispose();
}

/// Entre qué se elige: los centros que reciben y las bases, cada id con el
/// texto que se ve.
typedef OpcionesDelPedazo = ({
  Map<String, String> centros,
  Map<String, String> bases,
});

/// El tramo 2 del editor: lo que queda, en pedazos por porcentaje, y
/// «Agregar un pedazo» al pie.
class PedazosDelEditor extends StatelessWidget {
  const PedazosDelEditor({
    required this.pedazos,
    required this.opciones,
    required this.alAgregar,
    required this.alQuitar,
    required this.alCambiar,
    super.key,
  });

  final List<PedazoEnEdicion> pedazos;
  final OpcionesDelPedazo opciones;
  final VoidCallback alAgregar;
  final ValueChanged<PedazoEnEdicion> alQuitar;

  /// Se llama al escribir un porcentaje o al elegir algo de un pedazo.
  final VoidCallback alCambiar;

  @override
  Widget build(BuildContext context) {
    return MarcoDelTramo(tituloDeLosPedazos, [
      for (final (indice, pedazo) in pedazos.indexed)
        _BloqueDelPedazo(
          pedazo,
          letra: letraDelPedazo(indice),
          opciones: opciones,
          alQuitar: () => alQuitar(pedazo),
          alCambiar: alCambiar,
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: alAgregar,
          icon: const Icon(Symbols.add),
          label: const Text('Agregar un pedazo'),
        ),
      ),
    ]);
  }
}

/// Sus campos llevan la letra del pedazo en su clave (`A-porcentaje`,
/// `B-centro`), para distinguirlos de los de otro pedazo.
class _BloqueDelPedazo extends StatelessWidget {
  const _BloqueDelPedazo(
    this.pedazo, {
    required this.letra,
    required this.opciones,
    required this.alQuitar,
    required this.alCambiar,
  });

  final PedazoEnEdicion pedazo;
  final String letra;
  final OpcionesDelPedazo opciones;
  final VoidCallback alQuitar;
  final VoidCallback alCambiar;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: _separacion,
      children: [
        SizedBox(width: _anchoDeLaLetra, child: _Letra(letra)),
        SizedBox(width: _anchoDelPorcentaje, child: _porcentaje(context)),
        Expanded(child: _destino()),
        IconButton(
          onPressed: alQuitar,
          tooltip: 'Quitar este pedazo',
          icon: const Icon(Symbols.close),
        ),
      ],
    );
  }

  Widget _porcentaje(BuildContext context) => TextField(
    key: ValueKey('$letra-porcentaje'),
    controller: pedazo.porcentaje,
    textAlign: TextAlign.end,
    style: TipografiaMaat.monto,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9.]'))],
    decoration: decoracionDelDialogo(
      context,
    ).copyWith(hintText: '0', suffixText: '%'),
    onChanged: (_) => alCambiar(),
  );

  /// Uno por una base se ve en palabras, como en el detalle de la regla.
  Widget _destino() => pedazo.esPorBase
      ? Text(
          describirPedazo(pedazo.aPedazo(), opciones.bases),
          style: TipografiaMaat.celda,
        )
      : ListaDelDialogo<String>(
          key: ValueKey('$letra-centro'),
          valor: pedazo.centro,
          opciones: opciones.centros,
          pista: 'Elige el centro',
          alElegir: (centro) {
            pedazo.centro = centro;
            alCambiar();
          },
        );
}

class _Letra extends StatelessWidget {
  const _Letra(this.letra);

  final String letra;

  @override
  Widget build(BuildContext context) {
    return Text(
      letra,
      style: TipografiaMaat.codigo.copyWith(color: context.tokens.tenue),
    );
  }
}
