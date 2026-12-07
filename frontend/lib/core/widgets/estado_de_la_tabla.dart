import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/maat_estado.dart';
import 'package:material_symbols_icons/symbols.dart';

const _rellenoDelEstado = EdgeInsets.only(top: 28);
const _sinRespuesta =
    'El servidor no respondió. Vuelve a intentarlo en un momento.';

/// Un estado va donde estaría la tabla, bajo una línea, arriba a la
/// izquierda.
class MarcoDeEstado extends StatelessWidget {
  const MarcoDeEstado(this.estado, {super.key});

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

/// La tabla no se pudo cargar: dice el mensaje de la API tal cual y ofrece
/// reintentar. Sin respuesta de la API, dice que el servidor no respondió.
class FalloDeCarga extends StatelessWidget {
  const FalloDeCarga({
    required this.titulo,
    required this.error,
    required this.alReintentar,
    super.key,
  });

  final String titulo;
  final Object error;
  final VoidCallback alReintentar;

  @override
  Widget build(BuildContext context) {
    final error = this.error;
    return MarcoDeEstado(
      MaatEstado(
        icono: Symbols.cloud_off,
        titulo: titulo,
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
