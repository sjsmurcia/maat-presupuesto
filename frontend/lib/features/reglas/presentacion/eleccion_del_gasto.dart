import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/reglas/aplicacion/reglas_provider.dart';
import 'package:maat_presupuesto/features/reglas/presentacion/editor_de_version.dart';

const _estiloTitulo = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);
const _separacion = 12.0;
const _separacionDelTitulo = 4.0;
const _sinGenericos =
    'La empresa no tiene genéricos activos: un gasto compartido se reparte '
    'desde su genérico. Créalo primero en Centros.';

/// Pide el genérico y la cuenta de una regla nueva: una regla por gasto
/// (D42). Da el gasto elegido; con «Cancelar», Esc o el velo, null.
Future<GastoDeLaRegla?> elegirElGastoConDialogo(
  BuildContext context, {
  required String empresaId,
  required Set<GastoDeLaRegla> conRegla,
}) => abrirDialogo<GastoDeLaRegla>(
  context,
  _Eleccion(empresaId: empresaId, conRegla: conRegla),
);

class _Eleccion extends ConsumerStatefulWidget {
  const _Eleccion({required this.empresaId, required this.conRegla});

  final String empresaId;

  /// Los gastos que ya tienen regla: no se ofrecen, porque se cambian con
  /// «Nueva versión» (D133).
  final Set<GastoDeLaRegla> conRegla;

  @override
  ConsumerState<_Eleccion> createState() => _EstadoDeLaEleccion();
}

class _EstadoDeLaEleccion extends ConsumerState<_Eleccion> {
  String? _generico;
  String? _cuenta;

  @override
  Widget build(BuildContext context) {
    final gasto = _gasto;
    return MarcoDelDialogo(
      children: [
        const _Titulo(),
        switch (ref.watch(opcionesDeLaReglaNuevaProvider(widget.empresaId))) {
          AsyncData(:final value) when value.genericos.isEmpty =>
            const MaatBanner(
              tono: TonoDeBanner.advertencia,
              mensaje: _sinGenericos,
            ),
          AsyncData(:final value) => _Campos(
            genericos: _conSuCodigo(value.genericos),
            cuentas: _conSuCodigo(value.cuentas, sinRegla: true),
            gasto: (generico: _generico, cuenta: _cuenta),
            alElegirGenerico: _elegirGenerico,
            alElegirCuenta: (cuenta) => setState(() => _cuenta = cuenta),
          ),
          AsyncError(:final error) => MaatBanner(
            tono: TonoDeBanner.bloqueo,
            mensaje: error is ErrorDeApi ? error.mensaje : '$error',
          ),
          _ => const LinearProgressIndicator(),
        },
        BotonesDelDialogo(
          verbo: 'Seguir',
          alConfirmar: gasto == null
              ? null
              : () => Navigator.of(context).pop(gasto),
        ),
      ],
    );
  }

  GastoDeLaRegla? get _gasto => switch ((_generico, _cuenta)) {
    (final generico?, final cuenta?) => (generico: generico, cuenta: cuenta),
    _ => null,
  };

  bool _tieneRegla(String generico, String cuenta) =>
      widget.conRegla.contains((generico: generico, cuenta: cuenta));

  /// Cada código con el texto que se ve. Con [sinRegla], quedan fuera las
  /// cuentas que el genérico elegido ya tiene con regla.
  Map<String, String> _conSuCodigo(
    Map<String, String> nombres, {
    bool sinRegla = false,
  }) {
    final generico = _generico;
    return {
      for (final MapEntry(key: codigo, value: nombre) in nombres.entries)
        if (!sinRegla || generico == null || !_tieneRegla(generico, codigo))
          codigo: '$codigo · $nombre',
    };
  }

  void _elegirGenerico(String generico) => setState(() {
    _generico = generico;
    final cuenta = _cuenta;
    if (cuenta != null && _tieneRegla(generico, cuenta)) _cuenta = null;
  });
}

/// Las dos listas, cada una con lo elegido hasta ahora.
class _Campos extends StatelessWidget {
  const _Campos({
    required this.genericos,
    required this.cuentas,
    required this.gasto,
    required this.alElegirGenerico,
    required this.alElegirCuenta,
  });

  final Map<String, String> genericos;
  final Map<String, String> cuentas;
  final ({String? generico, String? cuenta}) gasto;
  final ValueChanged<String> alElegirGenerico;
  final ValueChanged<String> alElegirCuenta;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: _separacion,
      children: [
        CampoDelDialogo(
          rotulo: 'Genérico',
          child: ListaDelDialogo<String>(
            key: const ValueKey('generico'),
            valor: gasto.generico,
            opciones: genericos,
            pista: 'Elige el genérico',
            alElegir: alElegirGenerico,
          ),
        ),
        CampoDelDialogo(
          rotulo: 'Cuenta',
          child: ListaDelDialogo<String>(
            key: const ValueKey('cuenta'),
            valor: gasto.cuenta,
            opciones: cuentas,
            pista: 'Elige la cuenta',
            alElegir: alElegirCuenta,
          ),
        ),
      ],
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: _separacionDelTitulo,
      children: [
        const Text('Nueva regla', style: _estiloTitulo),
        Text(
          'Una regla es de un genérico y una cuenta. Las cuentas que el '
          'genérico ya tiene con regla no salen aquí: se cambian con «Nueva '
          'versión».',
          style: TipografiaMaat.celda.copyWith(color: context.tokens.tenue),
        ),
      ],
    );
  }
}
