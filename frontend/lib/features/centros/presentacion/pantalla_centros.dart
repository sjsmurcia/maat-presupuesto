import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/con_empresa.dart';
import 'package:maat_presupuesto/core/widgets/maat_cabecera.dart';
import 'package:maat_presupuesto/features/centros/aplicacion/catalogo_de_centros.dart';
import 'package:maat_presupuesto/features/centros/aplicacion/ordenar_en_arbol.dart';
import 'package:maat_presupuesto/features/centros/datos/centro.dart';

const _sangriaPorNivel = 16.0;
// Los 8 del borde más los 24 que el lienzo reserva para la flecha del árbol.
const _inicioDelArbol = 32.0;
const _rellenoDeLaNota = EdgeInsets.fromLTRB(24, 10, 24, 14);
const _margenDeLaTabla = EdgeInsets.fromLTRB(24, 12, 24, 0);
const _notaDeCentros =
    'Todos los centros reciben movimiento; el primer nivel es la unidad de '
    'negocio y los totales suben por el árbol. Un específico guarda su gasto, '
    'un genérico reparte cada gasto con su regla (una por gasto) y un '
    'institucional no se reparte por política. En un genérico, el área '
    'responsable es el dueño: explica el gasto compartido si se dispara.';

typedef _Columna<T> = (
  String titulo,
  double? ancho,
  double inicio,
  Widget Function(EnArbol<T> fila) celda,
);

/// Los centros y las áreas, de solo lectura: importar, crear y editar
/// todavía no están en la API.
class PantallaCentros extends StatelessWidget {
  const PantallaCentros({super.key});

  @override
  Widget build(BuildContext context) =>
      const ConEmpresa(pantalla: _Catalogo.new);
}

class _Catalogo extends ConsumerWidget {
  const _Catalogo(this.empresa);

  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogo = ref.watch(catalogoDeCentrosProvider(empresa.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const MaatCabecera(titulo: 'Centros y áreas'),
        Expanded(
          child: switch (catalogo) {
            AsyncData(:final value) => _Centros(value),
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

class _Centros extends StatelessWidget {
  const _Centros(this.catalogo);

  final CatalogoDeCentros catalogo;

  @override
  Widget build(BuildContext context) {
    return _Tabla<Centro>(
      filas: catalogo.centros,
      nota: _notaDeCentros,
      columnas: [
        ('Código', 150, _inicioDelArbol, _Codigo.new),
        (
          'Nombre del centro',
          null,
          0,
          (fila) => _Nombre(fila.elemento.nombre, nivel: fila.nivel),
        ),
      ],
    );
  }
}

/// La tabla de un árbol. El encabezado y las filas leen las mismas
/// columnas, así que comparten anchos; sin ancho, una columna se estira.
class _Tabla<T> extends StatelessWidget {
  const _Tabla({
    required this.filas,
    required this.columnas,
    required this.nota,
  });

  final List<EnArbol<T>> filas;
  final List<_Columna<T>> columnas;
  final String nota;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: _margenDeLaTabla,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Encabezado(columnas),
          Expanded(
            child: ListView.builder(
              itemCount: filas.length,
              itemBuilder: (_, indice) => _Fila(filas[indice], columnas),
            ),
          ),
          Padding(
            padding: _rellenoDeLaNota,
            child: Text(
              nota,
              style: TipografiaMaat.nota.copyWith(color: context.tokens.tenue),
            ),
          ),
        ],
      ),
    );
  }
}

class _Encabezado<T> extends StatelessWidget {
  const _Encabezado(this.columnas);

  final List<_Columna<T>> columnas;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final borde = BorderSide(color: tokens.borde);
    final estilo = TipografiaMaat.encabezado.copyWith(color: tokens.tenue);
    return Container(
      height: MedidasMaat.encabezadoTabla,
      decoration: BoxDecoration(
        border: Border(top: borde, bottom: borde),
      ),
      child: Row(
        children: [
          for (final (titulo, ancho, inicio, _) in columnas)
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

/// El primer nivel del árbol, la unidad de negocio en los centros, va en
/// chrome (decisión 8).
class _Fila<T> extends StatelessWidget {
  const _Fila(this.fila, this.columnas);

  final EnArbol<T> fila;
  final List<_Columna<T>> columnas;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      height: MedidasMaat.filaLectura,
      decoration: BoxDecoration(
        color: fila.nivel == 0 ? tokens.chrome : null,
        border: Border(bottom: BorderSide(color: tokens.bordeVar)),
      ),
      child: Row(
        children: [
          for (final (_, ancho, inicio, celda) in columnas)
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

  final EnArbol<Centro> fila;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(left: _sangriaPorNivel * fila.nivel),
    child: Text(
      fila.elemento.codigo,
      style: TipografiaMaat.codigo.copyWith(color: context.tokens.texto),
    ),
  );
}

/// El nombre va en 600 en el primer nivel.
class _Nombre extends StatelessWidget {
  const _Nombre(this.texto, {required this.nivel});

  final String texto;
  final int nivel;

  @override
  Widget build(BuildContext context) => Text(
    texto,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TipografiaMaat.celda.copyWith(
      color: context.tokens.texto,
      fontWeight: nivel == 0 ? FontWeight.w600 : FontWeight.w400,
    ),
  );
}
