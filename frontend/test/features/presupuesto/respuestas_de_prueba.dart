import 'package:maat_presupuesto/features/presupuesto/datos/ejemplos_presupuesto.dart';

const rutaDelEjercicio = '/empresas/emp-demo/ejercicios/2026';
const rutaDeLaVista = '$rutaDelEjercicio/presupuesto';
const rutaDeLasAreas = '/empresas/emp-demo/areas';
const rutaDeLosAjustes = '$rutaDelEjercicio/ajustes';

/// El motivo del traslado aprobado de los ejemplos.
const motivoDelTraslado = 'Una plaza temporal de TI se cubre con la nube';

/// La vista de ejemplo con otro estado, o con otras líneas y cuentas.
Map<String, Object?> vistaCon({
  String estado = 'APROBADO',
  List<Object?>? lineas,
  List<Object?>? cuentas,
}) {
  final vista = ejemplosPresupuesto[rutaDeLaVista]! as Map<String, Object?>;
  return {
    ...vista,
    'ejercicio': {
      ...vista['ejercicio']! as Map<String, Object?>,
      'estado': estado,
    },
    'lineas': ?lineas,
    'cuentas': ?cuentas,
  };
}
