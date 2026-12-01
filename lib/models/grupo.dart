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

  const Grupo({
    required this.id,
    required this.nombre,
    this.metaDivisa,
    this.metaBs,
  });

  Grupo copyWith({
    String? id,
    String? nombre,
    Object? metaDivisa = _sinCambio,
    Object? metaBs = _sinCambio,
  }) {
    return Grupo(
      id: id ?? this.id,
      nombre: nombre ?? this.nombre,
      metaDivisa: identical(metaDivisa, _sinCambio)
          ? this.metaDivisa
          : metaDivisa as double?,
      metaBs: identical(metaBs, _sinCambio) ? this.metaBs : metaBs as double?,
    );
  }

  factory Grupo.fromJson(Map<String, dynamic> json) {
    return Grupo(
      id: json['id'] as String,
      nombre: json['nombre'] as String,
      metaDivisa: _leerMeta(json['metaDivisa']),
      metaBs: _leerMeta(json['metaBs']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nombre': nombre,
      'metaDivisa': metaDivisa,
      'metaBs': metaBs,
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
