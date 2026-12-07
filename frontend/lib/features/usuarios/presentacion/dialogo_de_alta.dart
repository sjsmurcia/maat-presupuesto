import 'dart:async';

import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/envio_del_dialogo.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/usuarios/datos/area_elegible.dart';
import 'package:maat_presupuesto/features/usuarios/datos/rol.dart';
import 'package:maat_presupuesto/features/usuarios/datos/usuario_nuevo.dart';
import 'package:maat_presupuesto/features/usuarios/presentacion/campos_de_rol_y_areas.dart';

const _estiloTitulo = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);
const _nota =
    'Si el correo ya entra a otra empresa, recibe solo el acceso a esta: '
    'sigue con su contraseña y la inicial no se usa.';

/// Lo que manda el diálogo: el usuario nuevo, con su rol y sus áreas.
typedef DarDeAlta = Future<void> Function(UsuarioNuevo usuario);

/// Pide el correo, la contraseña inicial, el rol y, si es por áreas,
/// cuáles ve, y los manda con [darDeAlta] (D131). Da true si la API lo
/// aceptó; con «Cancelar», false.
Future<bool> darDeAltaConDialogo(
  BuildContext context, {
  required List<Rol> roles,
  required List<AreaElegible> areas,
  required DarDeAlta darDeAlta,
}) async {
  final esDadoDeAlta = await abrirDialogo<bool>(
    context,
    _Dialogo(roles: roles, areas: areas, darDeAlta: darDeAlta),
  );
  return esDadoDeAlta ?? false;
}

class _Dialogo extends StatefulWidget {
  const _Dialogo({
    required this.roles,
    required this.areas,
    required this.darDeAlta,
  });

  final List<Rol> roles;
  final List<AreaElegible> areas;
  final DarDeAlta darDeAlta;

  @override
  State<_Dialogo> createState() => _EstadoDelDialogo();
}

/// Sin correo, contraseña o rol, el verbo se atenúa: le falta algo. El
/// largo de la contraseña y el correo repetido los dice la API.
class _EstadoDelDialogo extends State<_Dialogo> with EnvioDelDialogo {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _rolId;
  final _areas = <String>{};

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MarcoDelDialogo(
    children: [
      const Text('Nuevo usuario', style: _estiloTitulo),
      _CampoDeTexto('Correo', _email, alCambiar: _redibujar),
      _CampoDeTexto(
        'Contraseña inicial',
        _password,
        esSecreto: true,
        alCambiar: _redibujar,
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
      Text(
        _nota,
        style: TipografiaMaat.nota.copyWith(color: context.tokens.tenue),
      ),
      if (rechazo case final rechazo?)
        MaatBanner(tono: TonoDeBanner.bloqueo, mensaje: rechazo),
      BotonesDelDialogo(verbo: 'Dar de alta', alConfirmar: _darDeAlta()),
    ],
  );

  void _redibujar() => setState(() {});

  VoidCallback? _darDeAlta() {
    final email = _email.text.trim();
    final password = _password.text;
    final rolId = _rolId;
    if (estaEnviando || email.isEmpty || password.isEmpty) return null;
    if (rolId == null) return null;
    final usuario = UsuarioNuevo(
      email: email,
      password: password,
      rolId: rolId,
      areas: areasQueVan(widget.roles, rolId, _areas),
    );
    return () => unawaited(enviar(() => widget.darDeAlta(usuario)));
  }
}

class _CampoDeTexto extends StatelessWidget {
  const _CampoDeTexto(
    this.rotulo,
    this.controlador, {
    required this.alCambiar,
    this.esSecreto = false,
  });

  final String rotulo;
  final TextEditingController controlador;
  final VoidCallback alCambiar;

  /// La contraseña no se ve al escribirla.
  final bool esSecreto;

  @override
  Widget build(BuildContext context) => CampoDelDialogo(
    rotulo: rotulo,
    child: TextField(
      controller: controlador,
      obscureText: esSecreto,
      style: TipografiaMaat.celda,
      decoration: decoracionDelDialogo(context),
      onChanged: (_) => alCambiar(),
    ),
  );
}
