import 'package:flutter/widgets.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';

/// La cabecera de una pantalla: el título con su estado a la izquierda y
/// los filtros y las acciones a la derecha. Si no caben en la línea, bajan
/// a la siguiente en vez de desbordarse.
class MaatCabecera extends StatelessWidget {
  const MaatCabecera({
    required this.titulo,
    this.estado,
    this.filtros = const [],
    this.acciones = const [],
    super.key,
  });

  final String titulo;

  /// El chip de lo que muestra la pantalla (BORRADOR, CERRADO).
  final Widget? estado;
  final List<Widget> filtros;
  final List<Widget> acciones;

  @override
  Widget build(BuildContext context) {
    final derecha = [...filtros, ...acciones];
    // Ocupa todo el ancho: sin eso, el Wrap se encoge a lo que tiene y no
    // queda espacio para llevar las acciones a la derecha.
    return Container(
      width: double.infinity,
      padding: MedidasMaat.cabeceraPadding,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: MedidasMaat.cabeceraGap,
        runSpacing: MedidasMaat.cabeceraGap,
        children: [
          _Grupo([Text(titulo, style: TipografiaMaat.tituloPantalla), ?estado]),
          if (derecha.isNotEmpty) _Grupo(derecha),
        ],
      ),
    );
  }
}

class _Grupo extends StatelessWidget {
  const _Grupo(this.piezas);

  final List<Widget> piezas;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: MedidasMaat.cabeceraGap,
      runSpacing: MedidasMaat.cabeceraGap,
      children: piezas,
    );
  }
}
