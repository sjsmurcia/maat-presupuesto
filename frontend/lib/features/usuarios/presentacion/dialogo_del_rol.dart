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

const _estiloTitulo = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);
const _veTodas = 'Este rol ve todas las áreas.';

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

/// Las áreas solo se piden si el rol es por áreas. Que lleve al menos una
/// lo valida la API, que dice por qué en el diálogo.
class _EstadoDelDialogo extends State<_Dialogo> with EnvioDelDialogo {
  late String _rolId = widget.usuario.rolId;
  late final Set<String> _areas = {...?widget.usuario.areas};

  bool get _esPorAreas =>
      widget.roles.any((rol) => rol.id == _rolId && rol.porAreas);

  @override
  Widget build(BuildContext context) {
    final tenue = context.tokens.tenue;
    return MarcoDelDialogo(
      children: [
        const Text('Cambiar el rol', style: _estiloTitulo),
        Text(
          widget.usuario.email,
          style: TipografiaMaat.celda.copyWith(color: tenue),
        ),
        CampoDelDialogo(
          rotulo: 'Rol',
          child: ListaDelDialogo(
            valor: _rolId,
            opciones: {for (final rol in widget.roles) rol.id: rol.nombre},
            alElegir: (id) => setState(() => _rolId = id),
          ),
        ),
        if (_esPorAreas)
          CampoDelDialogo(rotulo: 'Áreas que ve', child: _casillas())
        else
          Text(_veTodas, style: TipografiaMaat.nota.copyWith(color: tenue)),
        if (rechazo case final rechazo?)
          MaatBanner(tono: TonoDeBanner.bloqueo, mensaje: rechazo),
        BotonesDelDialogo(verbo: 'Guardar', alConfirmar: _guardar()),
      ],
    );
  }

  Widget _casillas() => Column(
    children: [
      for (final area in widget.areas)
        CheckboxListTile(
          value: _areas.contains(area.id),
          title: Text(
            '${area.codigo} · ${area.nombre}',
            style: TipografiaMaat.celda,
          ),
          dense: true,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          onChanged: (marcada) => setState(
            () => marcada! ? _areas.add(area.id) : _areas.remove(area.id),
          ),
        ),
    ],
  );

  VoidCallback? _guardar() {
    if (estaEnviando) return null;
    final areas = _esPorAreas ? [..._areas] : <String>[];
    return () => unawaited(enviar(() => widget.guardar(_rolId, areas)));
  }
}
