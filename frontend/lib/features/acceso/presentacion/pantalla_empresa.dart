import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/features/acceso/aplicacion/empresas_provider.dart';
import 'package:maat_presupuesto/features/acceso/datos/empresa_con_acceso.dart';
import 'package:maat_presupuesto/features/acceso/presentacion/ejercicio_en_palabras.dart';
import 'package:material_symbols_icons/symbols.dart';

const _anchoTarjeta = 560.0;
const _paddingTarjeta = 24.0;
const _altoFila = 54.0;
const _ladoIniciales = 34.0;
const _icono = 18.0;
const _separacion = 12.0;
const _separacionTitulo = 16.0;
const _esquinas = BorderRadius.all(Radius.circular(MedidasMaat.radio));
const _estiloNombre = TextStyle(fontSize: 14, fontWeight: FontWeight.w500);
const _estiloIniciales = TextStyle(fontSize: 12, fontWeight: FontWeight.w600);
const _estiloDetalle = TextStyle(fontSize: 12);

/// Elige la empresa en la que se trabaja, entre las que el usuario tiene
/// acceso (D24), y entra a su tablero.
class PantallaEmpresa extends ConsumerWidget {
  const PantallaEmpresa({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final empresas = ref.watch(empresasProvider);
    return Scaffold(
      backgroundColor: context.tokens.chrome,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(_paddingTarjeta),
          child: _Tarjeta(
            child: switch (empresas) {
              AsyncData(:final value) => _Lista(empresas: value),
              _ => const Padding(
                padding: EdgeInsets.only(top: _separacionTitulo),
                child: LinearProgressIndicator(),
              ),
            },
          ),
        ),
      ),
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: _anchoTarjeta),
      padding: const EdgeInsets.all(_paddingTarjeta),
      decoration: BoxDecoration(
        color: context.tokens.surface,
        border: Border.all(color: context.tokens.borde),
        borderRadius: _esquinas,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Elige la empresa', style: TipografiaMaat.tituloPantalla),
          child,
        ],
      ),
    );
  }
}

class _Lista extends ConsumerWidget {
  const _Lista({required this.empresas});

  final List<EmpresaConAcceso> empresas;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final correo = ref.watch(sesionProvider)?.correo ?? '';
    final cantidad = empresas.length == 1
        ? '1 empresa'
        : '${empresas.length} empresas';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '$cantidad con acceso para $correo',
          style: _estiloDetalle.copyWith(color: context.tokens.tenue),
        ),
        const SizedBox(height: _separacionTitulo),
        Divider(height: 1, color: context.tokens.borde),
        for (final fila in empresas) _Fila(fila: fila),
      ],
    );
  }
}

class _Fila extends ConsumerWidget {
  const _Fila({required this.fila});

  final EmpresaConAcceso fila;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    return InkWell(
      onTap: () {
        ref.read(sesionProvider.notifier).elegirEmpresa(fila.empresa);
        context.go('/tablero');
      },
      child: Container(
        height: _altoFila,
        padding: const EdgeInsets.symmetric(horizontal: _separacion),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: tokens.bordeVar)),
        ),
        child: Row(
          spacing: _separacion,
          children: [
            _Iniciales(nombre: fila.empresa.nombre),
            Expanded(child: _NombreYRol(fila: fila)),
            Icon(Symbols.chevron_right, size: _icono, color: tokens.tenue),
          ],
        ),
      ),
    );
  }
}

/// Las iniciales de las dos primeras palabras: «Empresa Demo» da «ED».
class _Iniciales extends StatelessWidget {
  const _Iniciales({required this.nombre});

  final String nombre;

  @override
  Widget build(BuildContext context) {
    final iniciales = nombre
        .split(' ')
        .where((palabra) => palabra.isNotEmpty)
        .take(2)
        .map((palabra) => palabra[0])
        .join()
        .toUpperCase();
    return Container(
      width: _ladoIniciales,
      height: _ladoIniciales,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border.all(color: context.tokens.borde),
        borderRadius: _esquinas,
      ),
      child: Text(iniciales, style: _estiloIniciales),
    );
  }
}

class _NombreYRol extends StatelessWidget {
  const _NombreYRol({required this.fila});

  final EmpresaConAcceso fila;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          fila.empresa.nombre,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _estiloNombre,
        ),
        Text(
          '${fila.rol} · ${describirEjercicio(fila.empresa)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _estiloDetalle.copyWith(color: context.tokens.tenue),
        ),
      ],
    );
  }
}
