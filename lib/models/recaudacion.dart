import 'atleta.dart';
import 'grupo.dart';

/// Totales de cobro en ambas monedas y, si existe, lo que falta para la meta.
///
/// La meta del grupo tiene prioridad sobre la suma de metas individuales. Si
/// el grupo no define meta, se usa la suma de las metas de sus atletas.
class Recaudacion {
  const Recaudacion({
    required this.recaudadoDivisa,
    required this.recaudadoBs,
    this.metaDivisa,
    this.metaBs,
  });

  final double recaudadoDivisa;
  final double recaudadoBs;
  final double? metaDivisa;
  final double? metaBs;

  double? get faltaDivisa => _falta(metaDivisa, recaudadoDivisa);

  double? get faltaBs => _falta(metaBs, recaudadoBs);

  bool get tieneMeta => metaDivisa != null || metaBs != null;

  Recaudacion conMetas({double? metaDivisa, double? metaBs}) => Recaudacion(
    recaudadoDivisa: recaudadoDivisa,
    recaudadoBs: recaudadoBs,
    metaDivisa: metaDivisa,
    metaBs: metaBs,
  );

  factory Recaudacion.deGrupo(Grupo grupo, Iterable<Atleta> atletas) {
    final base = _deAtletas(atletas);
    return base.conMetas(
      metaDivisa: grupo.metaDivisa ?? base.metaDivisa,
      metaBs: grupo.metaBs ?? base.metaBs,
    );
  }

  factory Recaudacion.general(
    Iterable<Grupo> grupos,
    Iterable<Atleta> atletas,
  ) {
    final base = _deAtletas(atletas);
    final gruposConMeta = grupos.where(
      (grupo) => grupo.metaDivisa != null || grupo.metaBs != null,
    );

    if (gruposConMeta.isEmpty) return base;

    var metaDivisa = 0.0;
    var metaBs = 0.0;
    var hayMetaDivisa = false;
    var hayMetaBs = false;
    for (final grupo in gruposConMeta) {
      if (grupo.metaDivisa != null) {
        metaDivisa += grupo.metaDivisa!;
        hayMetaDivisa = true;
      }
      if (grupo.metaBs != null) {
        metaBs += grupo.metaBs!;
        hayMetaBs = true;
      }
    }

    return base.conMetas(
      metaDivisa: hayMetaDivisa ? metaDivisa : base.metaDivisa,
      metaBs: hayMetaBs ? metaBs : base.metaBs,
    );
  }

  static Recaudacion _deAtletas(Iterable<Atleta> atletas) {
    var divisa = 0.0;
    var bs = 0.0;
    var metaDivisa = 0.0;
    var metaBs = 0.0;
    var hayMetaDivisa = false;
    var hayMetaBs = false;

    for (final atleta in atletas) {
      divisa += atleta.recaudadoDivisa;
      bs += atleta.recaudadoBs;
      if (atleta.metaDivisa != null) {
        metaDivisa += atleta.metaDivisa!;
        hayMetaDivisa = true;
      }
      if (atleta.metaBs != null) {
        metaBs += atleta.metaBs!;
        hayMetaBs = true;
      }
    }

    return Recaudacion(
      recaudadoDivisa: divisa,
      recaudadoBs: bs,
      metaDivisa: hayMetaDivisa ? metaDivisa : null,
      metaBs: hayMetaBs ? metaBs : null,
    );
  }

  static double? _falta(double? meta, double recaudado) {
    if (meta == null) return null;
    final falta = meta - recaudado;
    return falta > 0 ? falta : 0.0;
  }
}
