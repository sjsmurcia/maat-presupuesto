import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/con_empresa.dart';
import 'package:maat_presupuesto/core/widgets/maat_cabecera.dart';
import 'package:maat_presupuesto/features/cuentas/aplicacion/catalogo_de_cuentas.dart';
import 'package:maat_presupuesto/features/cuentas/aplicacion/ordenar_en_arbol.dart';
import 'package:maat_presupuesto/features/cuentas/datos/cuenta.dart';

const _sangriaPorNivel = 16.0;
// Los 8 del borde más los 24 que el lienzo reserva para la flecha del árbol.
const _inicioDelCodigo = 32.0;
const _rellenoDeLaNota = EdgeInsets.fromLTRB(24, 10, 24, 14);
const _nota =
    'Reciben presupuesto y real las cuentas de detalle de ingreso, costo y '
    'gasto; las de grupo suman a sus hijas. Una cuenta inactiva conserva su '
    'historia, pero no acepta líneas nuevas ni real nuevo.';

typedef _Columna = (
  String titulo,
  double? ancho,
  double inicio,
  Widget Function(EnArbol<Cuenta> fila) celda,
);

// Las columnas del handoff, «2. Catálogo de cuentas»: el encabezado y las
// filas las leen de aquí, así que comparten anchos. Sin ancho, se estira.
const List<_Columna> _columnas = [
  ('Código', 200, _inicioDelCodigo, _Codigo.new),
  ('Nombre de la cuenta', null, 0, _Nombre.new),
];

Color _tintaDe(Cuenta cuenta, TokensMaat tokens) =>
    cuenta.activa ? tokens.texto : tokens.inmutable;

/// El catálogo de cuentas en árbol, de solo lectura: importarlo, renombrar
/// una cuenta e inactivarla todavía no están en la API.
class PantallaCuentas extends StatelessWidget {
  const PantallaCuentas({super.key});

  @override
  Widget build(BuildContext context) =>
      const ConEmpresa(pantalla: _Catalogo.new);
}

class _Catalogo extends ConsumerWidget {
  const _Catalogo(this.empresa);

  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogo = ref.watch(catalogoDeCuentasProvider(empresa.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const MaatCabecera(titulo: 'Catálogo de cuentas'),
        Expanded(
          child: switch (catalogo) {
            AsyncData(:final value) => _Tabla(value),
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

class _Tabla extends StatelessWidget {
  const _Tabla(this.cuentas);

  final List<EnArbol<Cuenta>> cuentas;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Encabezado(),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(
              horizontal: MedidasMaat.margenLateral,
            ),
            itemCount: cuentas.length,
            itemBuilder: (_, indice) => _Fila(cuentas[indice]),
          ),
        ),
        Padding(
          padding: _rellenoDeLaNota,
          child: Text(
            _nota,
            style: TipografiaMaat.nota.copyWith(color: context.tokens.tenue),
          ),
        ),
      ],
    );
  }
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
          for (final (titulo, ancho, inicio, _) in _columnas)
            _Celda(
              ancho: ancho,
              inicio: inicio,
              child: Text(titulo.toUpperCase(), style: estilo),
            ),
        ],
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila(this.fila);

  final EnArbol<Cuenta> fila;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      height: MedidasMaat.filaLectura,
      decoration: BoxDecoration(
        color: fila.elemento.esDetalle ? null : tokens.chrome,
        border: Border(bottom: BorderSide(color: tokens.bordeVar)),
      ),
      child: Row(
        children: [
          for (final (_, ancho, inicio, celda) in _columnas)
            _Celda(ancho: ancho, inicio: inicio, child: celda(fila)),
        ],
      ),
    );
  }
}

class _Celda extends StatelessWidget {
  const _Celda({
    required this.ancho,
    required this.inicio,
    required this.child,
  });

  final double? ancho;
  final double inicio;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final celda = Padding(
      padding: EdgeInsets.only(left: inicio),
      child: Align(alignment: Alignment.centerLeft, child: child),
    );
    final ancho = this.ancho;
    return ancho == null
        ? Expanded(child: celda)
        : SizedBox(width: ancho, child: celda);
  }
}

class _Codigo extends StatelessWidget {
  const _Codigo(this.fila);

  final EnArbol<Cuenta> fila;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(left: _sangriaPorNivel * fila.nivel),
    child: Text(
      fila.elemento.codigo,
      style: TipografiaMaat.codigo.copyWith(
        color: _tintaDe(fila.elemento, context.tokens),
      ),
    ),
  );
}

class _Nombre extends StatelessWidget {
  const _Nombre(this.fila);

  final EnArbol<Cuenta> fila;

  @override
  Widget build(BuildContext context) {
    final cuenta = fila.elemento;
    return Text(
      cuenta.nombre,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TipografiaMaat.celda.copyWith(
        color: _tintaDe(cuenta, context.tokens),
        fontWeight: cuenta.esDetalle ? FontWeight.w400 : FontWeight.w600,
      ),
    );
  }
}
