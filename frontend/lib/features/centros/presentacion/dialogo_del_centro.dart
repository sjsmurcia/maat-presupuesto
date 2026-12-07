import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/widgets/envio_del_dialogo.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/centros/aplicacion/catalogo_de_centros.dart';
import 'package:maat_presupuesto/features/centros/datos/centro.dart';
import 'package:maat_presupuesto/features/centros/datos/datos_del_centro.dart';

const _estiloTitulo = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);
const _separacion = 12.0;
const _anchoDelCodigo = 160.0;

/// Cambia el nombre de [centro] y lo manda con [guardar], con lo demás como
/// está; su código no cambia nunca (D125). Da true si la API lo aceptó.
Future<bool> editarCentroConDialogo(
  BuildContext context, {
  required Centro centro,
  required CatalogoDeCentros catalogo,
  required Future<void> Function(DatosDelCentro datos) guardar,
}) async {
  final esGuardado = await abrirDialogo<bool>(
    context,
    _Dialogo(centro: centro, catalogo: catalogo, guardar: guardar),
  );
  return esGuardado ?? false;
}

class _Dialogo extends StatefulWidget {
  const _Dialogo({
    required this.centro,
    required this.catalogo,
    required this.guardar,
  });

  final Centro centro;
  final CatalogoDeCentros catalogo;
  final Future<void> Function(DatosDelCentro datos) guardar;

  @override
  State<_Dialogo> createState() => _EstadoDelDialogo();
}

/// Sin nombre o sin cambios, el verbo se atenúa. Si la API lo rechaza, su
/// mensaje se lee en el diálogo.
class _EstadoDelDialogo extends State<_Dialogo> with EnvioDelDialogo {
  late final _hoy = DatosDelCentro.de(widget.centro);
  late final _codigo = TextEditingController(text: widget.centro.codigo);
  late final _nombre = TextEditingController(text: _hoy.nombre);

  @override
  void dispose() {
    _codigo.dispose();
    _nombre.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MarcoDelDialogo(
    children: [
      const Text('Editar centro', style: _estiloTitulo),
      _nombres(),
      if (rechazo case final rechazo?)
        MaatBanner(tono: TonoDeBanner.bloqueo, mensaje: rechazo),
      BotonesDelDialogo(verbo: 'Guardar centro', alConfirmar: _guardar()),
    ],
  );

  /// El código se ve pero no se escribe: no cambia nunca (D125).
  Widget _nombres() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: _separacion,
    children: [
      SizedBox(
        width: _anchoDelCodigo,
        child: _texto('Código', _codigo, esEditable: false),
      ),
      Expanded(child: _texto('Nombre', _nombre)),
    ],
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

  VoidCallback? _guardar() {
    final datos = DatosDelCentro(
      nombre: _nombre.text.trim(),
      codigoSuperior: _hoy.codigoSuperior,
      tipo: _hoy.tipo,
      areaId: _hoy.areaId,
    );
    final esIgual = mapEquals(datos.aJson(), _hoy.aJson());
    if (estaEnviando || datos.nombre.isEmpty || esIgual) return null;
    return () => unawaited(enviar(() => widget.guardar(datos)));
  }
}
