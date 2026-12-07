import 'dart:async';

import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/envio_del_dialogo.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/usuarios/datos/area_elegible.dart';
import 'package:maat_presupuesto/features/usuarios/datos/rol.dart';
import 'package:maat_presupuesto/features/usuarios/datos/usuario.dart';
import 'package:maat_presupuesto/features/usuarios/presentacion/campos_de_rol_y_areas.dart';

const _estiloTitulo = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);

/// Lo que manda el diálogo: el rol y las áreas, que van vacías si el rol
/// no es por áreas.
typedef GuardarRol = Future<void> Function(String rolId, List<String> areas);

/// Pide el rol de [usuario] en la empresa y, si es por áreas, cuáles ve, y
/// los manda con [guardar] (D131). Da true si la API los aceptó; con
/// «Cancelar», false.
Future<bool> cambiarRolConDialogo(
  BuildContext context, {
  required Usuario usuario,
  required List<Rol> roles,
  required List<AreaElegible> areas,
  required GuardarRol guardar,
}) async {
  final esGuardado = await abrirDialogo<bool>(
    context,
    _Dialogo(usuario: usuario, roles: roles, areas: areas, guardar: guardar),
  );
  return esGuardado ?? false;
}

class _Dialogo extends StatefulWidget {
  const _Dialogo({
    required this.usuario,
    required this.roles,
    required this.areas,
    required this.guardar,
  });

  final Usuario usuario;
  final List<Rol> roles;
  final List<AreaElegible> areas;
  final GuardarRol guardar;

  @override
  State<_Dialogo> createState() => _EstadoDelDialogo();
}

class _EstadoDelDialogo extends State<_Dialogo> with EnvioDelDialogo {
  late String _rolId = widget.usuario.rolId;
  late final Set<String> _areas = {...?widget.usuario.areas};

  @override
  Widget build(BuildContext context) => MarcoDelDialogo(
    children: [
      const Text('Cambiar el rol', style: _estiloTitulo),
      Text(
        widget.usuario.email,
        style: TipografiaMaat.celda.copyWith(color: context.tokens.tenue),
      ),
      CamposDeRolYAreas(
        roles: widget.roles,
        areas: widget.areas,
        rolId: _rolId,
        marcadas: _areas,
        alElegirRol: (id) => setState(() => _rolId = id),
        alMarcar: (area, {required marcada}) => setState(
          () => marcada ? _areas.add(area) : _areas.remove(area),
        ),
      ),
      if (rechazo case final rechazo?)
        MaatBanner(tono: TonoDeBanner.bloqueo, mensaje: rechazo),
      BotonesDelDialogo(verbo: 'Guardar', alConfirmar: _guardar()),
    ],
  );

  VoidCallback? _guardar() {
    if (estaEnviando) return null;
    final areas = areasQueVan(widget.roles, _rolId, _areas);
    return () => unawaited(enviar(() => widget.guardar(_rolId, areas)));
  }
}
