import 'dart:async';

import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/arbol/ordenar_en_arbol.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/envio_del_dialogo.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/cuentas/datos/cuenta.dart';
import 'package:maat_presupuesto/features/cuentas/datos/cuenta_nueva.dart';

const _estiloTitulo = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);
const _separacion = 12.0;
const _anchoDelCodigo = 160.0;
const _nota =
    'Va debajo de una cuenta de grupo de su misma naturaleza. Una de detalle '
    'recibe montos y no tiene cuentas debajo. El código ya no cambia después.';

/// La cuenta superior de una cuenta de primer nivel, que no tiene.
const _sinSuperior = '';

// Las naturalezas de `presupuesto/cuentas.py`, con el nombre que se ve.
const Map<String, String> _naturalezas = {
  'ACTIVO': 'Activo',
  'PASIVO': 'Pasivo',
  'PATRIMONIO': 'Patrimonio',
  'INGRESO': 'Ingreso',
  'COSTO': 'Costo',
  'GASTO': 'Gasto',
};
const Map<bool, String> _detalleOGrupo = {
  true: 'De detalle',
  false: 'De grupo',
};

/// Pide la cuenta nueva y la manda con [agregar]. Da true si la API la
/// aceptó; con «Cancelar», false. La superior se elige de [cuentas].
Future<bool> agregarCuentaConDialogo(
  BuildContext context, {
  required List<EnArbol<Cuenta>> cuentas,
  required Future<void> Function(CuentaNueva cuenta) agregar,
}) async {
  final esAgregada = await abrirDialogo<bool>(
    context,
    _Dialogo(cuentas: cuentas, agregar: agregar),
  );
  return esAgregada ?? false;
}

class _Dialogo extends StatefulWidget {
  const _Dialogo({required this.cuentas, required this.agregar});

  final List<EnArbol<Cuenta>> cuentas;
  final Future<void> Function(CuentaNueva cuenta) agregar;

  @override
  State<_Dialogo> createState() => _EstadoDelDialogo();
}

/// Sin código, nombre o naturaleza, el verbo se atenúa: le falta algo al
/// formulario. Lo demás lo valida la API con las reglas de la plantilla.
class _EstadoDelDialogo extends State<_Dialogo> with EnvioDelDialogo {
  final _codigo = TextEditingController();
  final _nombre = TextEditingController();
  String _superior = _sinSuperior;
  String? _naturaleza;
  var _esDetalle = true;

  @override
  void dispose() {
    _codigo.dispose();
    _nombre.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MarcoDelDialogo(
    children: [
      const Text('Nueva cuenta', style: _estiloTitulo),
      ..._campos(),
      ..._clasificacion(),
      Text(
        _nota,
        style: TipografiaMaat.nota.copyWith(color: context.tokens.tenue),
      ),
      if (rechazo case final rechazo?)
        MaatBanner(tono: TonoDeBanner.bloqueo, mensaje: rechazo),
      BotonesDelDialogo(verbo: 'Agregar la cuenta', alConfirmar: _agregar()),
    ],
  );

  List<Widget> _campos() => [
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: _separacion,
      children: [
        SizedBox(width: _anchoDelCodigo, child: _texto('Código', _codigo)),
        Expanded(child: _texto('Nombre', _nombre)),
      ],
    ),
    CampoDelDialogo(
      rotulo: 'Cuenta superior',
      child: ListaDelDialogo(
        valor: _superior,
        opciones: _superiores(),
        alElegir: (codigo) => setState(() => _superior = codigo),
      ),
    ),
  ];

  List<Widget> _clasificacion() => [
    CampoDelDialogo(
      rotulo: 'Naturaleza',
      child: ListaDelDialogo(
        valor: _naturaleza,
        opciones: _naturalezas,
        pista: 'Elige su naturaleza',
        alElegir: (naturaleza) => setState(() => _naturaleza = naturaleza),
      ),
    ),
    CampoDelDialogo(
      rotulo: 'De detalle o de grupo',
      child: SegmentadoDelDialogo(
        valor: _esDetalle,
        opciones: _detalleOGrupo,
        alElegir: (esDetalle) => setState(() => _esDetalle = esDetalle),
      ),
    ),
  ];

  CampoDelDialogo _texto(String rotulo, TextEditingController controlador) =>
      CampoDelDialogo(
        rotulo: rotulo,
        child: TextField(
          controller: controlador,
          style: TipografiaMaat.celda,
          decoration: decoracionDelDialogo(context),
          onChanged: (_) => setState(() {}),
        ),
      );

  /// Todas las del catálogo, en el orden del árbol: si una no puede tener
  /// cuentas debajo, lo dice la API (D122), no la lista.
  Map<String, String> _superiores() => {
    _sinSuperior: 'Ninguna: va en el primer nivel',
    for (final (:elemento, nivel: _) in widget.cuentas)
      elemento.codigo: '${elemento.codigo} · ${elemento.nombre}',
  };

  VoidCallback? _agregar() {
    final codigo = _codigo.text.trim();
    final nombre = _nombre.text.trim();
    final naturaleza = _naturaleza;
    if (estaEnviando || codigo.isEmpty || nombre.isEmpty) return null;
    if (naturaleza == null) return null;
    final cuenta = CuentaNueva(
      codigo: codigo,
      nombre: nombre,
      codigoSuperior: _superior == _sinSuperior ? null : _superior,
      naturaleza: naturaleza,
      esDetalle: _esDetalle,
    );
    return () => unawaited(enviar(() => widget.agregar(cuenta)));
  }
}
