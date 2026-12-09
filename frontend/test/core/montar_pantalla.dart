import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/core/tema/tema_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';

/// Los once permisos del analista de presupuesto (D52, D131 y D136).
const permisosDelAnalista = {
  'catalogo.editar',
  'reglas.editar',
  'presupuesto.ver',
  'presupuesto.editar',
  'presupuesto.aprobar',
  'presupuesto.ajustar',
  'real.cargar',
  'cierre.ejecutar',
  'tablero.ver',
  'reportes.ver',
  'usuarios.editar',
};

/// La empresa demo con todas las áreas y todos los permisos. Un test que
/// prueba un permiso que falta arma la suya con `empresaCon`.
const empresaDePrueba = EmpresaElegida(
  id: idEmpresaDemo,
  nombre: 'Empresa Demo',
  rol: 'Analista de presupuesto',
  permisos: permisosDelAnalista,
  areas: null,
  ejercicioActual: anioDemo,
  mesAbierto: mesAbiertoDemo,
  estadoPresupuesto: 'BORRADOR',
);

/// La empresa demo con otros permisos o con otro estado del presupuesto.
EmpresaElegida empresaCon({
  Set<String> permisos = permisosDelAnalista,
  String? estadoPresupuesto = 'BORRADOR',
  int? mesAbierto = mesAbiertoDemo,
}) => EmpresaElegida(
  id: idEmpresaDemo,
  nombre: 'Empresa Demo',
  rol: 'Analista de presupuesto',
  permisos: permisos,
  areas: null,
  ejercicioActual: anioDemo,
  mesAbierto: mesAbierto,
  estadoPresupuesto: estadoPresupuesto,
);

/// El tamaño de los artboards del lienzo: las tablas no caben en 800×600.
const _tamanoDelLienzo = Size(1440, 900);

/// Monta una pantalla como cuerpo del cascarón, con el tema de Maat, la
/// sesión ya en [empresa] y el adaptador falso con [respuestas]. Devuelve
/// el cliente, para que el test revise lo que la pantalla envió. Un test
/// que decide cuándo responde la API arma su falso con [crearCliente].
Future<ClienteHttpFalso> montarPantalla(
  WidgetTester tester,
  Widget pantalla, {
  Map<String, Object?> respuestas = const {},
  EmpresaElegida empresa = empresaDePrueba,
  ClienteHttpFalso Function(Map<String, Object?>) crearCliente =
      ClienteHttpFalso.new,
}) async {
  tester.view
    ..physicalSize = _tamanoDelLienzo
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final cliente = crearCliente(respuestas);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        clienteHttpProvider.overrideWithValue(cliente),
        sesionProvider.overrideWith(() => _SesionFija(empresa)),
      ],
      child: MaterialApp(
        theme: temaMaat(TokensMaat.claro, Brightness.light),
        home: Scaffold(body: pantalla),
      ),
    ),
  );
  return cliente;
}

class _SesionFija extends SesionNotifier {
  _SesionFija(this._empresa);

  final EmpresaElegida _empresa;

  @override
  Sesion? build() => Sesion(
    token: 'tk-prueba',
    correo: 'analista@ejemplo.test',
    empresa: _empresa,
  );
}
