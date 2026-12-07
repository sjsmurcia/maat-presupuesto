import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/widgets/envio_del_dialogo.dart';

import 'montar.dart';

/// Un diálogo mínimo que manda [envio] con «Enviar», que se apaga mientras
/// va en camino, y muestra el rechazo. Lo que sigue su camino va a [fallos].
class _Dialogo extends StatefulWidget {
  const _Dialogo(this.envio, this.fallos);

  final Future<void> Function() envio;
  final List<Object> fallos;

  @override
  State<_Dialogo> createState() => _EstadoDelDialogo();
}

class _EstadoDelDialogo extends State<_Dialogo> with EnvioDelDialogo {
  @override
  Widget build(BuildContext context) => Dialog(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(rechazo ?? 'sin rechazo'),
        TextButton(
          onPressed: estaEnviando
              ? null
              : () => unawaited(
                  enviar(widget.envio).onError<Object>(
                    (fallo, _) => widget.fallos.add(fallo),
                  ),
                ),
          child: const Text('Enviar'),
        ),
      ],
    ),
  );
}

/// Abre el diálogo y devuelve lo que da al cerrarse.
Future<Future<bool?>> _abrir(
  WidgetTester tester,
  Future<void> Function() envio, {
  List<Object>? fallos,
}) async {
  late Future<bool?> cerrado;
  await montar(
    tester,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => cerrado = showDialog<bool>(
          context: context,
          builder: (_) => _Dialogo(envio, fallos ?? []),
        ),
        child: const Text('Abrir'),
      ),
    ),
  );
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
  return cerrado;
}

bool _sePuedeEnviar(WidgetTester tester) => tester
    .widget<TextButton>(find.widgetWithText(TextButton, 'Enviar'))
    .enabled;

Future<void> _enviar(WidgetTester tester) async {
  await tester.tap(find.text('Enviar'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('si la API lo acepta, cierra el diálogo con true', (
    tester,
  ) async {
    // Arrange
    final cerrado = await _abrir(tester, () async {});

    // Act
    await _enviar(tester);

    // Assert
    expect(find.text('Enviar'), findsNothing);
    expect(await cerrado, isTrue);
  });

  testWidgets('mientras va en camino no deja enviar otra vez', (tester) async {
    // Arrange
    final enCamino = Completer<void>();
    await _abrir(tester, () => enCamino.future);

    // Act
    await tester.tap(find.text('Enviar'));
    await tester.pump();

    // Assert
    expect(_sePuedeEnviar(tester), isFalse);
    enCamino.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('un rechazo de la API se queda en el diálogo, tal cual, y '
      'al volver a enviar se borra', (tester) async {
    // Arrange
    final enCamino = Completer<void>();
    final respuestas = <Future<void> Function()>[
      () async => throw const ErrorDeApi(409, 'La cuenta tiene hijas activas'),
      () => enCamino.future,
    ];
    var veces = 0;
    await _abrir(tester, () => respuestas[veces++]());
    await _enviar(tester);
    expect(find.text('La cuenta tiene hijas activas'), findsOneWidget);
    expect(_sePuedeEnviar(tester), isTrue);

    // Act
    await tester.tap(find.text('Enviar'));
    await tester.pump();

    // Assert
    expect(find.text('sin rechazo'), findsOneWidget);
    enCamino.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('otro fallo, como un corte de red, vuelve a dejar enviar y '
      'sigue su camino', (tester) async {
    // Arrange
    final fallos = <Object>[];
    await _abrir(
      tester,
      () async => throw StateError('sin red'),
      fallos: fallos,
    );

    // Act
    await _enviar(tester);

    // Assert
    expect(fallos.single, isA<StateError>());
    expect(find.text('sin rechazo'), findsOneWidget);
    expect(_sePuedeEnviar(tester), isTrue);
  });
}
