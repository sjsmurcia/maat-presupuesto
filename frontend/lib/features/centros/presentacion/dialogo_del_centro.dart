import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/envio_del_dialogo.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/centros/aplicacion/catalogo_de_centros.dart';
import 'package:maat_presupuesto/features/centros/datos/centro.dart';
import 'package:maat_presupuesto/features/centros/datos/datos_del_centro.dart';

const _estiloTitulo = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);
const _separacion = 12.0;
const _anchoDelCodigo = 160.0;
const _notaDelTipo =
    'El tipo decide qué pasa con el real que cae aquí: se queda, se reparte '
    'con una regla o se queda centralizado por política.';
const _notaDelArea =
    'En un genérico, esta área es el dueño del gasto compartido. Cambiarla '
    'mueve el CeCo de área desde el mes abierto; los meses cerrados guardan '
    'el área que tenía.';

/// El superior de un centro de primer nivel, la unidad de negocio.
const _sinSuperior = '';

/// El tipo con el que empieza un centro nuevo: el que guarda su gasto.
const _tipoDeUnoNuevo = 'ESPECIFICO';

// Los tipos de `presupuesto/clasificacion.py`, con el nombre que se ve.
const Map<String, String> _tipos = {
  'ESPECIFICO': 'Específico',
  'GENERICO': 'Genérico',
  'INSTITUCIONAL': 'Institucional',
  'CEBE': 'CeBe',
};

/// Pide un centro nuevo y lo manda con [agregar] (D39). Da true si la API
/// lo aceptó.
Future<bool> agregarCentroConDialogo(
  BuildContext context, {
  required CatalogoDeCentros catalogo,
  required Future<void> Function(String codigo, DatosDelCentro datos) agregar,
}) async {
  final esAgregado = await abrirDialogo<bool>(
    context,
    _Dialogo(centro: null, catalogo: catalogo, guardar: agregar),
  );
  return esAgregado ?? false;
}

/// Cambia [centro] y lo manda con [guardar]: su nombre, su superior, su
/// tipo o su área, nunca su código (D125). Da true si la API lo aceptó.
Future<bool> editarCentroConDialogo(
  BuildContext context, {
  required Centro centro,
  required CatalogoDeCentros catalogo,
  required Future<void> Function(DatosDelCentro datos) guardar,
}) async {
  final esGuardado = await abrirDialogo<bool>(
    context,
    _Dialogo(
      centro: centro,
      catalogo: catalogo,
      guardar: (_, datos) => guardar(datos),
    ),
  );
  return esGuardado ?? false;
}

class _Dialogo extends StatefulWidget {
  const _Dialogo({
    required this.centro,
    required this.catalogo,
    required this.guardar,
  });

  /// Null en uno nuevo.
  final Centro? centro;
  final CatalogoDeCentros catalogo;
  final Future<void> Function(String codigo, DatosDelCentro datos) guardar;

  @override
  State<_Dialogo> createState() => _EstadoDelDialogo();
}

/// Sin código, nombre o área, o sin cambios, el verbo se atenúa. Si el
/// centro no cabe (un área inactiva, un ciclo, un genérico con regla), lo
/// dice la API (D120 y D125).
class _EstadoDelDialogo extends State<_Dialogo> with EnvioDelDialogo {
  late final DatosDelCentro? _hoy = switch (widget.centro) {
    final Centro centro => DatosDelCentro.de(centro),
    null => null,
  };
  late final _codigo = TextEditingController(text: widget.centro?.codigo);
  late final _nombre = TextEditingController(text: _hoy?.nombre);
  late String _superior = _hoy?.codigoSuperior ?? _sinSuperior;
  late String _tipo = _hoy?.tipo ?? _tipoDeUnoNuevo;
  late String? _areaId = _hoy?.areaId;

  bool get _esNuevo => widget.centro == null;

  @override
  void dispose() {
    _codigo.dispose();
    _nombre.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MarcoDelDialogo(
    children: [
      Text(_esNuevo ? 'Nuevo centro' : 'Editar centro', style: _estiloTitulo),
      _nota(_notaDelTipo),
      _nombres(),
      CampoDelDialogo(
        rotulo: 'Centro superior',
        child: ListaDelDialogo(
          valor: _superior,
          opciones: _superiores(),
          alElegir: (codigo) => setState(() => _superior = codigo),
        ),
      ),
      ..._clasificacion(),
      if (rechazo case final rechazo?)
        MaatBanner(tono: TonoDeBanner.bloqueo, mensaje: rechazo),
      BotonesDelDialogo(
        verbo: _esNuevo ? 'Agregar el centro' : 'Guardar centro',
        alConfirmar: _guardar(),
      ),
    ],
  );

  /// El código se escribe en uno nuevo; después se ve, pero ya no cambia
  /// (D125).
  Widget _nombres() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: _separacion,
    children: [
      SizedBox(
        width: _anchoDelCodigo,
        child: _texto('Código', _codigo, esEditable: _esNuevo),
      ),
      Expanded(child: _texto('Nombre', _nombre)),
    ],
  );

  List<Widget> _clasificacion() => [
    CampoDelDialogo(
      rotulo: 'Tipo',
      child: SegmentadoDelDialogo(
        valor: _tipo,
        opciones: _tipos,
        alElegir: (tipo) => setState(() => _tipo = tipo),
      ),
    ),
    CampoDelDialogo(
      rotulo: 'Área responsable',
      child: ListaDelDialogo(
        valor: _areaId,
        opciones: _areas(),
        pista: 'Elige su área',
        alElegir: (areaId) => setState(() => _areaId = areaId),
      ),
    ),
    _nota(_notaDelArea),
  ];

  Text _nota(String texto) => Text(
    texto,
    style: TipografiaMaat.nota.copyWith(color: context.tokens.tenue),
  );

  CampoDelDialogo _texto(
    String rotulo,
    TextEditingController controlador, {
    bool esEditable = true,
  }) => CampoDelDialogo(
    rotulo: rotulo,
    child: TextField(
      controller: controlador,
      enabled: esEditable,
      style: TipografiaMaat.celda,
      decoration: decoracionDelDialogo(context),
      onChanged: (_) => setState(() {}),
    ),
  );

  /// Todos los del catálogo, en el orden del árbol: si uno no puede ser su
  /// superior, lo dice la API (D125), no la lista.
  Map<String, String> _superiores() => {
    _sinSuperior: 'Ninguno: es una unidad de negocio',
    for (final (:elemento, nivel: _) in widget.catalogo.centros)
      elemento.codigo: '${elemento.codigo} · ${elemento.nombre}',
  };

  /// Cada área con la que la agrupa, como «Contabilidad · Administración».
  Map<String, String> _areas() => {
    for (final (elemento: area, nivel: _) in widget.catalogo.areas)
      area.id: switch (area.areaSuperiorId) {
        final String superior =>
          '${area.nombre} · ${widget.catalogo.nombreDeArea(superior)}',
        null => area.nombre,
      },
  };

  VoidCallback? _guardar() {
    final codigo = _codigo.text.trim();
    final areaId = _areaId;
    if (estaEnviando || codigo.isEmpty || areaId == null) return null;
    final datos = DatosDelCentro(
      nombre: _nombre.text.trim(),
      codigoSuperior: _superior == _sinSuperior ? null : _superior,
      tipo: _tipo,
      areaId: areaId,
    );
    final esIgual = mapEquals(datos.aJson(), _hoy?.aJson());
    if (datos.nombre.isEmpty || esIgual) return null;
    return () => unawaited(enviar(() => widget.guardar(codigo, datos)));
  }
}
