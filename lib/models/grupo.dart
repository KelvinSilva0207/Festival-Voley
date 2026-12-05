/// Representa un grupo de competencia, por ejemplo "Grupo A".
///
/// [metaDivisa] y [metaBs] son objetivos opcionales de recaudación. Si no se
/// definen, el grupo no muestra "falta" aunque tenga atletas inscritos.
class Grupo {
  static const Object _sinCambio = Object();

  final String id;
  final String nombre;
  final double? metaDivisa;
  final double? metaBs;

  // Preferencias/configuración del grupo.
  final bool pagosActivos;
  final bool permiteDivisa;
  final bool permiteBs;
  final bool transporteActivo;
  final bool asistenciaActiva;
  final bool notasActivas;

  const Grupo({
    required this.id,
    required this.nombre,
    this.metaDivisa,
    this.metaBs,
    this.pagosActivos = true,
    this.permiteDivisa = true,
    this.permiteBs = true,
    this.transporteActivo = false,
    this.asistenciaActiva = true,
    this.notasActivas = true,
  });

  Grupo copyWith({
    String? id,
    String? nombre,
    Object? metaDivisa = _sinCambio,
    Object? metaBs = _sinCambio,
    bool? pagosActivos,
    bool? permiteDivisa,
    bool? permiteBs,
    bool? transporteActivo,
    bool? asistenciaActiva,
    bool? notasActivas,
  }) {
    return Grupo(
      id: id ?? this.id,
      nombre: nombre ?? this.nombre,
      metaDivisa: identical(metaDivisa, _sinCambio)
          ? this.metaDivisa
          : metaDivisa as double?,
      metaBs: identical(metaBs, _sinCambio) ? this.metaBs : metaBs as double?,
      pagosActivos: pagosActivos ?? this.pagosActivos,
      permiteDivisa: permiteDivisa ?? this.permiteDivisa,
      permiteBs: permiteBs ?? this.permiteBs,
      transporteActivo: transporteActivo ?? this.transporteActivo,
      asistenciaActiva: asistenciaActiva ?? this.asistenciaActiva,
      notasActivas: notasActivas ?? this.notasActivas,
    );
  }

  factory Grupo.fromJson(Map<String, dynamic> json) {
    return Grupo(
      id: json['id'] as String,
      nombre: json['nombre'] as String,
      metaDivisa: _leerMeta(json['metaDivisa']),
      metaBs: _leerMeta(json['metaBs']),
      pagosActivos: json['pagosActivos'] as bool? ?? true,
      permiteDivisa: json['permiteDivisa'] as bool? ?? true,
      permiteBs: json['permiteBs'] as bool? ?? true,
      transporteActivo: json['transporteActivo'] as bool? ?? false,
      asistenciaActiva: json['asistenciaActiva'] as bool? ?? true,
      notasActivas: json['notasActivas'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nombre': nombre,
      'metaDivisa': metaDivisa,
      'metaBs': metaBs,
      'pagosActivos': pagosActivos,
      'permiteDivisa': permiteDivisa,
      'permiteBs': permiteBs,
      'transporteActivo': transporteActivo,
      'asistenciaActiva': asistenciaActiva,
      'notasActivas': notasActivas,
    };
  }

  static double? _leerMeta(dynamic valor) {
    final parsed = valor is num
        ? valor.toDouble()
        : valor is String
        ? double.tryParse(valor.replaceAll(',', '.'))
        : null;
    if (parsed == null || parsed < 0 || !parsed.isFinite) return null;
    return parsed;
  }
}
