import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/arbol/ordenar_en_arbol.dart';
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
import 'package:maat_presupuesto/features/centros/aplicacion/catalogo_de_centros.dart';
import 'package:maat_presupuesto/features/centros/datos/area.dart';
import 'package:maat_presupuesto/features/centros/datos/centro.dart';
import 'package:maat_presupuesto/features/centros/datos/vista_previa_del_arbol.dart';
import 'package:maat_presupuesto/features/centros/presentacion/acciones_del_area.dart';
import 'package:maat_presupuesto/features/centros/presentacion/acciones_del_centro.dart';
import 'package:maat_presupuesto/features/centros/presentacion/importar_del_arbol.dart';
import 'package:maat_presupuesto/features/centros/presentacion/nueva_area.dart';
import 'package:maat_presupuesto/features/centros/presentacion/nuevo_centro.dart';
import 'package:material_symbols_icons/symbols.dart';

const _sangriaPorNivel = 16.0;
const _separacion = 12.0;
// Los 8 del borde más los 24 que el lienzo reserva para la flecha del árbol.
const _inicioDelArbol = 32.0;
const _altoDePestana = 38.0;
const _rellenoDePestana = EdgeInsets.symmetric(horizontal: 14);
// En el orden de `Arbol`: la cabecera sabe por el índice de la pestaña qué
// plantilla baja y qué archivo importa.
const _pestanas = [
  Tab(height: _altoDePestana, text: 'Centros'),
  Tab(height: _altoDePestana, text: 'Áreas'),
];
const _rellenoDelFallo = EdgeInsets.all(MedidasMaat.margenLateral);
const _rellenoDelBanner = EdgeInsets.fromLTRB(
  MedidasMaat.margenLateral,
  0,
  MedidasMaat.margenLateral,
  12,
);
const _rellenoDeLaNota = EdgeInsets.fromLTRB(24, 10, 24, 14);
const _margenDeLaTabla = EdgeInsets.fromLTRB(24, 12, 24, 0);
const _rellenoDeLasAcciones = EdgeInsets.only(right: 8);
const _notaDeCentros =
    'Todos los centros reciben movimiento; el primer nivel es la unidad de '
    'negocio y los totales suben por el árbol. Un específico guarda su gasto, '
    'un genérico reparte cada gasto con su regla (una por gasto) y un '
    'institucional no se reparte por política. En un genérico, el área '
    'responsable es el dueño: explica el gasto compartido si se dispara.';
const _notaDeAreas =
    'Las áreas son un árbol aparte del de centros: los totales suben por aquí '
    'y reorganizar los centros no mueve a nadie de área. Cada CeCo pertenece '
    'a una sola área y el área sale del CeCo, no se digita en el asiento. '
    'Cualquier área, de cualquier nivel, puede tener CeCos y presupuestar.';

// El tipo de cada centro con su chip (decisión 10). Un tipo que no está
// aquí se muestra tal cual, en un chip de contorno.
const Map<String, EstadoChip> _chipsDeTipo = {
  'ESPECIFICO': EstadoChip.especifico,
  'GENERICO': EstadoChip.generico,
  'INSTITUCIONAL': EstadoChip.institucional,
  'CEBE': EstadoChip.cebe,
};

typedef _Columna<T> = (
  String titulo,
  double? ancho,
  double inicio,
  Widget Function(EnArbol<T> fila) celda,
);

/// Los centros y las áreas, en dos pestañas. Cada árbol entra por archivo,
/// con su plantilla (D39 y D121).
class PantallaCentros extends StatelessWidget {
  const PantallaCentros({super.key});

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
    final catalogo = ref.watch(catalogoDeCentrosProvider(widget.empresa.id));
    final rechazo = _rechazoDeLaPlantilla;
    return DefaultTabController(
      length: _pestanas.length,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Cabecera(
            widget.empresa,
            catalogo: catalogo.value,
            alTerminarLaPlantilla: (rechazo) {
              if (mounted) setState(() => _rechazoDeLaPlantilla = rechazo);
            },
          ),
          if (rechazo != null)
            Padding(
              padding: _rellenoDelBanner,
              child: MaatBanner(tono: TonoDeBanner.bloqueo, mensaje: rechazo),
            ),
          Expanded(child: _cuerpo(catalogo)),
        ],
      ),
    );
  }

  Widget _cuerpo(AsyncValue<CatalogoDeCentros> catalogo) {
    final empresaId = widget.empresa.id;
    return switch (catalogo) {
      AsyncData(:final value) => _Pestanas(value, empresa: widget.empresa),
      AsyncError(:final error) => _FalloDeCarga(
        mensajeDelFallo(error),
        alReintentar: () =>
            ref.invalidate(catalogoDeCentrosProvider(empresaId)),
      ),
      _ => const Align(
        alignment: Alignment.topCenter,
        child: LinearProgressIndicator(),
      ),
    };
  }
}

/// Las acciones de la cabecera son las del árbol de la pestaña abierta.
class _Cabecera extends StatelessWidget {
  const _Cabecera(
    this.empresa, {
    required this.catalogo,
    required this.alTerminarLaPlantilla,
  });

  final EmpresaElegida empresa;

  /// Null mientras carga.
  final CatalogoDeCentros? catalogo;
  final ValueChanged<String?> alTerminarLaPlantilla;

  @override
  Widget build(BuildContext context) {
    final pestanas = DefaultTabController.of(context);
    return ListenableBuilder(
      listenable: pestanas,
      builder: (_, _) {
        final arbol = Arbol.values[pestanas.index];
        return MaatCabecera(
          titulo: 'Centros y áreas',
          acciones: [
            BotonDeLaPlantillaDelArbol(
              empresa: empresa,
              arbol: arbol,
              alTerminar: alTerminarLaPlantilla,
            ),
            BotonDeImportarElArbol(empresa: empresa, arbol: arbol),
            _nuevo(arbol),
          ],
        );
      },
    );
  }

  /// El botón principal: agrega uno a mano al árbol de la pestaña.
  Widget _nuevo(Arbol arbol) => switch (arbol) {
    Arbol.centros => BotonDeNuevoCentro(empresa: empresa, catalogo: catalogo),
    Arbol.areas => BotonDeNuevaArea(empresa: empresa, catalogo: catalogo),
  };
}

class _FalloDeCarga extends StatelessWidget {
  const _FalloDeCarga(this.mensaje, {required this.alReintentar});

  final String mensaje;
  final VoidCallback alReintentar;

  @override
  Widget build(BuildContext context) => Padding(
    padding: _rellenoDelFallo,
    child: MaatEstado(
      icono: Symbols.cloud_off,
      titulo: 'No se pudieron cargar los centros y las áreas',
      cuerpo: mensaje,
      acciones: [
        OutlinedButton(
          onPressed: alReintentar,
          child: const Text('Reintentar'),
        ),
      ],
    ),
  );
}

class _Pestanas extends StatelessWidget {
  const _Pestanas(this.catalogo, {required this.empresa});

  final CatalogoDeCentros catalogo;
  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _BarraDePestanas(),
        Expanded(
          child: TabBarView(
            children: [
              _Centros(catalogo, empresa: empresa),
              _Areas(catalogo.areas, empresa: empresa),
            ],
          ),
        ),
      ],
    );
  }
}

class _BarraDePestanas extends StatelessWidget {
  const _BarraDePestanas();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: tokens.borde)),
      ),
      child: TabBar(
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        padding: const EdgeInsets.symmetric(
          horizontal: MedidasMaat.margenLateral,
        ),
        labelPadding: _rellenoDePestana,
        dividerHeight: 0,
        indicator: UnderlineTabIndicator(
          borderSide: BorderSide(
            color: tokens.accion,
            width: MedidasMaat.marca,
          ),
        ),
        labelColor: tokens.texto,
        unselectedLabelColor: tokens.tenue,
        labelStyle: TipografiaMaat.celda.copyWith(fontWeight: FontWeight.w500),
        unselectedLabelStyle: TipografiaMaat.celda,
        tabs: _pestanas,
      ),
    );
  }
}

class _Centros extends StatelessWidget {
  const _Centros(this.catalogo, {required this.empresa});

  final CatalogoDeCentros catalogo;
  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context) {
    return _Tabla<Centro>(
      filas: catalogo.centros,
      nota: _notaDeCentros,
      acciones: (fila) => AccionesDelCentro(
        fila.elemento,
        catalogo: catalogo,
        empresa: empresa,
      ),
      columnas: [
        ('Código', 150, _inicioDelArbol, _Codigo.new),
        ('Nombre del centro', null, 0, _NombreDeCentro.new),
        ('Tipo', 130, _separacion, _Tipo.new),
        (
          'Área responsable',
          250,
          _separacion,
          (fila) => _Texto(catalogo.nombreDeArea(fila.elemento.areaId)),
        ),
      ],
    );
  }
}

class _Areas extends StatelessWidget {
  const _Areas(this.areas, {required this.empresa});

  final List<EnArbol<Area>> areas;
  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context) {
    return _Tabla<Area>(
      filas: areas,
      nota: _notaDeAreas,
      acciones: (fila) => AccionesDelArea(fila.elemento, empresa: empresa),
      columnas: const [('Área', null, _inicioDelArbol, _NombreDeArea.new)],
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
    required this.acciones,
  });

  final List<EnArbol<T>> filas;
  final List<_Columna<T>> columnas;
  final String nota;

  /// Las de cada fila, en la última columna.
  final Widget Function(EnArbol<T> fila) acciones;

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
              itemBuilder: (_, indice) =>
                  _Fila(filas[indice], columnas, acciones: acciones),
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
          const SizedBox(width: MedidasMaat.accionesDeFila),
        ],
      ),
    );
  }
}

/// El primer nivel del árbol, la unidad de negocio en los centros, va en
/// chrome (decisión 8).
class _Fila<T> extends StatelessWidget {
  const _Fila(this.fila, this.columnas, {required this.acciones});

  final EnArbol<T> fila;
  final List<_Columna<T>> columnas;
  final Widget Function(EnArbol<T> fila) acciones;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return FilaConAcciones(
      constructor: (opacidad) => Container(
        height: MedidasMaat.filaLectura,
        decoration: BoxDecoration(
          color: fila.nivel == 0 ? tokens.chrome : null,
          border: Border(bottom: BorderSide(color: tokens.bordeVar)),
        ),
        child: Row(
          children: [
            for (final (_, ancho, inicio, celda) in columnas)
              _Celda(ancho: ancho, inicio: inicio, child: celda(fila)),
            Container(
              width: MedidasMaat.accionesDeFila,
              padding: _rellenoDeLasAcciones,
              child: Opacity(opacity: opacidad, child: acciones(fila)),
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

class _NombreDeCentro extends StatelessWidget {
  const _NombreDeCentro(this.fila);

  final EnArbol<Centro> fila;

  @override
  Widget build(BuildContext context) => _Nombre(
    fila.elemento.nombre,
    nivel: fila.nivel,
    inactivo: fila.elemento.activo
        ? null
        : const MaatChip.conTexto('INACTIVO', TonoDeChip.inmutable),
  );
}

class _NombreDeArea extends StatelessWidget {
  const _NombreDeArea(this.fila);

  final EnArbol<Area> fila;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(left: _sangriaPorNivel * fila.nivel),
    child: _Nombre(
      fila.elemento.nombre,
      nivel: fila.nivel,
      inactivo: fila.elemento.activa
          ? null
          : const MaatChip(EstadoChip.inactiva),
    ),
  );
}

/// El nombre va en 600 en el primer nivel y lleva su chip si está inactivo.
class _Nombre extends StatelessWidget {
  const _Nombre(this.texto, {required this.nivel, required this.inactivo});

  final String texto;
  final int nivel;
  final Widget? inactivo;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: _separacion,
    children: [
      Flexible(
        child: Text(
          texto,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TipografiaMaat.celda.copyWith(
            color: context.tokens.texto,
            fontWeight: nivel == 0 ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
      ?inactivo,
    ],
  );
}

class _Tipo extends StatelessWidget {
  const _Tipo(this.fila);

  final EnArbol<Centro> fila;

  @override
  Widget build(BuildContext context) {
    final tipo = fila.elemento.tipo;
    final estado = _chipsDeTipo[tipo];
    return estado == null
        ? MaatChip.conTexto(tipo, TonoDeChip.contorno)
        : MaatChip(estado);
  }
}

class _Texto extends StatelessWidget {
  const _Texto(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Text(
    texto,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TipografiaMaat.celda.copyWith(color: context.tokens.texto),
  );
}
