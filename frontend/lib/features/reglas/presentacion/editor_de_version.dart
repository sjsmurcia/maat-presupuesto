import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/fechas/meses.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/reglas/aplicacion/guardar_version_provider.dart';
import 'package:maat_presupuesto/features/reglas/aplicacion/reglas_provider.dart';
import 'package:maat_presupuesto/features/reglas/datos/receptor.dart';
import 'package:maat_presupuesto/features/reglas/datos/regla.dart';
import 'package:maat_presupuesto/features/reglas/datos/version_nueva.dart';
import 'package:maat_presupuesto/features/reglas/presentacion/fijos_del_editor.dart';
import 'package:maat_presupuesto/features/reglas/presentacion/pedazos_del_editor.dart';

const _estiloTitulo = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);
const _separacionDelTitulo = 4.0;

/// De qué ejercicio es la versión nueva, desde qué mes puede valer y de qué
/// versión parte: una copia de la que se estaba mirando.
typedef DatosDelEditor = ({
  EjercicioDeLaEmpresa ejercicio,
  int mesAbierto,
  VersionDeRegla desde,
  Map<String, String> nombresDeBases,
});

/// Abre el editor de una versión nueva. Al guardarla, las reglas se vuelven
/// a pedir; Esc, el velo y «Cancelar» cierran sin guardar nada.
Future<void> crearVersionConDialogo(
  BuildContext context,
  DatosDelEditor datos,
) async {
  final velo = context.tokens.velo;
  await showDialog<void>(
    context: context,
    barrierColor: velo.withValues(alpha: MedidasMaat.opacidadVelo),
    builder: (_) => _Editor(datos),
  );
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor(this.datos);

  final DatosDelEditor datos;

  @override
  ConsumerState<_Editor> createState() => _EstadoDelEditor();
}

class _EstadoDelEditor extends ConsumerState<_Editor> {
  late int _mes = widget.datos.mesAbierto;
  late final List<FijoEnEdicion> _fijos = [
    for (final fijo in widget.datos.desde.fijos)
      FijoEnEdicion(centro: fijo.centro, monto: fijo.monto.toStringAsFixed(2)),
  ];
  late final List<PedazoEnEdicion> _pedazos = [
    for (final pedazo in widget.datos.desde.pedazos)
      PedazoEnEdicion.copiaDe(pedazo),
  ];
  var _estaGuardando = false;

  @override
  void dispose() {
    for (final fijo in _fijos) {
      fijo.dispose();
    }
    for (final pedazo in _pedazos) {
      pedazo.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final datos = widget.datos;
    final rechazo = ref.watch(guardarVersionProvider);
    return MarcoDelDialogo(
      children: [
        _Titulo(datos.desde),
        _campoDelMes(),
        ..._tramos(),
        if (rechazo != null)
          MaatBanner(tono: TonoDeBanner.bloqueo, mensaje: rechazo),
        BotonesDelDialogo(
          verbo: 'Guardar la versión',
          alConfirmar: _sePuedeGuardar ? _guardar : null,
        ),
      ],
    );
  }

  /// Se atenúa mientras va en camino, para no mandarla dos veces, y
  /// mientras a un monto fijo o a un pedazo le falta algo para mandarse.
  bool get _sePuedeGuardar =>
      !_estaGuardando &&
      _fijos.every((fijo) => fijo.estaCompleto) &&
      _pedazos.every((pedazo) => pedazo.estaCompleto);

  Widget _campoDelMes() {
    final datos = widget.datos;
    return CampoDelDialogo(
      rotulo: 'Vale desde',
      child: ListaDelDialogo<int>(
        valor: _mes,
        opciones: _mesesDesde(datos.mesAbierto, datos.ejercicio.anio),
        alElegir: (mes) => setState(() => _mes = mes),
      ),
    );
  }

  /// Los centros que reciben se piden al abrir; un error sale tal cual.
  List<Widget> _tramos() {
    final empresaId = widget.datos.ejercicio.empresaId;
    return switch (ref.watch(receptoresProvider(empresaId))) {
      AsyncData(:final value) => _tramosEditables(value),
      AsyncError(:final error) => [
        MaatBanner(
          tono: TonoDeBanner.bloqueo,
          mensaje: error is ErrorDeApi ? error.mensaje : '$error',
        ),
      ],
      _ => const [LinearProgressIndicator()],
    };
  }

  List<Widget> _tramosEditables(List<Receptor> receptores) {
    final centros = {
      for (final receptor in receptores)
        receptor.codigo: '${receptor.codigo} · ${receptor.nombre}',
    };
    return [
      FijosDelEditor(
        fijos: _fijos,
        receptores: centros,
        alAgregar: () => setState(() => _fijos.add(FijoEnEdicion())),
        alQuitar: (fijo) => _quitar(_fijos, fijo, fijo.dispose),
        alCambiar: _alCambiar,
      ),
      PedazosDelEditor(
        pedazos: _pedazos,
        opciones: (centros: centros, bases: widget.datos.nombresDeBases),
        alAgregar: () => setState(() => _pedazos.add(PedazoEnEdicion())),
        alQuitar: (pedazo) => _quitar(_pedazos, pedazo, pedazo.dispose),
        alCambiar: _alCambiar,
      ),
    ];
  }

  void _alCambiar() => setState(() {});

  /// Su campo se suelta después del cuadro en que deja de verse.
  void _quitar<T>(List<T> filas, T fila, VoidCallback soltar) {
    setState(() => filas.remove(fila));
    WidgetsBinding.instance.addPostFrameCallback((_) => soltar());
  }

  /// Mientras va en camino, «Guardar» se atenúa para no mandarla dos veces.
  Future<void> _guardar() async {
    setState(() => _estaGuardando = true);
    final guardada = await ref
        .read(guardarVersionProvider.notifier)
        .guardar(widget.datos.ejercicio, _versionNueva());
    if (!mounted) return;
    if (guardada) return Navigator.of(context).pop();
    setState(() => _estaGuardando = false);
  }

  VersionNueva _versionNueva() {
    final desde = widget.datos.desde;
    return VersionNueva(
      generico: desde.generico,
      cuenta: desde.cuenta,
      mesDesde: _mes,
      fijos: [
        for (final fijo in _fijos)
          (centro: fijo.centro!, monto: fijo.monto.text),
      ],
      pedazos: [for (final pedazo in _pedazos) pedazo.aPedazo()],
    );
  }
}

/// Del mes abierto a diciembre: un mes cerrado ya tiene su foto (D21 y D79).
Map<int, String> _mesesDesde(int mesAbierto, int anio) => {
  for (var mes = mesAbierto; mes <= DateTime.monthsPerYear; mes++)
    mes:
        '${nombreConMayuscula(mes)} $anio'
        '${mes == mesAbierto ? ' (abierto)' : ''}',
};

class _Titulo extends StatelessWidget {
  const _Titulo(this.desde);

  final VersionDeRegla desde;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: _separacionDelTitulo,
      children: [
        Text(
          'Nueva versión de la regla del gasto ${desde.cuenta} en '
          '${desde.generico}',
          style: _estiloTitulo,
        ),
        Text(
          'Parte de la versión desde ${nombreDelMes(desde.mesDesde)}. Vale '
          'desde el mes que elijas hasta la versión siguiente; si ya hay una '
          'desde ese mes, queda reemplazada. Los meses cerrados no cambian.',
          style: TipografiaMaat.celda.copyWith(color: context.tokens.tenue),
        ),
      ],
    );
  }
}
