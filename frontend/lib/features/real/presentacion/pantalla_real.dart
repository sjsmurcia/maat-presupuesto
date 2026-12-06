import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/archivos/elegir_archivo.dart';
import 'package:maat_presupuesto/core/fechas/meses.dart';
import 'package:maat_presupuesto/core/montos/montos.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/widgets/con_empresa.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/maat_cabecera.dart';
import 'package:maat_presupuesto/core/widgets/maat_chip.dart';
import 'package:maat_presupuesto/core/widgets/maat_dialogo_confirmar.dart';
import 'package:maat_presupuesto/core/widgets/maat_estado.dart';
import 'package:maat_presupuesto/features/real/aplicacion/carga_del_real_provider.dart';
import 'package:maat_presupuesto/features/real/presentacion/historial_del_real.dart';
import 'package:maat_presupuesto/features/real/presentacion/inicio_del_real.dart';
import 'package:maat_presupuesto/features/real/presentacion/textos_del_real.dart';
import 'package:maat_presupuesto/features/real/presentacion/vista_previa_del_real.dart';
import 'package:material_symbols_icons/symbols.dart';

/// La carga del real del mes abierto: elegir el archivo, ver su vista
/// previa y confirmarlo (D40 y D41).
class PantallaReal extends StatelessWidget {
  const PantallaReal({super.key});

  @override
  Widget build(BuildContext context) {
    return ConEmpresa(
      pantalla: (empresa) => switch (empresa.ejercicioActual) {
        final int anio => _CargaDelReal(empresa: empresa, anio: anio),
        null => const _SinEjercicio(),
      },
    );
  }
}

class _CargaDelReal extends ConsumerWidget {
  const _CargaDelReal({required this.empresa, required this.anio});

  final EmpresaElegida empresa;
  final int anio;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mes = empresa.mesAbierto;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MaatCabecera(
          titulo: 'Carga del real',
          estado: mes == null
              ? null
              : MaatChip.conTexto(
                  '${mesYAnio(mes, anio).toUpperCase()} · ABIERTO',
                  TonoDeChip.cuadra,
                ),
        ),
        const Divider(height: 1),
        Expanded(
          child: _Paso(empresa: empresa, anio: anio),
        ),
      ],
    );
  }
}

/// Lo que se ve en cada paso de la carga.
class _Paso extends ConsumerWidget {
  const _Paso({required this.empresa, required this.anio});

  final EmpresaElegida empresa;
  final int anio;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paso = ref.watch(cargaDelRealProvider);
    final alElegir = empresa.tienePermiso('real.cargar')
        ? () => _elegirArchivo(ref)
        : null;
    return switch (paso) {
      EnVistaPrevia() => _vistaPrevia(context, ref, paso, alElegir),
      SinArchivo(:final rechazo) => _Inicio(
        empresa: empresa,
        anio: anio,
        alElegir: alElegir,
        aviso: rechazo == null
            ? null
            : MaatBanner(tono: TonoDeBanner.bloqueo, mensaje: rechazo),
      ),
      Cargado() => _Inicio(
        empresa: empresa,
        anio: anio,
        alElegir: alElegir,
        aviso: _AvisoDeCargado(paso: paso, anio: anio),
      ),
    };
  }

  /// Mientras la carga va en camino, el pie no deja subir otro archivo ni
  /// confirmar de nuevo.
  Widget _vistaPrevia(
    BuildContext context,
    WidgetRef ref,
    EnVistaPrevia paso,
    VoidCallback? alElegir,
  ) {
    final estaLibre = !paso.estaConfirmando;
    return VistaPreviaDelReal(
      nombre: paso.archivo.nombre,
      vista: paso.vista,
      anio: anio,
      alElegirOtro: estaLibre ? alElegir : null,
      alConfirmar: estaLibre ? () => _confirmar(context, ref, paso) : null,
    );
  }

  /// El puerto se lee aquí, en la pantalla, que es donde un test lo cambia.
  Future<void> _elegirArchivo(WidgetRef ref) => ref
      .read(cargaDelRealProvider.notifier)
      .elegirArchivo(
        ref.read(elegirArchivoProvider),
      );

  Future<void> _confirmar(
    BuildContext context,
    WidgetRef ref,
    EnVistaPrevia paso,
  ) async {
    final vista = paso.vista;
    final mes = mesYAnio(vista.mes, anio);
    final esConfirmada = await confirmarConDialogo(
      context,
      titulo: '¿Confirmar el real de $mes?',
      mensaje:
          'Los ${formatearCantidad(vista.movimientos)} movimientos, '
          'L ${formatearMonto(vista.total)} netos, quedan como el real de '
          '$mes. El tablero los muestra desde ya y las reglas se aplican al '
          'cerrar el mes. Mientras siga abierto puedes subir otro archivo, '
          'y reemplaza a este completo.',
      verbo: 'Confirmar la carga',
    );
    if (esConfirmada) await ref.read(cargaDelRealProvider.notifier).confirmar();
  }
}

/// Dónde subir el archivo a la izquierda y el historial a la derecha.
class _Inicio extends StatelessWidget {
  const _Inicio({
    required this.empresa,
    required this.anio,
    required this.alElegir,
    required this.aviso,
  });

  final EmpresaElegida empresa;
  final int anio;
  final VoidCallback? alElegir;
  final Widget? aviso;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: InicioDelReal(
            mes: empresa.mesAbierto,
            anio: anio,
            alElegir: alElegir,
            aviso: aviso,
          ),
        ),
        Expanded(
          child: HistorialDelReal(
            anio: anio,
            puedeVerlo: empresa.tienePermiso('real.cargar'),
          ),
        ),
      ],
    );
  }
}

class _AvisoDeCargado extends StatelessWidget {
  const _AvisoDeCargado({required this.paso, required this.anio});

  final Cargado paso;
  final int anio;

  @override
  Widget build(BuildContext context) {
    final vista = paso.vista;
    final mes = mesYAnio(vista.mes, anio);
    return MaatBanner(
      tono: TonoDeBanner.confirmacion,
      titulo: 'Se cargó el real de $mes',
      mensaje:
          '${paso.archivo.nombre}: ${formatearCantidad(vista.movimientos)} '
          'movimientos y L ${formatearMonto(vista.total)} netos. Si subes '
          'otro archivo de $mes, reemplaza a este completo.',
    );
  }
}

class _SinEjercicio extends StatelessWidget {
  const _SinEjercicio();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: MedidasMaat.cabeceraPadding,
      child: MaatEstado(
        icono: Symbols.event_busy,
        titulo: 'Sin ejercicio actual',
        cuerpo:
            'El real se carga en el mes abierto del ejercicio de este año, '
            'y todavía no existe.',
      ),
    );
  }
}
