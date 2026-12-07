import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/usuarios/datos/area_elegible.dart';
import 'package:maat_presupuesto/features/usuarios/datos/rol.dart';

// La misma separación que el marco del diálogo, que los lleva adentro.
const _separacion = 12.0;
const _veTodas = 'Este rol ve todas las áreas.';

/// Marca o desmarca [area] entre las que ve el usuario.
typedef MarcarArea = void Function(String area, {required bool marcada});

/// Las áreas que van con el rol [rolId]: las [marcadas] si es por áreas; si
/// no, ninguna, porque ve todas (D131).
List<String> areasQueVan(
  List<Rol> roles,
  String? rolId,
  Set<String> marcadas,
) => _esPorAreas(roles, rolId) ? [...marcadas] : [];

bool _esPorAreas(List<Rol> roles, String? rolId) =>
    roles.any((rol) => rol.id == rolId && rol.porAreas);

/// El rol, de la lista de la empresa, y debajo, si es por áreas, las
/// casillas de las que ve; si no, la nota de que ve todas (D131). Que un rol
/// por áreas lleve al menos una lo valida la API.
class CamposDeRolYAreas extends StatelessWidget {
  const CamposDeRolYAreas({
    required this.roles,
    required this.areas,
    required this.rolId,
    required this.marcadas,
    required this.alElegirRol,
    required this.alMarcar,
    super.key,
  });

  final List<Rol> roles;
  final List<AreaElegible> areas;

  /// Null mientras no se elige ninguno.
  final String? rolId;
  final Set<String> marcadas;
  final ValueChanged<String> alElegirRol;
  final MarcarArea alMarcar;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: _separacion,
    children: [
      CampoDelDialogo(
        rotulo: 'Rol',
        child: ListaDelDialogo(
          valor: rolId,
          opciones: {for (final rol in roles) rol.id: rol.nombre},
          pista: 'Elige su rol',
          alElegir: alElegirRol,
        ),
      ),
      if (_esPorAreas(roles, rolId))
        CampoDelDialogo(
          rotulo: 'Áreas que ve',
          child: _Casillas(areas, marcadas: marcadas, alMarcar: alMarcar),
        )
      else if (rolId != null)
        Text(
          _veTodas,
          style: TipografiaMaat.nota.copyWith(color: context.tokens.tenue),
        ),
    ],
  );
}

class _Casillas extends StatelessWidget {
  const _Casillas(this.areas, {required this.marcadas, required this.alMarcar});

  final List<AreaElegible> areas;
  final Set<String> marcadas;
  final MarcarArea alMarcar;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final area in areas)
        CheckboxListTile(
          value: marcadas.contains(area.id),
          title: Text(
            '${area.codigo} · ${area.nombre}',
            style: TipografiaMaat.celda,
          ),
          dense: true,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          onChanged: (marcada) => alMarcar(area.id, marcada: marcada!),
        ),
    ],
  );
}
