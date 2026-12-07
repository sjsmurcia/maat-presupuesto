import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/con_empresa.dart';
import 'package:maat_presupuesto/core/widgets/maat_cabecera.dart';
import 'package:maat_presupuesto/core/widgets/maat_estado.dart';
import 'package:maat_presupuesto/features/reglas/aplicacion/reglas_provider.dart';
import 'package:maat_presupuesto/features/reglas/datos/regla.dart';
import 'package:maat_presupuesto/features/reglas/presentacion/detalle_de_regla.dart';
import 'package:maat_presupuesto/features/reglas/presentacion/editor_de_version.dart';
import 'package:maat_presupuesto/features/reglas/presentacion/lista_de_reglas.dart';
import 'package:maat_presupuesto/features/reglas/presentacion/nueva_regla.dart';
import 'package:material_symbols_icons/symbols.dart';

const _anchoDeLaLista = 300.0;
const _rellenoDelEstado = EdgeInsets.all(MedidasMaat.margenLateral);
const _permisoEditar = 'reglas.editar';

/// Las reglas de distribución del ejercicio: una por gasto, con sus
/// versiones y sus tramos (D42, D43 y D79).
class PantallaReglas extends StatelessWidget {
  const PantallaReglas({super.key});

  @override
  Widget build(BuildContext context) {
    return const ConEmpresa(pantalla: _Reglas.new);
  }
}

class _Reglas extends StatelessWidget {
  const _Reglas(this.empresa);

  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context) {
    final anio = empresa.ejercicioActual;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MaatCabecera(
          titulo: 'Reglas de distribución',
          acciones: [
            // Quien no edita reglas solo las consulta (D83 y D87).
            if (empresa.tienePermiso(_permisoEditar))
              BotonDeNuevaRegla(empresa),
          ],
        ),
        Divider(height: 1, color: context.tokens.borde),
        Expanded(
          child: anio == null
              ? const _Estado(
                  icono: Symbols.event_busy,
                  titulo: 'Todavía no hay ejercicio',
                  cuerpo: 'Las reglas son de un ejercicio: créalo primero.',
                )
              : _ReglasDelEjercicio(empresa, anio: anio),
        ),
      ],
    );
  }
}

class _ReglasDelEjercicio extends ConsumerWidget {
  const _ReglasDelEjercicio(this.empresa, {required this.anio});

  final EmpresaElegida empresa;
  final int anio;

  EjercicioDeLaEmpresa get _ejercicio => (empresaId: empresa.id, anio: anio);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final proveedor = reglasDelEjercicioProvider(_ejercicio);
    return switch (ref.watch(proveedor)) {
      AsyncData(:final value) when value.reglas.isEmpty => _SinReglas(
        anio: anio,
        veTodasLasAreas: empresa.areas == null,
      ),
      AsyncData(:final value) => _ListaYDetalle(
        value,
        alCrearVersion: _alCrearVersion(context, value),
      ),
      AsyncError(:final error) => _FalloDeCarga(
        error: error,
        alReintentar: () => ref.invalidate(proveedor),
      ),
      _ => const Align(
        alignment: Alignment.topCenter,
        child: LinearProgressIndicator(),
      ),
    };
  }

  /// Sin `reglas.editar` o sin mes abierto, «Nueva versión» se ve atenuada.
  ValueChanged<VersionDeRegla>? _alCrearVersion(
    BuildContext context,
    ReglasDelEjercicio datos,
  ) {
    final mesAbierto = empresa.mesAbierto;
    if (!empresa.tienePermiso(_permisoEditar) || mesAbierto == null) {
      return null;
    }
    return (version) => unawaited(
      crearVersionConDialogo(context, (
        ejercicio: _ejercicio,
        mesAbierto: mesAbierto,
        gasto: (generico: version.generico, cuenta: version.cuenta),
        desde: version,
        nombresDeBases: datos.nombresDeBases,
      )),
    );
  }
}

/// La API le manda a cada uno solo las reglas que reparten algo a sus áreas
/// (D87): si no ve todas, que no le llegue ninguna no dice que no haya.
class _SinReglas extends StatelessWidget {
  const _SinReglas({required this.anio, required this.veTodasLasAreas});

  final int anio;
  final bool veTodasLasAreas;

  @override
  Widget build(BuildContext context) {
    if (veTodasLasAreas) {
      return _Estado(
        icono: Symbols.call_split,
        titulo: 'Todavía no hay reglas en $anio',
        cuerpo:
            'Mientras un gasto de un genérico no tenga regla, queda '
            'centralizado en su genérico.',
      );
    }
    return _Estado(
      icono: Symbols.call_split,
      titulo: 'No hay reglas que repartan a tus áreas en $anio',
      cuerpo: 'Ves solo las reglas que reparten algo a tus áreas y sub-áreas.',
    );
  }
}

/// El mensaje de la API tal cual; sin él, el error como llegó.
class _FalloDeCarga extends StatelessWidget {
  const _FalloDeCarga({required this.error, required this.alReintentar});

  final Object error;
  final VoidCallback alReintentar;

  @override
  Widget build(BuildContext context) {
    final error = this.error;
    return _Estado(
      icono: Symbols.error,
      titulo: 'No se pudieron cargar las reglas',
      cuerpo: error is ErrorDeApi ? error.mensaje : '$error',
      acciones: [
        OutlinedButton(
          onPressed: alReintentar,
          child: const Text('Volver a intentar'),
        ),
      ],
    );
  }
}

class _ListaYDetalle extends StatefulWidget {
  const _ListaYDetalle(this.datos, {required this.alCrearVersion});

  final ReglasDelEjercicio datos;
  final ValueChanged<VersionDeRegla>? alCrearVersion;

  @override
  State<_ListaYDetalle> createState() => _ListaYDetalleState();
}

class _ListaYDetalleState extends State<_ListaYDetalle> {
  String? _clave;

  @override
  Widget build(BuildContext context) {
    final reglas = widget.datos.reglas;
    final elegida = reglas.firstWhere(
      (regla) => regla.clave == _clave,
      orElse: () => reglas.first,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: _anchoDeLaLista,
          child: ListaDeReglas(
            reglas: reglas,
            elegida: elegida,
            alElegir: (regla) => setState(() => _clave = regla.clave),
          ),
        ),
        VerticalDivider(width: 1, color: context.tokens.bordeVar),
        Expanded(
          child: DetalleDeRegla(
            key: ValueKey(elegida.clave),
            regla: elegida,
            nombresDeBases: widget.datos.nombresDeBases,
            alCrearVersion: widget.alCrearVersion,
          ),
        ),
      ],
    );
  }
}

class _Estado extends StatelessWidget {
  const _Estado({
    required this.icono,
    required this.titulo,
    required this.cuerpo,
    this.acciones = const [],
  });

  final IconData icono;
  final String titulo;
  final String cuerpo;
  final List<Widget> acciones;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: _rellenoDelEstado,
        child: MaatEstado(
          icono: icono,
          titulo: titulo,
          cuerpo: cuerpo,
          acciones: acciones,
        ),
      ),
    );
  }
}
