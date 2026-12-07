import 'dart:async';

import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/envio_del_dialogo.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';

const _estiloTitulo = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);
const _nota =
    'Al cambiarla se cierran tus sesiones en otros navegadores y equipos. '
    'La de este navegador sigue abierta.';
const _noCoinciden = 'La contraseña nueva y su repetición no coinciden.';

/// Manda la contraseña actual y la nueva a la API.
typedef CambiarContrasena =
    Future<void> Function({required String actual, required String nueva});

/// Pide la contraseña actual y dos veces la nueva, y las manda con
/// [cambiar]. Da true si la API la cambió; con «Cancelar», false. Las reglas
/// de la nueva las revisa la API, y su rechazo se ve en el diálogo.
Future<bool> cambiarContrasenaConDialogo(
  BuildContext context, {
  required CambiarContrasena cambiar,
}) async {
  final esCambiada = await abrirDialogo<bool>(
    context,
    _Dialogo(cambiar: cambiar),
  );
  return esCambiada ?? false;
}

class _Dialogo extends StatefulWidget {
  const _Dialogo({required this.cambiar});

  final CambiarContrasena cambiar;

  @override
  State<_Dialogo> createState() => _EstadoDelDialogo();
}

/// La repetición la revisa el diálogo, porque no viaja a la API. Las
/// contraseñas van tal cual: un espacio también cuenta.
class _EstadoDelDialogo extends State<_Dialogo> with EnvioDelDialogo {
  final _actual = TextEditingController();
  final _nueva = TextEditingController();
  final _repetida = TextEditingController();
  late final List<(String, TextEditingController, String)> _campos = [
    ('Contraseña actual', _actual, AutofillHints.password),
    ('Contraseña nueva', _nueva, AutofillHints.newPassword),
    ('Repite la nueva', _repetida, AutofillHints.newPassword),
  ];

  @override
  void dispose() {
    _actual.dispose();
    _nueva.dispose();
    _repetida.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MarcoDelDialogo(
    children: [
      const Text('Cambiar contraseña', style: _estiloTitulo),
      for (final (rotulo, controlador, pista) in _campos)
        _CampoOculto(
          rotulo: rotulo,
          controlador: controlador,
          pista: pista,
          alCambiar: _redibujar,
        ),
      Text(
        _nota,
        style: TipografiaMaat.nota.copyWith(color: context.tokens.tenue),
      ),
      if (_seDesvia)
        const MaatBanner(tono: TonoDeBanner.advertencia, mensaje: _noCoinciden),
      if (rechazo case final rechazo?)
        MaatBanner(tono: TonoDeBanner.bloqueo, mensaje: rechazo),
      BotonesDelDialogo(
        verbo: 'Cambiar la contraseña',
        alConfirmar: _cambiar(),
      ),
    ],
  );

  void _redibujar() => setState(() {});

  /// Mientras la repetición va igual que la nueva, no avisa: todavía la
  /// están escribiendo.
  bool get _seDesvia => !_nueva.text.startsWith(_repetida.text);

  VoidCallback? _cambiar() {
    final actual = _actual.text;
    final nueva = _nueva.text;
    if (estaEnviando ||
        actual.isEmpty ||
        nueva.isEmpty ||
        nueva != _repetida.text) {
      return null;
    }
    return () => unawaited(
      enviar(() => widget.cambiar(actual: actual, nueva: nueva)),
    );
  }
}

/// Un campo de contraseña: lo escrito no se ve, y la [pista] le dice al
/// gestor de contraseñas si es la actual o la nueva.
class _CampoOculto extends StatelessWidget {
  const _CampoOculto({
    required this.rotulo,
    required this.controlador,
    required this.pista,
    required this.alCambiar,
  });

  final String rotulo;
  final TextEditingController controlador;
  final String pista;
  final VoidCallback alCambiar;

  @override
  Widget build(BuildContext context) => CampoDelDialogo(
    rotulo: rotulo,
    child: TextField(
      controller: controlador,
      obscureText: true,
      autofillHints: [pista],
      style: TipografiaMaat.celda,
      decoration: decoracionDelDialogo(context),
      onChanged: (_) => alCambiar(),
    ),
  );
}
