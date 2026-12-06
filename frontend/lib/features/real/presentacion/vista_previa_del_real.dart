import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/fechas/meses.dart';
import 'package:maat_presupuesto/core/montos/montos.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/maat_pie_de_accion.dart';
import 'package:maat_presupuesto/features/real/datos/vista_previa.dart';
import 'package:maat_presupuesto/features/real/presentacion/accion_atenuable.dart';
import 'package:maat_presupuesto/features/real/presentacion/textos_del_real.dart';
import 'package:material_symbols_icons/symbols.dart';

const _margen = EdgeInsets.fromLTRB(24, 14, 24, 12);
const _margenDeLaTabla = EdgeInsets.fromLTRB(24, 0, 24, 12);
const _separacion = 12.0;
const _separacionDeCifras = 32.0;
const _tamanoIcono = 18.0;
const _anchoDeLaFila = 56.0;
const _altoDeFilaDeError = 40.0;
const _estiloTenue = TextStyle(fontSize: 12.5);

/// La vista previa del archivo, que todavía no se guardó: sus cifras, sus
/// errores fila por fila y, al pie, subir otro o confirmar la carga (D40).
/// Sin [alConfirmar], como mientras la carga va en camino, confirmar se ve
/// atenuado.
class VistaPreviaDelReal extends StatelessWidget {
  const VistaPreviaDelReal({
    required this.nombre,
    required this.vista,
    required this.anio,
    required this.alElegirOtro,
    required this.alConfirmar,
    super.key,
  });

  final String nombre;
  final VistaPrevia vista;
  final int anio;
  final VoidCallback? alElegirOtro;
  final VoidCallback? alConfirmar;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: _Contenido(nombre: nombre, vista: vista, anio: anio),
        ),
        _Pie(
          vista: vista,
          anio: anio,
          alElegirOtro: alElegirOtro,
          alConfirmar: alConfirmar,
        ),
      ],
    );
  }
}

/// Lo que se desplaza: el archivo, sus cifras y la tabla de errores.
class _Contenido extends StatelessWidget {
  const _Contenido({
    required this.nombre,
    required this.vista,
    required this.anio,
  });

  final String nombre;
  final VistaPrevia vista;
  final int anio;

  @override
  Widget build(BuildContext context) {
    final errores = vista.errores;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: _margen,
          sliver: SliverList.list(
            children: [
              _ArchivoLeido(nombre: nombre, vista: vista, anio: anio),
              _Resumen(vista: vista, anio: anio),
              _Cifras(vista: vista),
              if (vista.tieneErrores) const _EncabezadoDeErrores(),
            ],
          ),
        ),
        SliverPadding(
          padding: _margenDeLaTabla,
          sliver: SliverList.builder(
            itemCount: errores.length,
            itemBuilder: (_, i) => _FilaDeError(errores[i]),
          ),
        ),
      ],
    );
  }
}

class _ArchivoLeido extends StatelessWidget {
  const _ArchivoLeido({
    required this.nombre,
    required this.vista,
    required this.anio,
  });

  final String nombre;
  final VistaPrevia vista;
  final int anio;

  @override
  Widget build(BuildContext context) {
    final tenue = context.tokens.tenue;
    return Wrap(
      spacing: _separacion,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Icon(Symbols.description, size: _tamanoIcono, color: tenue),
        Text(nombre, style: TipografiaMaat.codigo),
        Text(
          'Real de ${mesYAnio(vista.mes, anio)} · vista previa: todavía no se '
          'guardó nada',
          style: _estiloTenue.copyWith(color: tenue),
        ),
      ],
    );
  }
}

/// Con errores, no deja seguir; sin errores, avisa que reemplaza (D41).
class _Resumen extends StatelessWidget {
  const _Resumen({required this.vista, required this.anio});

  final VistaPrevia vista;
  final int anio;

  @override
  Widget build(BuildContext context) {
    final cantidad = vista.errores.length;
    final banner = vista.tieneErrores
        ? MaatBanner(
            tono: TonoDeBanner.bloqueo,
            titulo:
                'El archivo tiene $cantidad ${cantidad == 1 ? 'fila' : 'filas'}'
                ' con error',
            mensaje:
                'No se cargó ninguna fila. Corrige el archivo y vuelve a '
                'subirlo completo: el real de un mes entra entero o no '
                'entra, para que cuadre con el libro.',
          )
        : MaatBanner(
            tono: TonoDeBanner.confirmacion,
            mensaje:
                'El archivo no tiene errores. Si ${mesYAnio(vista.mes, anio)}'
                ' ya tenía un real cargado, este archivo lo reemplaza '
                'completo.',
          );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: _separacion),
      child: banner,
    );
  }
}

class _Cifras extends StatelessWidget {
  const _Cifras({required this.vista});

  final VistaPrevia vista;

  @override
  Widget build(BuildContext context) {
    final cifras = [
      ('Total neto', 'L ${formatearMonto(vista.total)}'),
      ('Movimientos', formatearCantidad(vista.movimientos)),
      ('Líneas de balance ignoradas', formatearCantidad(vista.ignoradas)),
      ('Filas con error', formatearCantidad(vista.errores.length)),
    ];
    final tenue = context.tokens.tenue;
    return Wrap(
      spacing: _separacionDeCifras,
      runSpacing: _separacion,
      children: [
        for (final (etiqueta, valor) in cifras)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                etiqueta.toUpperCase(),
                style: TipografiaMaat.encabezado.copyWith(color: tenue),
              ),
              Text(valor, style: TipografiaMaat.cifraResumen),
            ],
          ),
      ],
    );
  }
}

class _EncabezadoDeErrores extends StatelessWidget {
  const _EncabezadoDeErrores();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final linea = BorderSide(color: tokens.borde);
    final estilo = TipografiaMaat.encabezado.copyWith(color: tokens.tenue);
    return Container(
      height: MedidasMaat.encabezadoTabla,
      margin: const EdgeInsets.only(top: _separacion * 2),
      decoration: BoxDecoration(
        border: Border(top: linea, bottom: linea),
      ),
      child: Row(
        spacing: _separacion,
        children: [
          SizedBox(
            width: _anchoDeLaFila,
            child: Text('FILA', textAlign: TextAlign.right, style: estilo),
          ),
          Text('QUÉ PASA', style: estilo),
        ],
      ),
    );
  }
}

/// El mensaje va tal cual lo manda la API.
class _FilaDeError extends StatelessWidget {
  const _FilaDeError(this.error);

  final ErrorDeFila error;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      height: _altoDeFilaDeError,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: tokens.bordeVar)),
      ),
      child: Row(
        spacing: _separacion,
        children: [
          SizedBox(
            width: _anchoDeLaFila,
            child: Text(
              formatearCantidad(error.fila),
              textAlign: TextAlign.right,
              style: TipografiaMaat.codigo.copyWith(color: tokens.tenue),
            ),
          ),
          Expanded(
            child: Text(
              error.mensaje,
              style: _estiloTenue.copyWith(color: tokens.descuadre),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pie extends StatelessWidget {
  const _Pie({
    required this.vista,
    required this.anio,
    required this.alElegirOtro,
    required this.alConfirmar,
  });

  final VistaPrevia vista;
  final int anio;
  final VoidCallback? alElegirOtro;
  final VoidCallback? alConfirmar;

  @override
  Widget build(BuildContext context) {
    final tieneErrores = vista.tieneErrores;
    return MaatPieDeAccion(
      inicio: Text(
        tieneErrores
            ? 'No se cargó nada. Corrige el archivo y súbelo de nuevo.'
            : '${formatearCantidad(vista.movimientos)} movimientos listos '
                  'para ${mesYAnio(vista.mes, anio)}.',
        style: _estiloTenue,
      ),
      acciones: [
        OutlinedButton(
          onPressed: alElegirOtro,
          child: Text(
            tieneErrores ? 'Subir el archivo corregido' : 'Subir otro archivo',
          ),
        ),
        AccionAtenuable(
          texto: 'Confirmar la carga',
          alTocar: tieneErrores ? null : alConfirmar,
        ),
      ],
    );
  }
}
