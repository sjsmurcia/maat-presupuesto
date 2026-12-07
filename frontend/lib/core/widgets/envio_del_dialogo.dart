import 'package:flutter/widgets.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';

/// Manda lo de un diálogo y, si la API lo acepta, lo cierra con true. Un
/// rechazo de la API queda en [rechazo] con el diálogo abierto, para
/// corregir sin volver a escribir; otro fallo, como un corte de red, sigue.
mixin EnvioDelDialogo<T extends StatefulWidget> on State<T> {
  String? _rechazo;
  var _estaEnviando = false;

  String? get rechazo => _rechazo;

  /// Mientras va en camino, el verbo se atenúa para no mandarlo dos veces.
  bool get estaEnviando => _estaEnviando;

  Future<void> enviar(Future<void> Function() envio) async {
    setState(() {
      _estaEnviando = true;
      _rechazo = null;
    });
    try {
      await envio();
      if (mounted) Navigator.of(context).pop(true);
    } on ErrorDeApi catch (error) {
      if (!mounted) return;
      setState(() {
        _estaEnviando = false;
        _rechazo = error.mensaje;
      });
    } on Object {
      if (mounted) setState(() => _estaEnviando = false);
      rethrow;
    }
  }
}
