import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/widgets/maat_estado.dart';
import 'package:material_symbols_icons/symbols.dart';

const _relleno = EdgeInsets.symmetric(horizontal: MedidasMaat.margenLateral);

const _sinRespuesta =
    'El servidor no respondió. Nada quedó a medio guardar: el tablero solo '
    'lee. Vuelve a intentarlo en un momento.';

/// El 409 del presupuesto sin aprobar (D108) es una respuesta, no un fallo.
const _presupuestoSinAprobar = 409;

/// No hay nada que comparar: el área elegida no tiene nada propio, o
/// ninguna de las que el usuario ve tiene algo, así que la API no trae
/// ninguna.
class EstadoVacio extends StatelessWidget {
  const EstadoVacio({required this.anio, required this.area, super.key});

  final int anio;

  /// Null cuando la respuesta no trae ninguna área.
  final String? area;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: _relleno,
      child: MaatEstado(
        icono: Symbols.monitoring,
        titulo: area == null
            ? 'Tus áreas no tienen nada que comparar en $anio'
            : '$area no tiene nada propio que comparar en $anio',
        cuerpo:
            'No hay cuentas presupuestadas, gastos compartidos ni real en sus '
            'CeCos. Si esperabas ver cifras, revisa las líneas de detalle o '
            'los CeCos asignados.',
        acciones: [
          FilledButton(
            onPressed: () => context.go('/presupuesto'),
            child: const Text('Ver el presupuesto'),
          ),
          TextButton(
            onPressed: () => context.go('/centros'),
            child: const Text('Ver sus CeCos'),
          ),
        ],
      ),
    );
  }
}

/// El tablero no llegó. El presupuesto sin aprobar muestra el mensaje de la
/// API tal cual; cualquier otro error deja reintentar.
class EstadoDeFallo extends StatelessWidget {
  const EstadoDeFallo(this.error, {required this.alReintentar, super.key});

  final Object error;
  final VoidCallback alReintentar;

  @override
  Widget build(BuildContext context) {
    final error = this.error;
    return Padding(
      padding: _relleno,
      child: switch (error) {
        ErrorDeApi(codigo: _presupuestoSinAprobar, :final mensaje) =>
          MaatEstado(
            icono: Symbols.lock,
            titulo: 'El tablero todavía no se ve',
            cuerpo: mensaje,
          ),
        _ => MaatEstado(
          icono: Symbols.cloud_off,
          titulo: 'No se pudo cargar el tablero',
          cuerpo: error is ErrorDeApi ? error.mensaje : _sinRespuesta,
          acciones: [
            OutlinedButton(
              onPressed: alReintentar,
              child: const Text('Reintentar'),
            ),
          ],
        ),
      },
    );
  }
}

/// Sin `tablero.ver` no se pide el tablero (D52).
class EstadoSinPermiso extends StatelessWidget {
  const EstadoSinPermiso({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: MedidasMaat.cabeceraPadding,
      child: MaatEstado(
        icono: Symbols.lock,
        titulo: 'No tienes acceso al tablero',
        cuerpo: 'Ver el tablero pide el permiso tablero.ver.',
      ),
    );
  }
}

/// Sin ejercicio del año no hay a qué ruta llamar (D61).
class EstadoSinEjercicio extends StatelessWidget {
  const EstadoSinEjercicio({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: MedidasMaat.cabeceraPadding,
      child: MaatEstado(
        icono: Symbols.monitoring,
        titulo: 'Todavía no hay ejercicio de este año',
        cuerpo:
            'El tablero se ve desde que el presupuesto del ejercicio se '
            'aprueba.',
      ),
    );
  }
}
