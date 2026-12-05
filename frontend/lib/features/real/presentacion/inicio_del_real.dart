import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/features/real/presentacion/accion_atenuable.dart';
import 'package:maat_presupuesto/features/real/presentacion/textos_del_real.dart';
import 'package:material_symbols_icons/symbols.dart';

const _margen = EdgeInsets.fromLTRB(24, 18, 24, 24);
const _separacion = 10.0;
const _rellenoDeLaZona = EdgeInsets.symmetric(horizontal: 20, vertical: 28);
const _tamanoIcono = 24.0;
const _anchoDelNombre = 140.0;
const _altoDeColumna = 30.0;
const _estiloSubtitulo = TextStyle(fontSize: 14, fontWeight: FontWeight.w600);
const _estiloInvitacion = TextStyle(fontSize: 14, fontWeight: FontWeight.w500);
const _estiloExplicacion = TextStyle(fontSize: 12.5, height: 1.5);

/// Las columnas del archivo, como las lee `backend/archivo_del_real.py`.
const _columnas = [
  ('comprobante', 'el número del asiento'),
  ('fecha', 'dd/mm/aaaa o aaaa-mm-dd, dentro del mes que cargas'),
  ('descripcion', 'la del asiento, como en el libro'),
  ('cuenta', 'de detalle y activa, de ingreso, costo o gasto'),
  ('centro_costo', 'un centro del árbol; el área sale de él'),
  ('debe', 'el monto, con 2 decimales como máximo'),
  ('haber', 'el monto, con 2 decimales como máximo'),
  ('descripcion_linea', 'opcional: el detalle de la línea'),
];

/// Antes de elegir un archivo: dónde subirlo, las columnas que espera y,
/// arriba, el [aviso] de lo que pasó con el último.
class InicioDelReal extends StatelessWidget {
  const InicioDelReal({
    required this.mes,
    required this.anio,
    required this.alElegir,
    this.aviso,
    super.key,
  });

  /// El mes abierto; null si el ejercicio tiene los 12 meses cerrados.
  final int? mes;
  final int anio;
  final VoidCallback? alElegir;
  final Widget? aviso;

  @override
  Widget build(BuildContext context) {
    final mesAbierto = mes;
    return ListView(
      padding: _margen,
      children: [
        ?aviso,
        if (aviso != null) const SizedBox(height: _separacion),
        Text(
          mesAbierto == null
              ? 'Subir el real'
              : 'Subir el real de ${mesYAnio(mesAbierto, anio)}',
          style: _estiloSubtitulo,
        ),
        const SizedBox(height: _separacion),
        _ZonaDeArchivo(alElegir: alElegir),
        const _Columnas(),
      ],
    );
  }
}

class _ZonaDeArchivo extends StatelessWidget {
  const _ZonaDeArchivo({required this.alElegir});

  final VoidCallback? alElegir;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      padding: _rellenoDeLaZona,
      decoration: BoxDecoration(
        border: Border.all(color: tokens.borde),
        borderRadius: BorderRadius.circular(MedidasMaat.radio),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: _separacion,
        children: [
          Icon(Symbols.upload_file, size: _tamanoIcono, color: tokens.tenue),
          const Text('Elige el archivo del mes', style: _estiloInvitacion),
          const Text(
            'Excel (.xlsx) o CSV, ya en lempiras, con las mismas columnas que '
            'la importación de asientos de Maat más el centro. Una fila por '
            'línea del asiento. Antes de guardar nada verás los errores fila '
            'por fila.',
            style: _estiloExplicacion,
          ),
          AccionAtenuable(texto: 'Elegir archivo', alTocar: alElegir),
        ],
      ),
    );
  }
}

class _Columnas extends StatelessWidget {
  const _Columnas();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final linea = Border(bottom: BorderSide(color: tokens.bordeVar));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: _separacion * 2),
        Text(
          'COLUMNAS QUE ESPERA, POR NOMBRE EN EL ENCABEZADO',
          style: TipografiaMaat.encabezado.copyWith(color: tokens.tenue),
        ),
        for (final (nombre, regla) in _columnas)
          Container(
            height: _altoDeColumna,
            decoration: BoxDecoration(border: linea),
            child: Row(
              children: [
                SizedBox(
                  width: _anchoDelNombre,
                  child: Text(nombre, style: TipografiaMaat.codigo),
                ),
                Expanded(child: Text(regla, style: TipografiaMaat.celda)),
              ],
            ),
          ),
      ],
    );
  }
}
