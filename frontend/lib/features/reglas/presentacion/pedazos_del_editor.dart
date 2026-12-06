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
const _anchoDelAlcance = 210.0;
const _anchoDelDestinoNuevo = 260.0;
const _sangria = EdgeInsets.only(left: _anchoDeLaLetra + _separacion);
const _formas = {false: 'Entero a un centro', true: 'Por una base'};
const _alcances = {true: 'Toda la base', false: 'Solo algunos destinos'};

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

/// Cada lista lleva la letra del pedazo en su clave (`A-forma`, `B-base`),
/// para distinguirla de la misma lista en otro pedazo.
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: _separacion,
      children: [
        Row(
          spacing: _separacion,
          children: [
            SizedBox(width: _anchoDeLaLetra, child: _Letra(letra)),
            SizedBox(width: _anchoDelPorcentaje, child: _porcentaje(context)),
            Expanded(child: _forma()),
            IconButton(
              onPressed: alQuitar,
              tooltip: 'Quitar este pedazo',
              icon: const Icon(Symbols.close),
            ),
          ],
        ),
        Padding(padding: _sangria, child: _destino()),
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

  Widget _forma() => ListaDelDialogo<bool>(
    key: ValueKey('$letra-forma'),
    valor: pedazo.esPorBase,
    opciones: _formas,
    alElegir: (esPorBase) {
      pedazo.esPorBase = esPorBase;
      alCambiar();
    },
  );

  Widget _destino() => pedazo.esPorBase
      ? _PorUnaBase(
          pedazo,
          letra: letra,
          opciones: opciones,
          alCambiar: alCambiar,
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

class _PorUnaBase extends StatelessWidget {
  const _PorUnaBase(
    this.pedazo, {
    required this.letra,
    required this.opciones,
    required this.alCambiar,
  });

  final PedazoEnEdicion pedazo;
  final String letra;
  final OpcionesDelPedazo opciones;
  final VoidCallback alCambiar;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: _separacion,
      children: [
        Row(
          spacing: _separacion,
          children: [
            Expanded(child: _base()),
            SizedBox(width: _anchoDelAlcance, child: _alcance()),
          ],
        ),
        if (!pedazo.todaLaBase)
          _Destinos(
            pedazo,
            letra: letra,
            centros: opciones.centros,
            alCambiar: alCambiar,
          ),
      ],
    );
  }

  Widget _base() => ListaDelDialogo<String>(
    key: ValueKey('$letra-base'),
    valor: pedazo.baseId,
    opciones: opciones.bases,
    pista: 'Elige la base',
    alElegir: (baseId) {
      pedazo.baseId = baseId;
      alCambiar();
    },
  );

  Widget _alcance() => ListaDelDialogo<bool>(
    key: ValueKey('$letra-alcance'),
    valor: pedazo.todaLaBase,
    opciones: _alcances,
    alElegir: (todaLaBase) {
      pedazo.todaLaBase = todaLaBase;
      alCambiar();
    },
  );
}

/// Los destinos elegidos, que se quitan con su cruz, y la lista para sumar
/// otro de los centros que reciben.
class _Destinos extends StatelessWidget {
  const _Destinos(
    this.pedazo, {
    required this.letra,
    required this.centros,
    required this.alCambiar,
  });

  final PedazoEnEdicion pedazo;
  final String letra;
  final Map<String, String> centros;
  final VoidCallback alCambiar;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: _separacion,
      runSpacing: _separacion,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final destino in pedazo.destinos) _chip(destino),
        SizedBox(width: _anchoDelDestinoNuevo, child: _destinoNuevo()),
      ],
    );
  }

  Widget _chip(String destino) => InputChip(
    label: Text(destino, style: TipografiaMaat.codigo),
    deleteButtonTooltipMessage: 'Quitar $destino',
    onDeleted: () {
      pedazo.destinos.remove(destino);
      alCambiar();
    },
  );

  Widget _destinoNuevo() => ListaDelDialogo<String>(
    key: ValueKey('$letra-destino'),
    valor: null,
    opciones: {
      for (final MapEntry(:key, :value) in centros.entries)
        if (!pedazo.destinos.contains(key)) key: value,
    },
    pista: 'Agregar un destino',
    alElegir: (destino) {
      pedazo.destinos.add(destino);
      alCambiar();
    },
  );
}
