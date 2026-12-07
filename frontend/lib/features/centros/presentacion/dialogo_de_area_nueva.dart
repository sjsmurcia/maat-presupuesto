import 'dart:async';

import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/arbol/ordenar_en_arbol.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/envio_del_dialogo.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/centros/datos/area.dart';
import 'package:maat_presupuesto/features/centros/datos/area_nueva.dart';

const _estiloTitulo = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);
const _separacion = 12.0;
const _anchoDelCodigo = 160.0;
const _nota =
    'Las áreas son un árbol aparte del de centros: los totales suben por '
    'aquí. El código ya no cambia después: con él la nombran las plantillas.';

/// El área superior de una de primer nivel, que no tiene.
const _sinSuperior = '';

/// Pide el área nueva y la manda con [agregar] (D39). Da true si la API la
/// aceptó; con «Cancelar», false. La superior se elige de [areas].
Future<bool> agregarAreaConDialogo(
  BuildContext context, {
  required List<EnArbol<Area>> areas,
  required Future<void> Function(AreaNueva area) agregar,
}) async {
  final esAgregada = await abrirDialogo<bool>(
    context,
    _Dialogo(areas: areas, agregar: agregar),
  );
  return esAgregada ?? false;
}

class _Dialogo extends StatefulWidget {
  const _Dialogo({required this.areas, required this.agregar});

  final List<EnArbol<Area>> areas;
  final Future<void> Function(AreaNueva area) agregar;

  @override
  State<_Dialogo> createState() => _EstadoDelDialogo();
}

/// Sin código o nombre, el verbo se atenúa. Lo demás lo valida la API con
/// las reglas de la plantilla (D120).
class _EstadoDelDialogo extends State<_Dialogo> with EnvioDelDialogo {
  final _codigo = TextEditingController();
  final _nombre = TextEditingController();
  String _superior = _sinSuperior;

  @override
  void dispose() {
    _codigo.dispose();
    _nombre.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MarcoDelDialogo(
    children: [
      const Text('Nueva área', style: _estiloTitulo),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: _separacion,
        children: [
          SizedBox(width: _anchoDelCodigo, child: _texto('Código', _codigo)),
          Expanded(child: _texto('Nombre', _nombre)),
        ],
      ),
      CampoDelDialogo(
        rotulo: 'Área superior',
        child: ListaDelDialogo(
          valor: _superior,
          opciones: _superiores(),
          alElegir: (id) => setState(() => _superior = id),
        ),
      ),
      Text(
        _nota,
        style: TipografiaMaat.nota.copyWith(color: context.tokens.tenue),
      ),
      if (rechazo case final rechazo?)
        MaatBanner(tono: TonoDeBanner.bloqueo, mensaje: rechazo),
      BotonesDelDialogo(verbo: 'Agregar el área', alConfirmar: _agregar()),
    ],
  );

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

  /// Todas, en el orden del árbol: si una inactiva no puede tener áreas
  /// debajo, lo dice la API (D120), no la lista.
  Map<String, String> _superiores() => {
    _sinSuperior: 'Ninguna: va en el primer nivel',
    for (final (:elemento, nivel: _) in widget.areas)
      elemento.id: '${elemento.codigo} · ${elemento.nombre}',
  };

  VoidCallback? _agregar() {
    final area = AreaNueva(
      codigo: _codigo.text.trim(),
      nombre: _nombre.text.trim(),
      areaSuperiorId: _superior == _sinSuperior ? null : _superior,
    );
    if (estaEnviando || area.codigo.isEmpty || area.nombre.isEmpty) {
      return null;
    }
    return () => unawaited(enviar(() => widget.agregar(area)));
  }
}
