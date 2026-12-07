import 'package:maat_presupuesto/core/http/empresa_demo.dart';

/// Las respuestas de ejemplo de esta funcionalidad para `MP_CLIENTE=falso`,
/// con los centros y las áreas de la semilla de la demo
/// (`scripts/semilla_demo.py`), con sus mismos ids.
const ejemplosCentros = <String, Object?>{
  '/empresas/$idEmpresaDemo/centros': centrosDemo,
  '/empresas/$idEmpresaDemo/areas': areasDemo,
};
