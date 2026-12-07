import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/envio_del_dialogo.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/usuarios/datos/definicion_de_rol.dart';
import 'package:maat_presupuesto/features/usuarios/datos/permiso.dart';
import 'package:maat_presupuesto/features/usuarios/datos/rol.dart';

const _estiloTitulo = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);
const _separacion = 12.0;
const _anchoDelCodigo = 160.0;
const _notaDelCodigo = 'El código no cambia después de crear el rol.';

/// El mismo texto que la fila de la pantalla Roles: no es un permiso, pero
/// también dice qué ve quien tiene el rol (D131).
const _porAreas = 'Ve solo las áreas de su acceso';

/// Lo que manda el diálogo de un rol nuevo: su código y lo que lo define.
typedef CrearRol =
    Future<void> Function(String codigo, DefinicionDeRol definicion);

/// Pide el código, el nombre, si es por áreas y los permisos de un rol
/// propio de la empresa, y los manda con [crear] (MP-1, comentarios 10379 y
/// 10381). Da true si la API lo aceptó; con «Cancelar», false.
Future<bool> crearRolConDialogo(
  BuildContext context, {
  required List<Permiso> permisos,
  required CrearRol crear,
}) async {
  final esCreado = await abrirDialogo<bool>(
    context,
    _Dialogo(rol: null, permisos: permisos, guardar: crear),
  );
  return esCreado ?? false;
}

/// Cambia [rol] y lo manda con [guardar]: su nombre, si es por áreas y sus
/// permisos, nunca su código. Da true si la API lo aceptó.
Future<bool> editarRolConDialogo(
  BuildContext context, {
  required Rol rol,
  required List<Permiso> permisos,
  required Future<void> Function(DefinicionDeRol definicion) guardar,
}) async {
  final esGuardado = await abrirDialogo<bool>(
    context,
    _Dialogo(
      rol: rol,
      permisos: permisos,
      guardar: (_, definicion) => guardar(definicion),
    ),
  );
  return esGuardado ?? false;
}

class _Dialogo extends StatefulWidget {
  const _Dialogo({
    required this.rol,
    required this.permisos,
    required this.guardar,
  });

  /// Null en uno nuevo.
  final Rol? rol;
  final List<Permiso> permisos;
  final CrearRol guardar;

  @override
  State<_Dialogo> createState() => _EstadoDelDialogo();
}

/// Sin código o nombre, o sin cambios, el verbo se atenúa. Un código
/// repetido, un cambio de «por áreas» con usuarios o quedarse sin quien
/// administre los dice la API (MP-1, comentarios 10381 a 10383).
class _EstadoDelDialogo extends State<_Dialogo> with EnvioDelDialogo {
  late final _codigo = TextEditingController(text: widget.rol?.codigo);
  late final _nombre = TextEditingController(text: widget.rol?.nombre);
  late bool _esPorAreas = widget.rol?.porAreas ?? false;
  late final Set<String> _permisos = {...?widget.rol?.permisos};

  bool get _esNuevo => widget.rol == null;

  @override
  void dispose() {
    _codigo.dispose();
    _nombre.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MarcoDelDialogo(
    children: [
      Text(_esNuevo ? 'Nuevo rol' : 'Editar rol', style: _estiloTitulo),
      _nombres(),
      if (_esNuevo)
        Text(
          _notaDelCodigo,
          style: TipografiaMaat.nota.copyWith(color: context.tokens.tenue),
        ),
      ..._queLleva(),
      if (rechazo case final rechazo?)
        MaatBanner(tono: TonoDeBanner.bloqueo, mensaje: rechazo),
      BotonesDelDialogo(
        verbo: _esNuevo ? 'Crear el rol' : 'Guardar el rol',
        alConfirmar: _guardar(),
      ),
    ],
  );

  /// El código se escribe en uno nuevo; después se ve, pero ya no cambia
  /// (MP-1, comentario 10381).
  Widget _nombres() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: _separacion,
    children: [
      SizedBox(
        width: _anchoDelCodigo,
        child: _texto('Código', _codigo, esEditable: _esNuevo),
      ),
      Expanded(child: _texto('Nombre', _nombre)),
    ],
  );

  /// Sus permisos y, aparte, si es por áreas.
  List<Widget> _queLleva() => [
    CampoDelDialogo(
      rotulo: 'Permisos',
      child: _Permisos(
        widget.permisos,
        marcados: _permisos,
        alMarcar: (codigo, {required marcado}) => setState(
          () => marcado ? _permisos.add(codigo) : _permisos.remove(codigo),
        ),
      ),
    ),
    _Casilla(
      _porAreas,
      marcada: _esPorAreas,
      alMarcar: (marcada) => setState(() => _esPorAreas = marcada),
    ),
  ];

  CampoDelDialogo _texto(
    String rotulo,
    TextEditingController controlador, {
    bool esEditable = true,
  }) => CampoDelDialogo(
    rotulo: rotulo,
    child: TextField(
      controller: controlador,
      enabled: esEditable,
      style: TipografiaMaat.celda,
      decoration: decoracionDelDialogo(context),
      onChanged: (_) => setState(() {}),
    ),
  );

  VoidCallback? _guardar() {
    final codigo = _codigo.text.trim();
    final definicion = DefinicionDeRol(
      nombre: _nombre.text.trim(),
      porAreas: _esPorAreas,
      permisos: {..._permisos},
    );
    if (estaEnviando || codigo.isEmpty || definicion.nombre.isEmpty) {
      return null;
    }
    if (_esComoHoy(definicion)) return null;
    return () => unawaited(enviar(() => widget.guardar(codigo, definicion)));
  }

  bool _esComoHoy(DefinicionDeRol definicion) => switch (widget.rol) {
    final Rol rol =>
      definicion.nombre == rol.nombre &&
          definicion.porAreas == rol.porAreas &&
          setEquals(definicion.permisos, rol.permisos),
    null => false,
  };
}

class _Permisos extends StatelessWidget {
  const _Permisos(
    this.permisos, {
    required this.marcados,
    required this.alMarcar,
  });

  final List<Permiso> permisos;
  final Set<String> marcados;

  /// Marca o desmarca un permiso del rol, por su código.
  final void Function(String codigo, {required bool marcado}) alMarcar;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final permiso in permisos)
        _Casilla(
          permiso.nombre,
          marcada: marcados.contains(permiso.codigo),
          alMarcar: (marcada) => alMarcar(permiso.codigo, marcado: marcada),
        ),
    ],
  );
}

class _Casilla extends StatelessWidget {
  const _Casilla(this.texto, {required this.marcada, required this.alMarcar});

  final String texto;
  final bool marcada;
  final ValueChanged<bool> alMarcar;

  @override
  Widget build(BuildContext context) => CheckboxListTile(
    value: marcada,
    title: Text(texto, style: TipografiaMaat.celda),
    dense: true,
    contentPadding: EdgeInsets.zero,
    controlAffinity: ListTileControlAffinity.leading,
    onChanged: (valor) => alMarcar(valor!),
  );
}
