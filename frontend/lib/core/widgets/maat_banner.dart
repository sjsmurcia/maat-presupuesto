import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Qué dice un aviso en línea: que algo no deja seguir, que conviene
/// revisarlo, que salió bien o solo el contexto.
enum TonoDeBanner { bloqueo, advertencia, confirmacion, contexto }

typedef _Tinta = Color Function(TokensMaat tokens);

typedef _Pintura = ({_Tinta tinta, _Tinta fondo, IconData icono});

const _relleno = EdgeInsets.symmetric(horizontal: 12, vertical: 8);
const _tamanoIcono = 18.0;
const _separacion = 8.0;

// El color nunca va solo: cada tono lleva también su ícono.
final Map<TonoDeBanner, _Pintura> _pinturas = {
  TonoDeBanner.bloqueo: (
    tinta: (t) => t.descuadre,
    fondo: (t) => t.descuadreFondo,
    icono: Symbols.error,
  ),
  TonoDeBanner.advertencia: (
    tinta: (t) => t.borrador,
    fondo: (t) => t.borradorFondo,
    icono: Symbols.warning,
  ),
  TonoDeBanner.confirmacion: (
    tinta: (t) => t.cuadra,
    fondo: (t) => t.cuadraFondo,
    icono: Symbols.check_circle,
  ),
  TonoDeBanner.contexto: (
    tinta: (t) => t.info,
    fondo: (t) => t.infoFondo,
    icono: Symbols.info,
  ),
};

/// El aviso en línea de una pantalla, con su ícono, un título opcional, el
/// mensaje y las acciones que lo resuelven.
class MaatBanner extends StatelessWidget {
  const MaatBanner({
    required this.tono,
    required this.mensaje,
    this.titulo,
    this.acciones = const [],
    super.key,
  });

  final TonoDeBanner tono;
  final String mensaje;
  final String? titulo;
  final List<Widget> acciones;

  @override
  Widget build(BuildContext context) {
    final pintura = _pinturas[tono]!;
    final tokens = context.tokens;
    final tinta = pintura.tinta(tokens);
    return Container(
      padding: _relleno,
      decoration: BoxDecoration(
        color: pintura.fondo(tokens),
        borderRadius: BorderRadius.circular(MedidasMaat.radio),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: _separacion,
        children: [
          Icon(pintura.icono, size: _tamanoIcono, color: tinta),
          Expanded(
            child: _Contenido(banner: this, tinta: tinta),
          ),
        ],
      ),
    );
  }
}

class _Contenido extends StatelessWidget {
  const _Contenido({required this.banner, required this.tinta});

  final MaatBanner banner;
  final Color tinta;

  @override
  Widget build(BuildContext context) {
    final estilo = TipografiaMaat.celda.copyWith(color: tinta);
    final titulo = banner.titulo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: _separacion,
      children: [
        if (titulo != null)
          Text(titulo, style: estilo.copyWith(fontWeight: FontWeight.w600)),
        Text(banner.mensaje, style: estilo),
        if (banner.acciones.isNotEmpty)
          Wrap(
            spacing: _separacion,
            runSpacing: _separacion,
            children: banner.acciones,
          ),
      ],
    );
  }
}
