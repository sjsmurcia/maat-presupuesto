import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/con_empresa.dart';
import 'package:maat_presupuesto/core/widgets/encabezado_de_tabla.dart';
import 'package:maat_presupuesto/core/widgets/estado_de_la_tabla.dart';
import 'package:maat_presupuesto/core/widgets/maat_cabecera.dart';
import 'package:maat_presupuesto/core/widgets/maat_estado.dart';
import 'package:maat_presupuesto/features/usuarios/aplicacion/roles_de_la_empresa.dart';
import 'package:maat_presupuesto/features/usuarios/datos/permiso.dart';
import 'package:maat_presupuesto/features/usuarios/datos/rol.dart';
import 'package:maat_presupuesto/features/usuarios/presentacion/acciones_de_roles.dart';
import 'package:maat_presupuesto/features/usuarios/presentacion/explicacion_de_permisos.dart';
import 'package:material_symbols_icons/symbols.dart';

const _permiso = 'usuarios.editar';
const _anchoDelRol = 200.0;
const _entreNombreYCodigo = 8.0;
const _estiloResumen = TextStyle(fontSize: 12);
const _rellenoDeLaCelda = EdgeInsets.symmetric(horizontal: 7);
const _rellenoDeLaNota = EdgeInsets.fromLTRB(
  MedidasMaat.margenLateral,
  10,
  MedidasMaat.margenLateral,
  14,
);

const _sinPermiso = MarcoDeEstado(
  MaatEstado(
    icono: Symbols.lock,
    titulo: 'No tienes acceso a los roles',
    cuerpo: 'Ver los roles pide el permiso usuarios.editar.',
  ),
);

/// Un renglón de la matriz: qué dice, qué deja hacer y si cada rol lo lleva.
typedef _Renglon = ({
  String nombre,
  String? codigo,
  String? explicacion,
  bool Function(Rol) lleva,
});

/// Los permisos en el orden de la API y, al final, si el rol es por áreas:
/// no es un permiso, pero también dice qué ve quien lo tiene (D131).
List<_Renglon> _renglones(List<Permiso> permisos) => [
  for (final permiso in permisos)
    (
      nombre: permiso.nombre,
      codigo: permiso.codigo,
      explicacion: explicacionDelPermiso[permiso.codigo],
      lleva: (rol) => rol.permisos.contains(permiso.codigo),
    ),
  (
    nombre: porAreas,
    codigo: null,
    explicacion: explicacionDePorAreas,
    lleva: (rol) => rol.porAreas,
  ),
];

/// Qué deja hacer cada rol: los permisos en filas y los roles en columnas,
/// porque un rol es un juego de permisos (D30). La ve quien tiene
/// `usuarios.editar` (D131), que aquí crea y edita los roles propios de la
/// empresa; los del sistema no se editan (MP-1, comentario 10379).
class PantallaRoles extends StatelessWidget {
  const PantallaRoles({super.key});

  @override
  Widget build(BuildContext context) => const ConEmpresa(pantalla: _Roles.new);
}

class _Roles extends ConsumerWidget {
  const _Roles(this.empresa);

  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final datos = empresa.tienePermiso(_permiso)
        ? ref.watch(rolesDeLaEmpresaProvider(empresa.id))
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MaatCabecera(
          titulo: 'Roles',
          estado: _Resumen(datos?.value),
          acciones: [
            if (datos != null)
              BotonDeNuevoRol(empresaId: empresa.id, datos: datos.value),
          ],
        ),
        Expanded(
          child: datos == null
              ? _sinPermiso
              : _Carga(datos, empresaId: empresa.id),
        ),
      ],
    );
  }
}

class _Resumen extends StatelessWidget {
  const _Resumen(this.datos);

  final RolesDeLaEmpresa? datos;

  @override
  Widget build(BuildContext context) => Text(
    switch (datos?.roles.length) {
      null => '',
      1 => '1 rol',
      final cuantos => '$cuantos roles',
    },
    style: _estiloResumen.copyWith(color: context.tokens.tenue),
  );
}

class _Carga extends ConsumerWidget {
  const _Carga(this.datos, {required this.empresaId});

  final AsyncValue<RolesDeLaEmpresa> datos;
  final String empresaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (datos) {
    AsyncData(:final value) => _Matriz(value, empresaId: empresaId),
    AsyncError(:final error) => FalloDeCarga(
      titulo: 'No se pudieron cargar los roles',
      error: error,
      alReintentar: () => ref.invalidate(rolesDeLaEmpresaProvider(empresaId)),
    ),
    _ => const Align(
      alignment: Alignment.topCenter,
      child: LinearProgressIndicator(),
    ),
  };
}

class _Matriz extends StatelessWidget {
  const _Matriz(this.datos, {required this.empresaId});

  final RolesDeLaEmpresa datos;
  final String empresaId;

  @override
  Widget build(BuildContext context) {
    final roles = datos.roles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EncabezadoDeTabla(
          children: [
            const _DelPermiso(Text('PERMISO')),
            for (final rol in roles)
              _DelRol(
                _TituloDelRol(
                  rol,
                  empresaId: empresaId,
                  permisos: datos.permisos,
                ),
              ),
          ],
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(
              horizontal: MedidasMaat.margenLateral,
            ),
            children: [
              for (final renglon in _renglones(datos.permisos))
                _Fila(renglon, roles),
            ],
          ),
        ),
        if (roles.any((rol) => rol.esSistema)) const _NotaDelSistema(),
      ],
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila(this.renglon, this.roles);

  final _Renglon renglon;
  final List<Rol> roles;

  @override
  Widget build(BuildContext context) => Container(
    height: MedidasMaat.filaDosLineas,
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: context.tokens.bordeVar)),
    ),
    child: Row(
      children: [
        _DelPermiso(_QueDice(renglon)),
        for (final rol in roles)
          _DelRol(
            Checkbox(
              value: renglon.lleva(rol),
              onChanged: null,
              semanticLabel: '${rol.nombre}: ${renglon.nombre}',
            ),
          ),
      ],
    ),
  );
}

/// El nombre del rol y, si es propio, el lápiz para editarlo.
class _TituloDelRol extends StatelessWidget {
  const _TituloDelRol(
    this.rol, {
    required this.empresaId,
    required this.permisos,
  });

  final Rol rol;
  final String empresaId;
  final List<Permiso> permisos;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(child: _Truncado(rol.nombre.toUpperCase())),
      if (!rol.esSistema)
        BotonDeEditarRol(
          empresaId: empresaId,
          rol: rol,
          permisos: permisos,
        ),
    ],
  );
}

/// El nombre y el código del permiso y, debajo, qué deja hacer.
class _QueDice extends StatelessWidget {
  const _QueDice(this.renglon);

  final _Renglon renglon;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _NombreYCodigo(renglon),
      if (renglon.explicacion case final explicacion?)
        _Truncado(
          explicacion,
          estilo: TipografiaMaat.nota.copyWith(color: context.tokens.tenue),
        ),
    ],
  );
}

/// El nombre del permiso y, atenuado, su código.
class _NombreYCodigo extends StatelessWidget {
  const _NombreYCodigo(this.renglon);

  final _Renglon renglon;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final codigo = renglon.codigo;
    return Row(
      children: [
        Flexible(
          child: _Truncado(
            renglon.nombre,
            estilo: TipografiaMaat.celda.copyWith(color: tokens.texto),
          ),
        ),
        if (codigo != null) ...[
          const SizedBox(width: _entreNombreYCodigo),
          Text(
            codigo,
            style: TipografiaMaat.codigo.copyWith(color: tokens.tenue),
          ),
        ],
      ],
    );
  }
}

class _Truncado extends StatelessWidget {
  const _Truncado(this.texto, {this.estilo});

  final String texto;
  final TextStyle? estilo;

  @override
  Widget build(BuildContext context) => Text(
    texto,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: estilo,
  );
}

/// La primera columna, que se estira.
class _DelPermiso extends StatelessWidget {
  const _DelPermiso(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Padding(
      padding: _rellenoDeLaCelda,
      child: Align(alignment: Alignment.centerLeft, child: child),
    ),
  );
}

/// La columna de un rol, con su casilla al centro.
class _DelRol extends StatelessWidget {
  const _DelRol(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: _anchoDelRol,
    child: Center(child: child),
  );
}

class _NotaDelSistema extends StatelessWidget {
  const _NotaDelSistema();

  @override
  Widget build(BuildContext context) => Padding(
    padding: _rellenoDeLaNota,
    child: Text(
      'Los roles del sistema no se editan.',
      style: TipografiaMaat.nota.copyWith(color: context.tokens.tenue),
    ),
  );
}
