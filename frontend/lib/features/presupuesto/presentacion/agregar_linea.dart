import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/accion_atenuable.dart';
import 'package:maat_presupuesto/core/widgets/envio_del_dialogo.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/presupuesto/aplicacion/lineas_a_mano.dart';
import 'package:maat_presupuesto/features/presupuesto/aplicacion/presupuesto_provider.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/lineas_a_mano_api.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/campos_de_la_linea.dart';
import 'package:material_symbols_icons/symbols.dart';

const _permisoEditar = 'presupuesto.editar';
const _agregar = 'Agregar línea';
const _mesesDelAnio = 12;
const _separacion = 12.0;
const _separacionCorta = 4.0;
const _estiloTitulo = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);
const _explicacion =
    'Lo que el área responsable va a gastar en una cuenta. El CeCo no va '
    'aquí: va en el asiento.';
const _sinConexion = 'Revisa tu conexión y vuelve a intentarlo.';

/// «Agregar línea»: la captura a mano del borrador, para corregir o agregar
/// lo que no vino en un archivo (D35). Sin presupuesto.editar se ve
/// atenuado: nunca se esconde.
class BotonDeAgregarLinea extends ConsumerWidget {
  const BotonDeAgregarLinea({
    required this.ejercicio,
    required this.empresa,
    super.key,
  });

  final ClaveDelEjercicio ejercicio;
  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AccionAtenuable(
    texto: _agregar,
    icono: Symbols.add,
    alto: MedidasMaat.botonCabecera,
    alTocar: empresa.tienePermiso(_permisoEditar)
        ? () => unawaited(_agregarLinea(context, ref))
        : null,
  );

  /// Al agregarse, el presupuesto se vuelve a pedir con la línea nueva.
  Future<void> _agregarLinea(BuildContext context, WidgetRef ref) async {
    final agregada = await abrirDialogo<bool>(
      context,
      _DialogoDeLinea(ejercicio),
    );
    if ((agregada ?? false) && context.mounted) {
      ref.invalidate(presupuestoProvider(ejercicio));
    }
  }
}

class _DialogoDeLinea extends ConsumerStatefulWidget {
  const _DialogoDeLinea(this.ejercicio);

  final EjercicioDeLasLineas ejercicio;

  @override
  ConsumerState<_DialogoDeLinea> createState() => _EstadoDelDialogo();
}

class _EstadoDelDialogo extends ConsumerState<_DialogoDeLinea>
    with EnvioDelDialogo {
  final _descripcion = TextEditingController();
  final _total = TextEditingController();
  final List<TextEditingController> _meses = [
    for (var mes = 0; mes < _mesesDelAnio; mes++) TextEditingController(),
  ];
  EleccionDeLaLinea _eleccion = sinElegir;
  var _esPorMes = false;

  FormularioDeLinea get _formulario => (
    cuenta: _eleccion.cuenta,
    descripcion: _descripcion.text,
    areaId: _eleccion.areaId,
    esCompartido: _eleccion.esCompartido,
    generico: _eleccion.generico,
    esPorMes: _esPorMes,
    total: _total.text,
    meses: [for (final mes in _meses) mes.text],
  );

  @override
  void dispose() {
    for (final campo in [_descripcion, _total, ..._meses]) {
      campo.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final opciones = ref.watch(
      opcionesDeLaLineaProvider(widget.ejercicio.empresaId),
    );
    return MarcoDelDialogo(
      children: [
        _Titulo(widget.ejercicio.anio),
        switch (opciones) {
          AsyncData(:final value) => CamposDeLaLinea(
            opciones: value,
            eleccion: _eleccion,
            descripcion: _descripcion,
            alElegir: (eleccion) => setState(() => _eleccion = eleccion),
            alCambiar: _refrescar,
          ),
          AsyncError(:final error) => _Rechazo(_mensajeDe(error)),
          _ => const Center(child: CircularProgressIndicator()),
        },
        MontosDeLaLinea(
          esPorMes: _esPorMes,
          total: _total,
          meses: _meses,
          alElegir: (esPorMes) => setState(() => _esPorMes = esPorMes),
          alCambiar: _refrescar,
        ),
        if (rechazo case final rechazo?) _Rechazo(rechazo),
        BotonesDelDialogo(verbo: _agregar, alConfirmar: _agregarSiEstaLista),
      ],
    );
  }

  void _refrescar() => setState(() {});

  /// Null mientras le falta algo al formulario: el verbo se ve atenuado.
  VoidCallback? get _agregarSiEstaLista {
    final nueva = lineaDelFormulario(_formulario);
    if (nueva == null || estaEnviando) return null;
    final api = ref.read(lineasAManoApiProvider);
    return () => unawaited(enviar(() => api.agregar(widget.ejercicio, nueva)));
  }
}

String _mensajeDe(Object error) =>
    error is ErrorDeApi ? error.mensaje : _sinConexion;

class _Rechazo extends StatelessWidget {
  const _Rechazo(this.mensaje);

  final String mensaje;

  @override
  Widget build(BuildContext context) =>
      MaatBanner(tono: TonoDeBanner.bloqueo, mensaje: mensaje);
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.anio);

  final int anio;

  @override
  Widget build(BuildContext context) {
    final tenue = TipografiaMaat.celda.copyWith(color: context.tokens.tenue);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: _separacionCorta,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: _separacion,
          children: [
            const Text('Nueva línea de detalle', style: _estiloTitulo),
            // Solo se abre en el borrador: aprobado, cambia con ajustes (D31).
            Text('Ejercicio $anio · BORRADOR', style: tenue),
          ],
        ),
        Text(_explicacion, style: tenue),
      ],
    );
  }
}
