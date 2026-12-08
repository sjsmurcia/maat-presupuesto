import 'package:maat_presupuesto/core/http/empresa_demo.dart';

const _bases = '/empresas/$idEmpresaDemo/ejercicios/$anioDemo/bases';

/// Las respuestas de ejemplo de esta funcionalidad para `MP_CLIENTE=falso`.
/// La lista de las bases y los centros ya están en los ejemplos de las
/// reglas, que piden las mismas rutas; aquí va el alta de una versión, que
/// siempre funciona, aunque la lista de ejemplo no cambia.
const ejemplosBases = <String, Object?>{
  '$_bases/base-metros/vigencias': null,
  '$_bases/base-usuarios/vigencias': null,
};
