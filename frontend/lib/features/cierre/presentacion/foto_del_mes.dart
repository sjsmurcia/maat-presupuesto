import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/avisos/motivos.dart';
import 'package:maat_presupuesto/core/fechas/meses.dart';
import 'package:maat_presupuesto/core/montos/montos.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/features/cierre/aplicacion/vista_del_mes.dart';
import 'package:maat_presupuesto/features/cierre/datos/foto_del_cierre.dart';
import 'package:maat_presupuesto/features/cierre/presentacion/tabla_de_la_foto.dart';

const _relleno = EdgeInsets.symmetric(horizontal: MedidasMaat.margenLateral);
const _rellenoDelTitulo = EdgeInsets.only(top: 14, bottom: 8);
const _separacion = 8.0;
const _estiloTitulo = TextStyle(fontSize: 14, fontWeight: FontWeight.w600);

/// La foto del mes elegido. La del abierto es la vista previa, que no se
/// guarda; la de un cerrado es la guardada y solo se lee (D21).
class FotoDelMes extends StatelessWidget {
  const FotoDelMes({required this.vista, required this.anio, super.key});

  final VistaDelMes vista;
  final int anio;

  @override
  Widget build(BuildContext context) {
    final foto = vista.foto;
    return ListView(
      padding: _relleno,
      children: [
        if (foto.avisos.isNotEmpty) _Avisos(foto: foto, anio: anio),
        _Titulo(
          foto.estaCerrado ? 'Foto del cierre' : 'Vista previa del reparto',
        ),
        TablaDeLaFoto(foto: foto, areas: vista.areas),
      ],
    );
  }
}

/// Lo que se queda en los genéricos avisa, pero no impide cerrar (D12).
class _Avisos extends StatelessWidget {
  const _Avisos({required this.foto, required this.anio});

  final FotoDelCierre foto;
  final int anio;

  @override
  Widget build(BuildContext context) {
    final titulo = foto.estaCerrado
        ? 'Avisos del cierre'
        : 'Antes de cerrar ${nombreDelMes(foto.mes)} $anio';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: _separacion,
      children: [
        _Titulo(titulo),
        for (final aviso in foto.avisos)
          MaatBanner(
            tono: TonoDeBanner.advertencia,
            titulo: '${aviso.generico} · cuenta ${aviso.cuenta}',
            mensaje: _explicar(aviso),
          ),
      ],
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: _rellenoDelTitulo,
      child: Text(texto, style: _estiloTitulo),
    );
  }
}

String _explicar(AvisoDelCierre aviso) =>
    '${motivoEnPalabras(aviso.motivo)} Real L ${formatearMonto(aviso.real)} '
    '· presupuesto L ${formatearMonto(aviso.presupuesto)}';
