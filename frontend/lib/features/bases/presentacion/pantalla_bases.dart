import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/con_empresa.dart';
import 'package:maat_presupuesto/core/widgets/estado_de_la_tabla.dart';
import 'package:maat_presupuesto/core/widgets/maat_cabecera.dart';
import 'package:maat_presupuesto/core/widgets/maat_estado.dart';
import 'package:maat_presupuesto/features/bases/aplicacion/bases_del_ejercicio.dart';
import 'package:maat_presupuesto/features/bases/datos/base_de_reparto.dart';
import 'package:maat_presupuesto/features/bases/presentacion/acciones_de_bases.dart';
import 'package:maat_presupuesto/features/bases/presentacion/version_de_la_base.dart';
import 'package:material_symbols_icons/symbols.dart';

const _permisoEditar = 'reglas.editar';
const List<String> _permisosQueVen = [_permisoEditar, 'tablero.ver'];
const _estiloDelNombre = TextStyle(fontSize: 15, fontWeight: FontWeight.w600);
const _rellenoDeLaBase = EdgeInsets.only(top: 18, bottom: 6);

const _sinPermiso = MarcoDeEstado(
  MaatEstado(
    icono: Symbols.lock,
    titulo: 'No tienes acceso a las bases',
    cuerpo: 'Ver las bases pide el permiso reglas.editar o tablero.ver.',
  ),
);

const _sinEjercicio = MarcoDeEstado(
  MaatEstado(
    icono: Symbols.event_busy,
    titulo: 'Todavía no hay ejercicio',
    cuerpo: 'Las versiones de una base son de un ejercicio: créalo primero.',
  ),
);

const _sinBases = MarcoDeEstado(
  MaatEstado(
    icono: Symbols.scale,
    titulo: 'Todavía no hay bases',
    cuerpo: 'Una base reparte un gasto por los valores de cada centro.',
  ),
);

/// Las bases de reparto del ejercicio, cada una con sus versiones: las
/// vigentes y las reemplazadas como historial (D44, D79 y D84). La API ya
/// filtra las que ve cada uno (D87 y D92 a D94).
class PantallaBases extends StatelessWidget {
  const PantallaBases({super.key});

  @override
  Widget build(BuildContext context) => const ConEmpresa(pantalla: _Bases.new);
}

class _Bases extends StatelessWidget {
  const _Bases(this.empresa);

  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context) {
    final puedeVer = _permisosQueVen.any(empresa.tienePermiso);
    final ejercicio = switch (empresa.ejercicioActual) {
      final int anio => (empresaId: empresa.id, anio: anio),
      null => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MaatCabecera(
          titulo: 'Bases de reparto',
          acciones: [
            // Quien no edita las bases solo las consulta (D83 y D87).
            if (ejercicio != null && empresa.tienePermiso(_permisoEditar))
              BotonDeNuevaBase(ejercicio),
          ],
        ),
        Expanded(
          child: switch ((puedeVer, ejercicio)) {
            (false, _) => _sinPermiso,
            (true, null) => _sinEjercicio,
            (true, final ejercicio?) => _Carga(empresa, ejercicio),
          },
        ),
      ],
    );
  }
}

class _Carga extends ConsumerWidget {
  const _Carga(this.empresa, this.ejercicio);

  final EmpresaElegida empresa;
  final EjercicioDeLaEmpresa ejercicio;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final proveedor = basesDelEjercicioProvider(ejercicio);
    return switch (ref.watch(proveedor)) {
      AsyncData(value: []) => _sinBases,
      AsyncData(:final value) => _Lista(value, empresa, ejercicio),
      AsyncError(:final error) => FalloDeCarga(
        titulo: 'No se pudieron cargar las bases',
        error: error,
        alReintentar: () => ref.invalidate(proveedor),
      ),
      _ => const Align(
        alignment: Alignment.topCenter,
        child: LinearProgressIndicator(),
      ),
    };
  }
}

class _Lista extends StatelessWidget {
  const _Lista(this.bases, this.empresa, this.ejercicio);

  final List<BaseDeReparto> bases;
  final EmpresaElegida empresa;
  final EjercicioDeLaEmpresa ejercicio;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.symmetric(horizontal: MedidasMaat.margenLateral),
    children: [
      for (final base in bases)
        _Base(
          base,
          nuevaVersion: empresa.tienePermiso(_permisoEditar)
              ? BotonDeNuevaVersion(
                  base,
                  ejercicio: ejercicio,
                  mesAbierto: empresa.mesAbierto,
                )
              : null,
        ),
    ],
  );
}

class _Base extends StatelessWidget {
  const _Base(this.base, {required this.nuevaVersion});

  final BaseDeReparto base;
  final Widget? nuevaVersion;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: _rellenoDeLaBase,
        child: Row(
          children: [
            Expanded(
              child: Text(
                base.nombre,
                style: _estiloDelNombre.copyWith(color: context.tokens.texto),
              ),
            ),
            ?nuevaVersion,
          ],
        ),
      ),
      for (final version in base.versiones) VersionDeLaBase(version),
      if (base.versiones.isEmpty)
        Text(
          'Sin versiones en este ejercicio.',
          style: TipografiaMaat.nota.copyWith(color: context.tokens.tenue),
        ),
    ],
  );
}
