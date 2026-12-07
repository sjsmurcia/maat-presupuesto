import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/arbol/ordenar_en_arbol.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/acciones_de_fila.dart';
import 'package:maat_presupuesto/core/widgets/con_empresa.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/maat_cabecera.dart';
import 'package:maat_presupuesto/core/widgets/maat_chip.dart';
import 'package:maat_presupuesto/core/widgets/maat_estado.dart';
import 'package:maat_presupuesto/features/cuentas/aplicacion/catalogo_de_cuentas.dart';
import 'package:maat_presupuesto/features/cuentas/datos/cuenta.dart';
import 'package:maat_presupuesto/features/cuentas/presentacion/acciones_de_la_cuenta.dart';
import 'package:maat_presupuesto/features/cuentas/presentacion/importar_cuentas.dart';
import 'package:maat_presupuesto/features/cuentas/presentacion/nueva_cuenta.dart';
import 'package:material_symbols_icons/symbols.dart';

const _sangriaPorNivel = 16.0;
const _separacion = 14.0;
// Los 8 del borde más los 24 que el lienzo reserva para la flecha del árbol.
const _inicioDelCodigo = 32.0;
const _rellenoDelChip = EdgeInsets.symmetric(horizontal: 6, vertical: 1);
const _rellenoDeLaNota = EdgeInsets.fromLTRB(24, 10, 24, 14);
const _rellenoDelEstado = EdgeInsets.only(top: 28);
const _rellenoDeLasAcciones = EdgeInsets.only(right: 8);
const _rellenoDelBanner = EdgeInsets.fromLTRB(
  MedidasMaat.margenLateral,
  0,
  MedidasMaat.margenLateral,
  12,
);
const _estiloResumen = TextStyle(fontSize: 12);
const _sinRespuesta =
    'El servidor no respondió. Vuelve a intentarlo en un momento.';
const _nota =
    'Reciben presupuesto y real las cuentas de detalle de ingreso, costo y '
    'gasto; las de grupo suman a sus hijas. Una cuenta inactiva conserva su '
    'historia, pero no acepta líneas nuevas ni real nuevo.';

// Una naturaleza que no está aquí va en un chip de contorno, sin color.
final Map<String, Color Function(TokensMaat)> _tintasDeNaturaleza = {
  'INGRESO': (t) => t.natIngreso,
  'COSTO': (t) => t.natCosto,
  'GASTO': (t) => t.natGasto,
};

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
  ('Naturaleza', 110, _separacion, _Naturaleza.new),
  ('Recibe presupuesto', 150, _separacion, _Recibe.new),
  ('Estado', 100, _separacion, _Estado.new),
];

Color _tintaDe(Cuenta cuenta, TokensMaat tokens) =>
    cuenta.activa ? tokens.texto : tokens.inmutable;

/// El catálogo de cuentas en árbol, que entra por archivo con su plantilla
/// y después se mantiene a mano, sin borrar (D39).
class PantallaCuentas extends StatelessWidget {
  const PantallaCuentas({super.key});

  @override
  Widget build(BuildContext context) =>
      const ConEmpresa(pantalla: _Catalogo.new);
}

class _Catalogo extends ConsumerStatefulWidget {
  const _Catalogo(this.empresa);

  final EmpresaElegida empresa;

  @override
  ConsumerState<_Catalogo> createState() => _EstadoDelCatalogo();
}

class _EstadoDelCatalogo extends ConsumerState<_Catalogo> {
  String? _rechazoDeLaPlantilla;

  @override
  Widget build(BuildContext context) {
    final catalogo = ref.watch(catalogoDeCuentasProvider(widget.empresa.id));
    final rechazo = _rechazoDeLaPlantilla;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _cabecera(catalogo.value),
        if (rechazo != null)
          Padding(
            padding: _rellenoDelBanner,
            child: MaatBanner(tono: TonoDeBanner.bloqueo, mensaje: rechazo),
          ),
        Expanded(child: _cuerpo(catalogo)),
      ],
    );
  }

  Widget _cuerpo(AsyncValue<List<EnArbol<Cuenta>>> catalogo) =>
      switch (catalogo) {
        AsyncData(value: []) => _SinCuentas(widget.empresa.nombre),
        AsyncData(:final value) => _Tabla(value, empresa: widget.empresa),
        AsyncError(:final error) => _FalloDeCarga(
          error,
          alReintentar: () =>
              ref.invalidate(catalogoDeCuentasProvider(widget.empresa.id)),
        ),
        _ => const Align(
          alignment: Alignment.topCenter,
          child: LinearProgressIndicator(),
        ),
      };

  MaatCabecera _cabecera(List<EnArbol<Cuenta>>? cuentas) => MaatCabecera(
    titulo: 'Catálogo de cuentas',
    estado: _Resumen(cuentas),
    acciones: [
      BotonDeNuevaCuenta(empresa: widget.empresa, cuentas: cuentas ?? const []),
      BotonDeLaPlantillaDeCuentas(
        empresa: widget.empresa,
        alTerminar: (rechazo) {
          if (mounted) setState(() => _rechazoDeLaPlantilla = rechazo);
        },
      ),
      BotonDeImportarCuentas(empresa: widget.empresa),
    ],
  );
}

class _Resumen extends StatelessWidget {
  const _Resumen(this.cuentas);

  final List<EnArbol<Cuenta>>? cuentas;

  @override
  Widget build(BuildContext context) {
    final todas = cuentas ?? const [];
    final deDetalle = todas.where((fila) => fila.elemento.esDetalle).length;
    return Text(
      switch (cuentas) {
        null => '',
        [] => 'Sin cuentas todavía',
        _ => '$deDetalle cuentas de detalle · ${todas.length} en total',
      },
      style: _estiloResumen.copyWith(color: context.tokens.tenue),
    );
  }
}

class _Tabla extends StatelessWidget {
  const _Tabla(this.cuentas, {required this.empresa});

  final List<EnArbol<Cuenta>> cuentas;
  final EmpresaElegida empresa;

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
            itemBuilder: (_, indice) =>
                _Fila(cuentas[indice], empresa: empresa),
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
          const SizedBox(width: MedidasMaat.accionesDeFila),
        ],
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila(this.fila, {required this.empresa});

  final EnArbol<Cuenta> fila;
  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return FilaConAcciones(
      constructor: (opacidad) => Container(
        height: MedidasMaat.filaLectura,
        decoration: BoxDecoration(
          color: fila.elemento.esDetalle ? null : tokens.chrome,
          border: Border(bottom: BorderSide(color: tokens.bordeVar)),
        ),
        child: Row(
          children: [
            for (final (_, ancho, inicio, celda) in _columnas)
              _Celda(ancho: ancho, inicio: inicio, child: celda(fila)),
            Container(
              width: MedidasMaat.accionesDeFila,
              padding: _rellenoDeLasAcciones,
              child: Opacity(
                opacity: opacidad,
                child: AccionesDeLaCuenta(fila.elemento, empresa: empresa),
              ),
            ),
          ],
        ),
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

class _Naturaleza extends StatelessWidget {
  const _Naturaleza(this.fila);

  final EnArbol<Cuenta> fila;

  @override
  Widget build(BuildContext context) {
    final naturaleza = fila.elemento.naturaleza;
    final tinta = _tintasDeNaturaleza[naturaleza]?.call(context.tokens);
    if (tinta == null) {
      return MaatChip.conTexto(naturaleza, TonoDeChip.contorno);
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: tinta),
        borderRadius: BorderRadius.circular(MedidasMaat.radio),
      ),
      child: Padding(
        padding: _rellenoDelChip,
        child: Text(
          naturaleza,
          style: TipografiaMaat.chip.copyWith(color: tinta),
        ),
      ),
    );
  }
}

class _Recibe extends StatelessWidget {
  const _Recibe(this.fila);

  final EnArbol<Cuenta> fila;

  @override
  Widget build(BuildContext context) {
    final recibe = fila.elemento.recibePresupuesto;
    final tokens = context.tokens;
    return Text(
      recibe ? 'Sí' : 'No',
      style: TipografiaMaat.celda.copyWith(
        color: recibe ? tokens.texto : tokens.tenue,
      ),
    );
  }
}

class _Estado extends StatelessWidget {
  const _Estado(this.fila);

  final EnArbol<Cuenta> fila;

  @override
  Widget build(BuildContext context) => fila.elemento.activa
      ? const SizedBox.shrink()
      : const MaatChip(EstadoChip.inactiva);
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

class _SinCuentas extends StatelessWidget {
  const _SinCuentas(this.empresa);

  final String empresa;

  @override
  Widget build(BuildContext context) => _MarcoDeEstado(
    MaatEstado(
      icono: Symbols.account_tree,
      titulo: '$empresa todavía no tiene catálogo de cuentas',
      cuerpo:
          'Descarga la plantilla, llénala y súbela con «Importar catálogo». '
          'Sin catálogo no se puede presupuestar ni cargar el real.',
    ),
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
        titulo: 'No se pudo cargar el catálogo de cuentas',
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
