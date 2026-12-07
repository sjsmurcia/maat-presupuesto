import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:maat_presupuesto/app/destinos.dart';
import 'package:maat_presupuesto/core/fechas/meses.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/features/acceso/aplicacion/cerrar_sesion.dart';
import 'package:maat_presupuesto/features/acceso/datos/acceso_api.dart';
import 'package:maat_presupuesto/features/acceso/presentacion/dialogo_de_cambiar_contrasena.dart';
import 'package:material_symbols_icons/symbols.dart';

const _paddingEmpresa = EdgeInsets.symmetric(horizontal: 12, vertical: 10);
const _debajoDeLaEmpresa = 14.0;
const _separacionEmpresa = 3.0;
const _separacionIcono = 6.0;
const _iconoEmpresa = 18.0;
const _iconoMes = 15.0;
const _margenMes = EdgeInsets.only(top: 7);
const _paddingMes = EdgeInsets.only(top: 9);
const _estiloEmpresa = TextStyle(fontSize: 13, fontWeight: FontWeight.w500);
const _estiloMes = TextStyle(fontSize: 12, fontWeight: FontWeight.w500);
const _paddingUsuario = EdgeInsets.all(12);
const _separacionUsuario = 8.0;
const _iconoUsuario = 20.0;
const _iconoMenu = 18.0;
const _estiloCorreo = TextStyle(
  fontSize: 12,
  fontWeight: FontWeight.w500,
  height: 1.3,
);
const _estiloRol = TextStyle(fontSize: 12, height: 1.3);
const _estiloAccion = TextStyle(fontSize: 13);
const _altoMarca = 52.0;
const _ladoBotonColapsar = 30.0;
const _iconoColapsar = 18.0;

/// Una acción del menú del usuario, al pie de la barra.
typedef _AccionDelUsuario = ({
  String titulo,
  IconData icono,
  Future<void> Function(BuildContext context, WidgetRef ref) alElegir,
});

/// Las acciones del menú del usuario, en el orden en que aparecen: agregar
/// una es agregar una fila.
const _accionesDelUsuario = <_AccionDelUsuario>[
  (
    titulo: 'Cambiar contraseña',
    icono: Symbols.password,
    alElegir: _cambiarContrasena,
  ),
  (titulo: 'Cerrar sesión', icono: Symbols.logout, alElegir: _cerrarSesion),
];

/// Cambiar la contraseña no se ve en ninguna pantalla: por eso se confirma.
Future<void> _cambiarContrasena(BuildContext context, WidgetRef ref) async {
  final esCambiada = await cambiarContrasenaConDialogo(
    context,
    cambiar: ref.read(accesoApiProvider).cambiarContrasena,
  );
  if (!esCambiada || !context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('Listo: cambiaste tu contraseña.')),
  );
}

/// No hace falta ir al login: el router sigue a la sesión y lleva solo.
Future<void> _cerrarSesion(BuildContext _, WidgetRef ref) =>
    ref.read(cerrarSesionProvider)();

/// La barra lateral de 236px: la marca, la empresa elegida, los destinos
/// agrupados, con el activo marcado, y al pie quién tiene la sesión. Copia
/// el artboard «Componente · Barra lateral». Colapsada mide 60px y deja
/// solo los íconos.
class BarraLateral extends StatefulWidget {
  const BarraLateral({
    required this.activo,
    this.empresa,
    this.correo,
    super.key,
  });

  final Destino? activo;
  final EmpresaElegida? empresa;

  /// El correo de quien tiene la sesión; sin él, no va el usuario al pie.
  final String? correo;

  @override
  State<BarraLateral> createState() => _EstadoDeLaBarra();
}

/// Colapsada o no se queda en memoria mientras la barra está montada: al
/// recargar vuelve expandida, porque la pestaña solo recuerda la empresa
/// (D129).
class _EstadoDeLaBarra extends State<BarraLateral> {
  var _estaColapsada = false;

  void _alternar() => setState(() => _estaColapsada = !_estaColapsada);

  @override
  Widget build(BuildContext context) {
    final quien = widget.correo;
    return SizedBox(
      width: _estaColapsada
          ? MedidasMaat.barraColapsada
          : MedidasMaat.barraExpandida,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _MarcaEmpresaYDestinos(
              activo: widget.activo,
              empresa: widget.empresa,
              estaColapsada: _estaColapsada,
              alAlternar: _alternar,
            ),
          ),
          if (quien != null)
            _Usuario(
              correo: quien,
              rol: widget.empresa?.rol,
              estaColapsada: _estaColapsada,
            ),
        ],
      ),
    );
  }
}

/// Lo que se desplaza si no cabe: el usuario queda siempre al pie.
class _MarcaEmpresaYDestinos extends StatelessWidget {
  const _MarcaEmpresaYDestinos({
    required this.activo,
    required this.empresa,
    required this.estaColapsada,
    required this.alAlternar,
  });

  final Destino? activo;
  final EmpresaElegida? empresa;
  final bool estaColapsada;
  final VoidCallback alAlternar;

  @override
  Widget build(BuildContext context) {
    final elegida = empresa;
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      children: [
        _Marca(estaColapsada: estaColapsada, alAlternar: alAlternar),
        if (elegida != null && !estaColapsada) _Empresa(empresa: elegida),
        for (final grupo in GrupoDeMenu.values)
          if (Destino.visibles(grupo, elegida) case final destinos
              when destinos.isNotEmpty)
            _Grupo(
              grupo: grupo,
              destinos: destinos,
              activo: activo,
              estaColapsada: estaColapsada,
            ),
      ],
    );
  }
}

/// Colapsada, de la marca queda solo el botón para volver a expandirla.
class _Marca extends StatelessWidget {
  const _Marca({required this.estaColapsada, required this.alAlternar});

  final bool estaColapsada;
  final VoidCallback alAlternar;

  @override
  Widget build(BuildContext context) {
    final boton = _BotonColapsar(
      estaColapsada: estaColapsada,
      alTocar: alAlternar,
    );
    return SizedBox(
      height: _altoMarca,
      child: estaColapsada
          ? Center(child: boton)
          : Row(
              spacing: 10,
              children: [
                const SizedBox(width: 6),
                const Text(
                  'Maat',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                Expanded(
                  child: Text(
                    'Presupuesto',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: context.tokens.tenue),
                  ),
                ),
                boton,
              ],
            ),
    );
  }
}

class _BotonColapsar extends StatelessWidget {
  const _BotonColapsar({required this.estaColapsada, required this.alTocar});

  final bool estaColapsada;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: alTocar,
      tooltip: estaColapsada ? 'Expandir menú' : 'Colapsar menú',
      icon: Icon(
        estaColapsada ? Symbols.left_panel_open : Symbols.left_panel_close,
      ),
      iconSize: _iconoColapsar,
      color: context.tokens.tenue,
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MedidasMaat.radio),
        ),
      ),
      constraints: const BoxConstraints.tightFor(
        width: _ladoBotonColapsar,
        height: _ladoBotonColapsar,
      ),
    );
  }
}

/// La empresa en la que se trabaja; tocarla lleva a cambiarla.
class _Empresa extends StatelessWidget {
  const _Empresa({required this.empresa});

  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: _debajoDeLaEmpresa),
      child: Tooltip(
        message: 'Cambiar de empresa',
        child: InkWell(
          onTap: () => context.go('/empresa'),
          child: Container(
            padding: _paddingEmpresa,
            decoration: BoxDecoration(
              color: tokens.surface,
              border: Border.all(color: tokens.borde),
              borderRadius: BorderRadius.circular(MedidasMaat.radio),
            ),
            child: _DatosDeLaEmpresa(empresa: empresa),
          ),
        ),
      ),
    );
  }
}

class _DatosDeLaEmpresa extends StatelessWidget {
  const _DatosDeLaEmpresa({required this.empresa});

  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: _separacionEmpresa,
      children: [
        Text(
          'EMPRESA',
          style: TipografiaMaat.encabezado.copyWith(color: tokens.tenue),
        ),
        Row(
          spacing: _separacionIcono,
          children: [
            Expanded(child: Text(empresa.nombre, style: _estiloEmpresa)),
            Icon(Symbols.unfold_more, size: _iconoEmpresa, color: tokens.tenue),
          ],
        ),
        if (empresa case EmpresaElegida(
          ejercicioActual: final int anio,
          mesAbierto: final int mes,
        ))
          _MesAbierto(mes: mesYAnio(mes, anio)),
      ],
    );
  }
}

/// El mes abierto, con mayúscula al inicio como en el lienzo.
class _MesAbierto extends StatelessWidget {
  const _MesAbierto({required this.mes});

  final String mes;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      margin: _margenMes,
      padding: _paddingMes,
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: tokens.bordeVar)),
      ),
      child: Row(
        spacing: _separacionIcono,
        children: [
          Icon(Symbols.lock_open, size: _iconoMes, color: tokens.cuadra),
          Expanded(
            child: Text(
              mes[0].toUpperCase() + mes.substring(1),
              style: _estiloMes,
            ),
          ),
          Text(
            'ABIERTO',
            style: TipografiaMaat.encabezado.copyWith(color: tokens.cuadra),
          ),
        ],
      ),
    );
  }
}

/// Colapsado, el grupo pierde su título y se separa solo por el espacio.
class _Grupo extends StatelessWidget {
  const _Grupo({
    required this.grupo,
    required this.destinos,
    required this.activo,
    required this.estaColapsada,
  });

  final GrupoDeMenu grupo;

  /// Los que se ven; un grupo sin ninguno no se arma.
  final List<Destino> destinos;
  final Destino? activo;
  final bool estaColapsada;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: MedidasMaat.separacionGrupos),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!estaColapsada)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
              child: Text(
                grupo.titulo.toUpperCase(),
                style: TipografiaMaat.encabezado.copyWith(
                  color: context.tokens.tenue,
                ),
              ),
            ),
          for (final destino in destinos)
            _Item(
              destino: destino,
              esActivo: destino == activo,
              estaColapsada: estaColapsada,
            ),
        ],
      ),
    );
  }
}

/// Colapsado, el ítem es solo su ícono, y su título va en el tooltip.
class _Item extends StatelessWidget {
  const _Item({
    required this.destino,
    required this.esActivo,
    required this.estaColapsada,
  });

  final Destino destino;
  final bool esActivo;
  final bool estaColapsada;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final item = InkWell(
      onTap: () => context.go(destino.ruta),
      child: Container(
        height: MedidasMaat.itemBarraAlto,
        decoration: BoxDecoration(
          color: esActivo ? tokens.surface : null,
          borderRadius: BorderRadius.circular(MedidasMaat.radio),
        ),
        child: _contenido(tokens),
      ),
    );
    return Semantics(
      selected: esActivo,
      button: true,
      child: estaColapsada
          ? Tooltip(message: destino.titulo, child: item)
          : item,
    );
  }

  Widget _contenido(TokensMaat tokens) => Row(
    spacing: 8,
    children: [
      // La marca de 2px al borde izquierdo dice cuál está activo.
      Container(
        width: MedidasMaat.marca,
        color: esActivo ? tokens.accion : null,
      ),
      Icon(destino.icono, size: MedidasMaat.iconoBarra),
      // Un título largo se corta con «…» en vez de desbordar.
      if (!estaColapsada)
        Expanded(
          child: Text(
            destino.titulo,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: esActivo ? FontWeight.w500 : FontWeight.w400,
            ),
          ),
        ),
    ],
  );
}

/// Quién tiene la sesión, al pie de la barra: tocarlo abre su menú.
/// Colapsado, queda solo el ícono, con el mismo menú.
class _Usuario extends ConsumerWidget {
  const _Usuario({
    required this.correo,
    required this.rol,
    required this.estaColapsada,
  });

  final String correo;
  final String? rol;
  final bool estaColapsada;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: tokens.borde)),
      ),
      child: PopupMenuButton<_AccionDelUsuario>(
        tooltip: 'Opciones de la sesión',
        color: tokens.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: tokens.borde),
          borderRadius: BorderRadius.circular(MedidasMaat.radio),
        ),
        onSelected: (accion) => unawaited(accion.alElegir(context, ref)),
        itemBuilder: (_) => [
          for (final accion in _accionesDelUsuario)
            PopupMenuItem(
              value: accion,
              child: _Accion(accion: accion),
            ),
        ],
        child: estaColapsada
            ? const _SoloElIcono()
            : _CorreoYRol(correo: correo, rol: rol),
      ),
    );
  }
}

class _CorreoYRol extends StatelessWidget {
  const _CorreoYRol({required this.correo, required this.rol});

  final String correo;
  final String? rol;

  @override
  Widget build(BuildContext context) {
    final tenue = context.tokens.tenue;
    return Padding(
      padding: _paddingUsuario,
      child: Row(
        spacing: _separacionUsuario,
        children: [
          Icon(Symbols.person, size: _iconoUsuario, color: tenue),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _EnUnRenglon(correo, estilo: _estiloCorreo),
                if (rol case final String rol)
                  _EnUnRenglon(rol, estilo: _estiloRol.copyWith(color: tenue)),
              ],
            ),
          ),
          Icon(Symbols.more_horiz, size: _iconoMenu, color: tenue),
        ],
      ),
    );
  }
}

/// El ícono va al centro, como los de los destinos de la barra colapsada.
class _SoloElIcono extends StatelessWidget {
  const _SoloElIcono();

  @override
  Widget build(BuildContext context) => Padding(
    padding: _paddingUsuario,
    child: Center(
      child: Icon(
        Symbols.person,
        size: _iconoUsuario,
        color: context.tokens.tenue,
      ),
    ),
  );
}

/// Un correo o un rol largo se corta con «…» en vez de desbordar.
class _EnUnRenglon extends StatelessWidget {
  const _EnUnRenglon(this.texto, {required this.estilo});

  final String texto;
  final TextStyle estilo;

  @override
  Widget build(BuildContext context) =>
      Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis, style: estilo);
}

class _Accion extends StatelessWidget {
  const _Accion({required this.accion});

  final _AccionDelUsuario accion;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: _separacionUsuario,
      children: [
        Icon(accion.icono, size: _iconoMenu, color: context.tokens.tenue),
        // El menú no pasa de 280px: un título largo se corta, no se desborda.
        Flexible(
          child: Text(
            accion.titulo,
            style: _estiloAccion,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
