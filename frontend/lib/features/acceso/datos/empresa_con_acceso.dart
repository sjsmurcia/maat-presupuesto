import 'package:maat_presupuesto/core/sesion/sesion.dart';

/// Una empresa de `GET /empresas`, con el rol que el usuario tiene en ella.
class EmpresaConAcceso {
  const EmpresaConAcceso({required this.empresa, required this.rol});

  /// Llega ya con la forma de la sesión: elegirla es guardarla tal cual.
  factory EmpresaConAcceso.desdeJson(Map<String, Object?> json) {
    final rol = json['rol']! as Map<String, Object?>;
    return EmpresaConAcceso(
      rol: rol['nombre']! as String,
      empresa: EmpresaElegida(
        id: json['id']! as String,
        nombre: json['nombre']! as String,
        permisos: (json['permisos']! as List<Object?>).cast<String>().toSet(),
        areas: (json['areas'] as List<Object?>?)?.cast<String>().toList(),
        ejercicioActual: json['ejercicio_actual'] as int?,
        mesAbierto: json['mes_abierto'] as int?,
        estadoPresupuesto: json['estado_presupuesto'] as String?,
      ),
    );
  }

  final EmpresaElegida empresa;

  /// Solo para mostrarlo: las pantallas preguntan por permisos (D30).
  final String rol;
}
