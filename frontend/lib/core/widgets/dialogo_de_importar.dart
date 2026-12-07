import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/archivos/error_de_fila.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/errores_de_las_filas.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:material_symbols_icons/symbols.dart';

const _estiloTitulo = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);
const _estiloTenue = TextStyle(fontSize: 12.5);
const _separacion = 8.0;
const _tamanoIcono = 18.0;

/// Lo que entraría al importar un archivo, sin guardar nada (D40): el
/// `resumen` de lo que está bien, el `verbo` que lo agrega y los errores.
typedef VistaPreviaDelArchivo = ({
  String resumen,
  String verbo,
  List<ErrorDeFila> errores,
});

/// Lo que necesita el diálogo: su título, el archivo elegido, la nota de
/// cómo entra y las dos llamadas a la API.
typedef Importacion = ({
  String titulo,
  String archivo,
  String nota,
  Future<VistaPreviaDelArchivo> Function() verVistaPrevia,
  Future<void> Function() importar,
});

/// Abre el diálogo con la vista previa del archivo. Da true solo si se
/// importó; Esc, el velo y «Cancelar» cierran sin guardar nada.
Future<bool> importarConDialogo(
  BuildContext context,
  Importacion importacion,
) async {
  final velo = context.tokens.velo;
  final importado = await showDialog<bool>(
    context: context,
    barrierColor: velo.withValues(alpha: MedidasMaat.opacidadVelo),
    builder: (_) => _Dialogo(importacion),
  );
  return importado ?? false;
}

class _Dialogo extends StatefulWidget {
  const _Dialogo(this.importacion);

  final Importacion importacion;

  @override
  State<_Dialogo> createState() => _EstadoDelDialogo();
}

class _EstadoDelDialogo extends State<_Dialogo> {
  late final Future<VistaPreviaDelArchivo> _vista = widget.importacion
      .verVistaPrevia();
  String? _rechazo;
  var _estaImportando = false;

  @override
  Widget build(BuildContext context) {
    final importacion = widget.importacion;
    return FutureBuilder(
      future: _vista,
      builder: (context, vista) => MarcoDelDialogo(
        children: [
          Text(importacion.titulo, style: _estiloTitulo),
          _ArchivoLeido(importacion.archivo),
          ..._cuerpo(vista),
          Text(
            importacion.nota,
            style: _estiloTenue.copyWith(color: context.tokens.tenue),
          ),
          if (_rechazo case final rechazo?)
            MaatBanner(tono: TonoDeBanner.bloqueo, mensaje: rechazo),
          BotonesDelDialogo(
            verbo: vista.data?.verbo ?? 'Importar',
            alConfirmar: _sePuedeImportar(vista) ? _importar : null,
          ),
        ],
      ),
    );
  }

  bool _sePuedeImportar(AsyncSnapshot<VistaPreviaDelArchivo> vista) =>
      !_estaImportando && (vista.data?.errores.isEmpty ?? false);

  /// Mientras va en camino, el verbo se atenúa para no mandarlo dos veces.
  /// Un rechazo de la API sale tal cual; otro fallo, como un corte de red,
  /// vuelve a dejar importar y sigue su camino.
  Future<void> _importar() async {
    setState(() {
      _estaImportando = true;
      _rechazo = null;
    });
    try {
      await widget.importacion.importar();
      if (mounted) Navigator.of(context).pop(true);
    } on ErrorDeApi catch (error) {
      if (!mounted) return;
      setState(() {
        _estaImportando = false;
        _rechazo = error.mensaje;
      });
    } on Object {
      if (mounted) setState(() => _estaImportando = false);
      rethrow;
    }
  }
}

List<Widget> _cuerpo(AsyncSnapshot<VistaPreviaDelArchivo> vista) =>
    switch (vista) {
      AsyncSnapshot(hasData: true, :final data!) => _resultado(data),
      AsyncSnapshot(hasError: true, :final error!) => [
        MaatBanner(
          tono: TonoDeBanner.bloqueo,
          mensaje: error is ErrorDeApi ? error.mensaje : '$error',
        ),
      ],
      _ => const [LinearProgressIndicator()],
    };

/// Con un error no entra ninguna fila: el archivo entra entero o no entra.
List<Widget> _resultado(VistaPreviaDelArchivo vista) {
  final cantidad = vista.errores.length;
  if (cantidad == 0) {
    return [
      MaatBanner(tono: TonoDeBanner.confirmacion, mensaje: vista.resumen),
    ];
  }
  return [
    MaatBanner(
      tono: TonoDeBanner.bloqueo,
      titulo:
          'El archivo tiene $cantidad ${cantidad == 1 ? 'fila' : 'filas'} '
          'con error',
      mensaje:
          'No se guardó nada. Corrige el archivo y vuelve a importarlo '
          'completo.',
    ),
    const EncabezadoDeErrores(),
    for (final error in vista.errores) FilaDeError(error),
  ];
}

/// El archivo elegido, que todavía no se guardó.
class _ArchivoLeido extends StatelessWidget {
  const _ArchivoLeido(this.nombre);

  final String nombre;

  @override
  Widget build(BuildContext context) {
    final tenue = context.tokens.tenue;
    return Wrap(
      spacing: _separacion,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Icon(Symbols.description, size: _tamanoIcono, color: tenue),
        Text(nombre, style: TipografiaMaat.codigo),
        Text(
          'vista previa: todavía no se guardó nada',
          style: _estiloTenue.copyWith(color: tenue),
        ),
      ],
    );
  }
}
