import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/maat_estado.dart';
import 'package:maat_presupuesto/features/acceso/aplicacion/cerrar_sesion.dart';
import 'package:maat_presupuesto/features/acceso/aplicacion/empresas_provider.dart';
import 'package:maat_presupuesto/features/acceso/datos/empresa_con_acceso.dart';
import 'package:maat_presupuesto/features/acceso/presentacion/boton_de_nueva_empresa.dart';
import 'package:maat_presupuesto/features/acceso/presentacion/ejercicio_en_palabras.dart';
import 'package:material_symbols_icons/symbols.dart';

const _anchoTarjeta = 560.0;
const _paddingTarjeta = 24.0;
const _altoFila = 54.0;
const _ladoIniciales = 34.0;
const _icono = 18.0;
const _separacion = 12.0;
const _separacionTitulo = 16.0;
const _espacioAntesDelPie = 56.0;
const _paddingEstado = EdgeInsets.only(top: 18);
const _margenEstado = EdgeInsets.only(top: 22);
const _esquinas = BorderRadius.all(Radius.circular(MedidasMaat.radio));
const _estiloNombre = TextStyle(fontSize: 14, fontWeight: FontWeight.w500);
const _estiloIniciales = TextStyle(fontSize: 12, fontWeight: FontWeight.w600);
const _estiloDetalle = TextStyle(fontSize: 12);
const _creaEmpresas = 'empresas.crear';
const _sinRespuesta =
    'El servidor no respondió. Vuelve a intentarlo en un momento.';

/// Elige la empresa en la que se trabaja, entre las que el usuario tiene
/// acceso (D24), y entra a su tablero.
class PantallaEmpresa extends ConsumerWidget {
  const PantallaEmpresa({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final empresas = ref.watch(empresasProvider);
    return Scaffold(
      backgroundColor: context.tokens.chrome,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(_paddingTarjeta),
          child: _Tarjeta(
            child: switch (empresas) {
              AsyncData(value: []) => const _SinEmpresas(),
              AsyncData(:final value) => _Lista(empresas: value),
              AsyncError(:final error) => _FalloDeCarga(error: error),
              _ => const Padding(
                padding: EdgeInsets.only(top: _separacionTitulo),
                child: LinearProgressIndicator(),
              ),
            },
          ),
        ),
      ),
    );
  }
}

/// Sale aunque la API falle: lo local siempre se limpia (D54).
Future<void> _cerrarSesion(BuildContext context, WidgetRef ref) async {
  await ref.read(cerrarSesionProvider)();
  if (context.mounted) context.go('/login');
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: _anchoTarjeta),
      padding: const EdgeInsets.all(_paddingTarjeta),
      decoration: BoxDecoration(
        color: context.tokens.surface,
        border: Border.all(color: context.tokens.borde),
        borderRadius: _esquinas,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Elige la empresa', style: TipografiaMaat.tituloPantalla),
          child,
        ],
      ),
    );
  }
}

class _Lista extends ConsumerStatefulWidget {
  const _Lista({required this.empresas});

  final List<EmpresaConAcceso> empresas;

  @override
  ConsumerState<_Lista> createState() => _EstadoLista();
}

class _EstadoLista extends ConsumerState<_Lista> {
  var _busqueda = '';

  @override
  Widget build(BuildContext context) {
    final empresas = widget.empresas;
    final correo = ref.watch(sesionProvider)?.correo ?? '';
    final cantidad = empresas.length == 1
        ? '1 empresa'
        : '${empresas.length} empresas';
    final visibles = empresas.where(
      (fila) => fila.empresa.nombre.toLowerCase().contains(_busqueda),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Cabecera(
          texto: '$cantidad con acceso para $correo',
          puedeCrear: empresas.any(
            (fila) => fila.empresa.permisos.contains(_creaEmpresas),
          ),
        ),
        _Busqueda(
          alCambiar: (texto) => setState(() => _busqueda = texto.toLowerCase()),
        ),
        Divider(height: 1, color: context.tokens.borde),
        for (final fila in visibles) _Fila(fila: fila),
        const _Pie(),
      ],
    );
  }
}

/// Cuántas empresas tiene y, si alguno de sus accesos crea empresas,
/// «Nueva empresa» (D135).
class _Cabecera extends StatelessWidget {
  const _Cabecera({required this.texto, required this.puedeCrear});

  final String texto;
  final bool puedeCrear;

  @override
  Widget build(BuildContext context) => Row(
    spacing: _separacion,
    children: [
      Expanded(
        child: Text(
          texto,
          style: _estiloDetalle.copyWith(color: context.tokens.tenue),
        ),
      ),
      if (puedeCrear) const BotonDeNuevaEmpresa(),
    ],
  );
}

class _Busqueda extends StatelessWidget {
  const _Busqueda({required this.alCambiar});

  final ValueChanged<String> alCambiar;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(
        top: _separacionTitulo,
        bottom: _separacion,
      ),
      child: TextField(
        onChanged: alCambiar,
        decoration: InputDecoration(
          isDense: true,
          constraints: const BoxConstraints.tightFor(
            height: MedidasMaat.campoAcceso,
          ),
          hintText: 'Buscar por nombre: escribe para filtrar',
          prefixIcon: Icon(Symbols.search, size: _icono, color: tokens.tenue),
          enabledBorder: OutlineInputBorder(
            borderRadius: _esquinas,
            borderSide: BorderSide(color: tokens.borde),
          ),
        ),
      ),
    );
  }
}

class _Fila extends ConsumerWidget {
  const _Fila({required this.fila});

  final EmpresaConAcceso fila;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    return InkWell(
      onTap: () {
        ref.read(sesionProvider.notifier).elegirEmpresa(fila.empresa);
        context.go('/tablero');
      },
      child: Container(
        height: _altoFila,
        padding: const EdgeInsets.symmetric(horizontal: _separacion),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: tokens.bordeVar)),
        ),
        child: Row(
          spacing: _separacion,
          children: [
            _Iniciales(nombre: fila.empresa.nombre),
            Expanded(child: _NombreYRol(fila: fila)),
            Icon(Symbols.chevron_right, size: _icono, color: tokens.tenue),
          ],
        ),
      ),
    );
  }
}

/// Las iniciales de las dos primeras palabras: «Empresa Demo» da «ED».
class _Iniciales extends StatelessWidget {
  const _Iniciales({required this.nombre});

  final String nombre;

  @override
  Widget build(BuildContext context) {
    final iniciales = nombre
        .split(' ')
        .where((palabra) => palabra.isNotEmpty)
        .take(2)
        .map((palabra) => palabra[0])
        .join()
        .toUpperCase();
    return Container(
      width: _ladoIniciales,
      height: _ladoIniciales,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border.all(color: context.tokens.borde),
        borderRadius: _esquinas,
      ),
      child: Text(iniciales, style: _estiloIniciales),
    );
  }
}

class _NombreYRol extends StatelessWidget {
  const _NombreYRol({required this.fila});

  final EmpresaConAcceso fila;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          fila.empresa.nombre,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _estiloNombre,
        ),
        Text(
          '${fila.empresa.rol} · ${describirEjercicio(fila.empresa)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _estiloDetalle.copyWith(color: context.tokens.tenue),
        ),
      ],
    );
  }
}

class _Pie extends ConsumerWidget {
  const _Pie();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      margin: const EdgeInsets.only(top: _espacioAntesDelPie),
      padding: const EdgeInsets.only(top: _separacion),
      alignment: Alignment.centerRight,
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.tokens.borde)),
      ),
      child: TextButton(
        onPressed: () => unawaited(_cerrarSesion(context, ref)),
        child: const Text('Cerrar sesión'),
      ),
    );
  }
}

/// Un estado en lugar de la lista, bajo la línea, dentro de la tarjeta.
class _Estado extends StatelessWidget {
  const _Estado({required this.child});

  final MaatEstado child;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: _margenEstado,
      padding: _paddingEstado,
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.tokens.borde)),
      ),
      child: child,
    );
  }
}

class _SinEmpresas extends ConsumerWidget {
  const _SinEmpresas();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _Estado(
      child: MaatEstado(
        icono: Symbols.lock,
        titulo: 'Tu usuario no tiene empresas asignadas',
        cuerpo:
            'Cada empresa guarda sus datos aparte y solo entras a las que te '
            'asignaron. Pídele acceso al administrador de tu firma; cuando te '
            'lo dé, la empresa aparece aquí.',
        acciones: [
          OutlinedButton(
            onPressed: () => unawaited(_cerrarSesion(context, ref)),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
  }
}

/// El mensaje es el de la API, tal cual; sin respuesta, el del lienzo.
class _FalloDeCarga extends ConsumerWidget {
  const _FalloDeCarga({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fallo = error;
    return _Estado(
      child: MaatEstado(
        icono: Symbols.cloud_off,
        titulo: 'No se pudieron cargar tus empresas',
        cuerpo: fallo is ErrorDeApi ? fallo.mensaje : _sinRespuesta,
        acciones: [
          OutlinedButton(
            onPressed: () => ref.invalidate(empresasProvider),
            child: const Text('Reintentar'),
          ),
          TextButton(
            onPressed: () => unawaited(_cerrarSesion(context, ref)),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
  }
}
