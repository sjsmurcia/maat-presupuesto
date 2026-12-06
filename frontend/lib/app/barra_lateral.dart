import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:maat_presupuesto/app/destinos.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/features/acceso/presentacion/ejercicio_en_palabras.dart';
import 'package:material_symbols_icons/symbols.dart';

const _paddingEmpresa = EdgeInsets.symmetric(horizontal: 12, vertical: 10);
const _debajoDeLaEmpresa = 14.0;
const _separacionEmpresa = 3.0;
const _separacionIcono = 6.0;
const _iconoEmpresa = 18.0;
const _iconoMes = 15.0;
const _margenMes = EdgeInsets.only(top: 7);
const _paddingMes = EdgeInsets.only(top: 9);
const _estiloEmpresa = TextStyle(fontSize: 13, fontWeight: FontWeight.w500);
const _estiloMes = TextStyle(fontSize: 12, fontWeight: FontWeight.w500);

/// La barra lateral de 236px: la marca, la empresa elegida y los destinos
/// agrupados, con el activo marcado. Copia el artboard «Componente · Barra
/// lateral».
class BarraLateral extends StatelessWidget {
  const BarraLateral({required this.activo, this.empresa, super.key});

  final Destino? activo;
  final EmpresaElegida? empresa;

  @override
  Widget build(BuildContext context) {
    final elegida = empresa;
    return SizedBox(
      width: MedidasMaat.barraExpandida,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          const _Marca(),
          if (elegida != null) _Empresa(empresa: elegida),
          for (final grupo in GrupoDeMenu.values)
            _Grupo(grupo: grupo, activo: activo),
        ],
      ),
    );
  }
}

class _Marca extends StatelessWidget {
  const _Marca();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: Row(
        spacing: 10,
        children: [
          const SizedBox(width: 6),
          const Text(
            'Maat',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          Flexible(
            child: Text(
              'Presupuesto',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: context.tokens.tenue),
            ),
          ),
        ],
      ),
    );
  }
}

/// La empresa en la que se trabaja; tocarla lleva a cambiarla.
class _Empresa extends StatelessWidget {
  const _Empresa({required this.empresa});

  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: _debajoDeLaEmpresa),
      child: Tooltip(
        message: 'Cambiar de empresa',
        child: InkWell(
          onTap: () => context.go('/empresa'),
          child: Container(
            padding: _paddingEmpresa,
            decoration: BoxDecoration(
              color: tokens.surface,
              border: Border.all(color: tokens.borde),
              borderRadius: BorderRadius.circular(MedidasMaat.radio),
            ),
            child: _DatosDeLaEmpresa(empresa: empresa),
          ),
        ),
      ),
    );
  }
}

class _DatosDeLaEmpresa extends StatelessWidget {
  const _DatosDeLaEmpresa({required this.empresa});

  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: _separacionEmpresa,
      children: [
        Text(
          'EMPRESA',
          style: TipografiaMaat.encabezado.copyWith(color: tokens.tenue),
        ),
        Row(
          spacing: _separacionIcono,
          children: [
            Expanded(child: Text(empresa.nombre, style: _estiloEmpresa)),
            Icon(Symbols.unfold_more, size: _iconoEmpresa, color: tokens.tenue),
          ],
        ),
        if (empresa case EmpresaElegida(
          ejercicioActual: final int anio,
          mesAbierto: final int mes,
        ))
          _MesAbierto(mes: nombrarMes(mes, anio)),
      ],
    );
  }
}

/// El mes abierto, con mayúscula al inicio como en el lienzo.
class _MesAbierto extends StatelessWidget {
  const _MesAbierto({required this.mes});

  final String mes;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      margin: _margenMes,
      padding: _paddingMes,
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: tokens.bordeVar)),
      ),
      child: Row(
        spacing: _separacionIcono,
        children: [
          Icon(Symbols.lock_open, size: _iconoMes, color: tokens.cuadra),
          Expanded(
            child: Text(
              mes[0].toUpperCase() + mes.substring(1),
              style: _estiloMes,
            ),
          ),
          Text(
            'ABIERTO',
            style: TipografiaMaat.encabezado.copyWith(color: tokens.cuadra),
          ),
        ],
      ),
    );
  }
}

class _Grupo extends StatelessWidget {
  const _Grupo({required this.grupo, required this.activo});

  final GrupoDeMenu grupo;
  final Destino? activo;

  @override
  Widget build(BuildContext context) {
    final destinos = Destino.values.where((d) => d.grupo == grupo);
    return Padding(
      padding: const EdgeInsets.only(bottom: MedidasMaat.separacionGrupos),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
            child: Text(
              grupo.titulo.toUpperCase(),
              style: TipografiaMaat.encabezado.copyWith(
                color: context.tokens.tenue,
              ),
            ),
          ),
          for (final destino in destinos)
            _Item(destino: destino, esActivo: destino == activo),
        ],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.destino, required this.esActivo});

  final Destino destino;
  final bool esActivo;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Semantics(
      selected: esActivo,
      button: true,
      child: InkWell(
        onTap: () => context.go(destino.ruta),
        child: Container(
          height: MedidasMaat.itemBarraAlto,
          decoration: BoxDecoration(
            color: esActivo ? tokens.surface : null,
            borderRadius: BorderRadius.circular(MedidasMaat.radio),
          ),
          child: Row(
            spacing: 8,
            children: [
              // La marca de 2px al borde izquierdo dice cuál está activo.
              Container(
                width: MedidasMaat.marca,
                color: esActivo ? tokens.accion : null,
              ),
              Icon(destino.icono, size: MedidasMaat.iconoBarra),
              // Un título largo se corta con «…» en vez de desbordar.
              Expanded(
                child: Text(
                  destino.titulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: esActivo ? FontWeight.w500 : FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
