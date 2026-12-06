import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/montos/montos.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/con_empresa.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/maat_cabecera.dart';
import 'package:maat_presupuesto/core/widgets/maat_chip.dart';
import 'package:maat_presupuesto/core/widgets/maat_estado.dart';
import 'package:maat_presupuesto/features/presupuesto/aplicacion/presupuesto_provider.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/vista_del_presupuesto.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/ajustes_del_ejercicio.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/boton_de_ajuste.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/lineas_del_presupuesto.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/nombres_del_presupuesto.dart';
import 'package:material_symbols_icons/symbols.dart';

const _separacionCifras = 32.0;
const _bajoLasCifras = 14.0;
const _permisoVer = 'presupuesto.ver';

/// La lista de los ajustes la puede leer quien los registra o los aprueba.
const _permisosDeLosAjustes = {'presupuesto.ajustar', 'presupuesto.aprobar'};
const _sinConexion = 'Revisa tu conexión y vuelve a intentarlo.';

const Map<String, TonoDeChip> _tonosDelEstado = {
  'BORRADOR': TonoDeChip.borrador,
  'APROBADO': TonoDeChip.inmutable,
};

/// Lo que se ve en lugar de la rejilla, sin llamar a la API.
typedef _Estado = ({IconData icono, String titulo, String cuerpo});

const _Estado _sinPermiso = (
  icono: Symbols.lock,
  titulo: 'No tienes acceso al presupuesto',
  cuerpo: 'Ver el presupuesto pide el permiso presupuesto.ver.',
);

const _Estado _sinEjercicio = (
  icono: Symbols.calendar_month,
  titulo: 'Todavía no hay ejercicio de este año',
  cuerpo:
      'El presupuesto se arma por ejercicio, de enero a diciembre. Cuando '
      'exista el de este año, aquí vas a ver sus líneas de detalle.',
);

class PantallaPresupuesto extends StatelessWidget {
  const PantallaPresupuesto({super.key});

  @override
  Widget build(BuildContext context) =>
      const ConEmpresa(pantalla: _Presupuesto.new);
}

class _Presupuesto extends ConsumerWidget {
  const _Presupuesto(this.empresa);

  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final anio = empresa.ejercicioActual;
    if (!empresa.tienePermiso(_permisoVer)) return const _Aviso(_sinPermiso);
    if (anio == null) return const _Aviso(_sinEjercicio);
    final clave = (empresaId: empresa.id, anio: anio);
    return ref
        .watch(presupuestoProvider(clave))
        .when(
          data: (presupuesto) => _Contenido(presupuesto, empresa: empresa),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => _Aviso(
            (
              icono: Symbols.error,
              titulo: 'No se pudo cargar el presupuesto $anio',
              cuerpo: error is ErrorDeApi ? error.mensaje : _sinConexion,
            ),
            acciones: [
              FilledButton(
                onPressed: () => ref.invalidate(presupuestoProvider(clave)),
                child: const Text('Reintentar'),
              ),
            ],
          ),
        );
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso(
    this.aviso, {
    this.titulo = 'Presupuesto',
    this.chip,
    this.acciones = const [],
  });

  final _Estado aviso;
  final String titulo;
  final Widget? chip;
  final List<Widget> acciones;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MaatCabecera(titulo: titulo, estado: chip),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: MedidasMaat.margenLateral,
          ),
          child: MaatEstado(
            icono: aviso.icono,
            titulo: aviso.titulo,
            cuerpo: aviso.cuerpo,
            acciones: acciones,
          ),
        ),
      ],
    );
  }
}

/// La cabecera con el estado del ejercicio, la tira de cifras y las líneas.
class _Contenido extends StatefulWidget {
  const _Contenido(this.presupuesto, {required this.empresa});

  final PresupuestoEnPantalla presupuesto;
  final EmpresaElegida empresa;

  @override
  State<_Contenido> createState() => _EstadoDelContenido();
}

class _EstadoDelContenido extends State<_Contenido> {
  var _quedoUnAjustePendiente = false;

  @override
  Widget build(BuildContext context) {
    final vista = widget.presupuesto.vista;
    final titulo = 'Presupuesto ${vista.anio}';
    final chip = MaatChip.conTexto(
      vista.estado,
      _tonosDelEstado[vista.estado] ?? TonoDeChip.contorno,
    );
    if (vista.estaVacio) {
      return _Aviso(_vacioDe(vista.anio), titulo: titulo, chip: chip);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MaatCabecera(titulo: titulo, estado: chip, acciones: _acciones()),
        _Cifras(vista.cifras),
        if (_quedoUnAjustePendiente) const _AjustePendiente(),
        Expanded(child: _Cuerpo(widget.presupuesto, empresa: widget.empresa)),
      ],
    );
  }

  /// Lo aprobado ya no se edita: cambia con ajustes (D32 y D59).
  List<Widget> _acciones() => [
    if (_estaAprobado(widget.presupuesto.vista))
      BotonDeAjuste(
        presupuesto: widget.presupuesto,
        empresa: widget.empresa,
        alRegistrar: () => setState(() => _quedoUnAjustePendiente = true),
      ),
  ];
}

/// Las líneas y, en el ejercicio aprobado, sus ajustes, en un mismo
/// desplazamiento. Sin un permiso de ajustes, la lista no se pide.
class _Cuerpo extends StatelessWidget {
  const _Cuerpo(this.presupuesto, {required this.empresa});

  final PresupuestoEnPantalla presupuesto;
  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context) {
    final vista = presupuesto.vista;
    final veLosAjustes =
        _estaAprobado(vista) && _permisosDeLosAjustes.any(empresa.tienePermiso);
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LineasDelPresupuesto(lineas: vista.lineas, areas: presupuesto.areas),
          if (veLosAjustes)
            AjustesDelEjercicio(
              ejercicio: (empresaId: empresa.id, anio: vista.anio),
              lineas: etiquetasDeLasLineas(vista.lineas, presupuesto.areas),
            ),
        ],
      ),
    );
  }
}

class _AjustePendiente extends StatelessWidget {
  const _AjustePendiente();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(
        MedidasMaat.margenLateral,
        0,
        MedidasMaat.margenLateral,
        _bajoLasCifras,
      ),
      child: MaatBanner(
        tono: TonoDeBanner.confirmacion,
        mensaje:
            'El ajuste quedó pendiente: el vigente cambia cuando lo apruebe '
            'otro usuario con presupuesto.aprobar.',
      ),
    );
  }
}

bool _estaAprobado(VistaDelPresupuesto vista) => vista.estado == 'APROBADO';

_Estado _vacioDe(int anio) => (
  icono: Symbols.savings,
  titulo: 'El ejercicio $anio todavía no tiene líneas de detalle',
  cuerpo:
      'Cada línea es lo que un área va a gastar en una cuenta, mes por mes. '
      'Si es un gasto compartido, dice de qué genérico es para que su regla '
      'lo reparta.',
);

/// La tira de cinco cifras, sobre las líneas que el usuario ve.
class _Cifras extends StatelessWidget {
  const _Cifras(this.cifras);

  final Cifras cifras;

  @override
  Widget build(BuildContext context) {
    final areas = cifras.responsables == 1 ? 'área' : 'áreas';
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        MedidasMaat.margenLateral,
        0,
        MedidasMaat.margenLateral,
        _bajoLasCifras,
      ),
      child: Wrap(
        spacing: _separacionCifras,
        runSpacing: MedidasMaat.cabeceraGap,
        children: [
          _Cifra('Total del ejercicio', 'L ${formatearMonto(cifras.total)}'),
          _Cifra(
            'Compartido, con genérico',
            'L ${formatearMonto(cifras.compartido)}',
          ),
          _Cifra('Líneas de detalle', '${cifras.lineas}'),
          _Cifra('Cuentas', '${cifras.cuentas}'),
          _Cifra('Responsables', '${cifras.responsables} $areas'),
        ],
      ),
    );
  }
}

class _Cifra extends StatelessWidget {
  const _Cifra(this.rotulo, this.valor);

  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          rotulo.toUpperCase(),
          style: TipografiaMaat.encabezado.copyWith(
            color: context.tokens.tenue,
          ),
        ),
        Text(valor, style: TipografiaMaat.cifraResumen),
      ],
    );
  }
}
