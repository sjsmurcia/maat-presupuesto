import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/widgets/maat_estado.dart';
import 'package:material_symbols_icons/symbols.dart';

const _relleno = EdgeInsets.symmetric(horizontal: MedidasMaat.margenLateral);

const _sinRespuesta =
    'El servidor no respondió. Nada quedó a medio guardar: los reportes solo '
    'leen. Vuelve a intentarlo en un momento.';

/// El 409 del presupuesto sin aprobar (D108) o de un mes que todavía no se
/// abre (D105) es una respuesta, no un fallo.
const _noSeVeTodavia = 409;

/// Ninguna de las áreas que el usuario ve tiene algo que comparar.
class EstadoVacio extends StatelessWidget {
  const EstadoVacio({required this.anio, super.key});

  final int anio;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: _relleno,
      child: MaatEstado(
        icono: Symbols.bar_chart,
        titulo: 'Tus áreas no tienen nada que comparar en $anio',
        cuerpo:
            'No hay cuentas presupuestadas ni real en sus CeCos hasta el mes '
            'elegido. Si esperabas ver cifras, revisa el presupuesto.',
        acciones: [
          FilledButton(
            onPressed: () => context.go('/presupuesto'),
            child: const Text('Ver el presupuesto'),
          ),
        ],
      ),
    );
  }
}

/// El reporte no llegó. Un 409 muestra el mensaje de la API tal cual;
/// cualquier otro error deja reintentar.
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
        ErrorDeApi(codigo: _noSeVeTodavia, :final mensaje) => MaatEstado(
          icono: Symbols.lock,
          titulo: 'Los reportes todavía no se ven',
          cuerpo: mensaje,
        ),
        _ => MaatEstado(
          icono: Symbols.cloud_off,
          titulo: 'No se pudo cargar el reporte',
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

/// Sin `reportes.ver` no se pide el reporte (D136).
class EstadoSinPermiso extends StatelessWidget {
  const EstadoSinPermiso({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: MedidasMaat.cabeceraPadding,
      child: MaatEstado(
        icono: Symbols.lock,
        titulo: 'No tienes acceso a los reportes',
        cuerpo: 'Ver los reportes pide el permiso reportes.ver.',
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
        icono: Symbols.bar_chart,
        titulo: 'Todavía no hay ejercicio de este año',
        cuerpo:
            'Los reportes se ven desde que el presupuesto del ejercicio se '
            'aprueba.',
      ),
    );
  }
}
