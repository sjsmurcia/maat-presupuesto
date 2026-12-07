import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/acciones_de_fila.dart';
import 'package:maat_presupuesto/core/widgets/con_empresa.dart';
import 'package:maat_presupuesto/core/widgets/maat_cabecera.dart';
import 'package:maat_presupuesto/core/widgets/maat_chip.dart';
import 'package:maat_presupuesto/core/widgets/maat_estado.dart';
import 'package:maat_presupuesto/features/usuarios/aplicacion/usuarios_de_la_empresa.dart';
import 'package:maat_presupuesto/features/usuarios/datos/usuario.dart';
import 'package:maat_presupuesto/features/usuarios/presentacion/acciones_del_usuario.dart';
import 'package:material_symbols_icons/symbols.dart';

const _permiso = 'usuarios.editar';
const _titulo = 'Usuarios';
const _separacion = 14.0;
const _rellenoDelEstado = EdgeInsets.only(top: 28);
const _estiloResumen = TextStyle(fontSize: 12);
const _rellenoDeLasAcciones = EdgeInsets.only(right: 8);
const _sinRespuesta =
    'El servidor no respondió. Vuelve a intentarlo en un momento.';

typedef _Columna = (
  String titulo,
  double? ancho,
  Widget Function(UsuariosDeLaEmpresa datos, Usuario usuario) celda,
);

// El encabezado y las filas leen de aquí, así que comparten anchos. Sin
// ancho, se estira.
const List<_Columna> _columnas = [
  ('Correo', null, _Correo.new),
  ('Rol', 220, _Rol.new),
  ('Áreas', 260, _Areas.new),
  ('Estado', 100, _Estado.new),
];

/// Quién entra a la empresa, con qué rol y qué áreas ve (D30 y D131). La
/// administra quien tiene `usuarios.editar`.
class PantallaUsuarios extends StatelessWidget {
  const PantallaUsuarios({super.key});

  @override
  Widget build(BuildContext context) =>
      const ConEmpresa(pantalla: _Usuarios.new);
}

class _Usuarios extends ConsumerWidget {
  const _Usuarios(this.empresa);

  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!empresa.tienePermiso(_permiso)) return const _SinPermiso();
    final datos = ref.watch(usuariosDeLaEmpresaProvider(empresa.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MaatCabecera(titulo: _titulo, estado: _Resumen(datos.value)),
        Expanded(
          child: switch (datos) {
            AsyncData(:final value) => _Tabla(value, empresaId: empresa.id),
            AsyncError(:final error) => _FalloDeCarga(
              error,
              alReintentar: () =>
                  ref.invalidate(usuariosDeLaEmpresaProvider(empresa.id)),
            ),
            _ => const Align(
              alignment: Alignment.topCenter,
              child: LinearProgressIndicator(),
            ),
          },
        ),
      ],
    );
  }
}

class _Resumen extends StatelessWidget {
  const _Resumen(this.datos);

  final UsuariosDeLaEmpresa? datos;

  @override
  Widget build(BuildContext context) {
    final usuarios = datos?.usuarios ?? const <Usuario>[];
    final inactivos = usuarios.where((usuario) => !usuario.activo).length;
    final total = _contar(usuarios.length, 'usuario');
    return Text(
      switch ((datos, inactivos)) {
        (null, _) => '',
        (_, 0) => total,
        _ => '$total · ${_contar(inactivos, 'inactivo')}',
      },
      style: _estiloResumen.copyWith(color: context.tokens.tenue),
    );
  }
}

String _contar(int cuantos, String singular) =>
    cuantos == 1 ? '1 $singular' : '$cuantos ${singular}s';

class _Tabla extends StatelessWidget {
  const _Tabla(this.datos, {required this.empresaId});

  final UsuariosDeLaEmpresa datos;
  final String empresaId;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const _Encabezado(),
      Expanded(
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(
            horizontal: MedidasMaat.margenLateral,
          ),
          itemCount: datos.usuarios.length,
          itemBuilder: (_, indice) =>
              _Fila(datos, datos.usuarios[indice], empresaId: empresaId),
        ),
      ),
    ],
  );
}

class _Encabezado extends StatelessWidget {
  const _Encabezado();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final borde = BorderSide(color: tokens.borde);
    final estilo = TipografiaMaat.encabezado.copyWith(color: tokens.tenue);
    return Container(
      height: MedidasMaat.encabezadoTabla,
      margin: const EdgeInsets.symmetric(horizontal: MedidasMaat.margenLateral),
      decoration: BoxDecoration(
        border: Border(top: borde, bottom: borde),
      ),
      child: Row(
        children: [
          for (final (titulo, ancho, _) in _columnas)
            _Celda(
              ancho: ancho,
              child: Text(titulo.toUpperCase(), style: estilo),
            ),
          const SizedBox(width: MedidasMaat.accionesDeFila),
        ],
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila(this.datos, this.usuario, {required this.empresaId});

  final UsuariosDeLaEmpresa datos;
  final Usuario usuario;
  final String empresaId;

  @override
  Widget build(BuildContext context) => FilaConAcciones(
    constructor: (opacidad) => Container(
      height: MedidasMaat.filaLectura,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.tokens.bordeVar)),
      ),
      child: Row(
        children: [
          for (final (_, ancho, celda) in _columnas)
            _Celda(ancho: ancho, child: celda(datos, usuario)),
          Container(
            width: MedidasMaat.accionesDeFila,
            padding: _rellenoDeLasAcciones,
            child: Opacity(
              opacity: opacidad,
              child: AccionesDelUsuario(
                usuario,
                empresaId: empresaId,
                datos: datos,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Celda extends StatelessWidget {
  const _Celda({required this.ancho, required this.child});

  final double? ancho;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final celda = Padding(
      padding: const EdgeInsets.symmetric(horizontal: _separacion / 2),
      child: Align(alignment: Alignment.centerLeft, child: child),
    );
    final ancho = this.ancho;
    return ancho == null
        ? Expanded(child: celda)
        : SizedBox(width: ancho, child: celda);
  }
}

/// Un texto de una celda, atenuado si el acceso está inactivo.
class _Texto extends StatelessWidget {
  const _Texto(this.texto, {required this.usuario});

  final String texto;
  final Usuario usuario;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Text(
      texto,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TipografiaMaat.celda.copyWith(
        color: usuario.activo ? tokens.texto : tokens.inmutable,
      ),
    );
  }
}

class _Correo extends StatelessWidget {
  const _Correo(this.datos, this.usuario);

  final UsuariosDeLaEmpresa datos;
  final Usuario usuario;

  @override
  Widget build(BuildContext context) => _Texto(usuario.email, usuario: usuario);
}

class _Rol extends StatelessWidget {
  const _Rol(this.datos, this.usuario);

  final UsuariosDeLaEmpresa datos;
  final Usuario usuario;

  @override
  Widget build(BuildContext context) => _Texto(usuario.rol, usuario: usuario);
}

class _Areas extends StatelessWidget {
  const _Areas(this.datos, this.usuario);

  final UsuariosDeLaEmpresa datos;
  final Usuario usuario;

  @override
  Widget build(BuildContext context) =>
      _Texto(datos.areasDe(usuario), usuario: usuario);
}

class _Estado extends StatelessWidget {
  const _Estado(this.datos, this.usuario);

  final UsuariosDeLaEmpresa datos;
  final Usuario usuario;

  @override
  Widget build(BuildContext context) => usuario.activo
      ? const SizedBox.shrink()
      : const MaatChip.conTexto('INACTIVO', TonoDeChip.inmutable);
}

/// Un estado va donde estaría la tabla, bajo una línea, arriba a la
/// izquierda.
class _MarcoDeEstado extends StatelessWidget {
  const _MarcoDeEstado(this.estado);

  final MaatEstado estado;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: MedidasMaat.margenLateral),
    padding: _rellenoDelEstado,
    alignment: Alignment.topLeft,
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: context.tokens.borde)),
    ),
    child: estado,
  );
}

class _SinPermiso extends StatelessWidget {
  const _SinPermiso();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      MaatCabecera(titulo: _titulo),
      _MarcoDeEstado(
        MaatEstado(
          icono: Symbols.lock,
          titulo: 'No tienes acceso a los usuarios',
          cuerpo: 'Administrar los usuarios pide el permiso usuarios.editar.',
        ),
      ),
    ],
  );
}

class _FalloDeCarga extends StatelessWidget {
  const _FalloDeCarga(this.error, {required this.alReintentar});

  final Object error;
  final VoidCallback alReintentar;

  @override
  Widget build(BuildContext context) {
    final error = this.error;
    return _MarcoDeEstado(
      MaatEstado(
        icono: Symbols.cloud_off,
        titulo: 'No se pudieron cargar los usuarios',
        cuerpo: error is ErrorDeApi ? error.mensaje : _sinRespuesta,
        acciones: [
          OutlinedButton(
            onPressed: alReintentar,
            child: const Text('Reintentar'),
          ),
        ],
      ),
    );
  }
}
