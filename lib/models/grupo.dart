/// Representa un grupo de competencia, por ejemplo "Grupo A".
class Grupo {
  static const double montoInscripcionDefectoPorDefecto = 10.0;

  final String id;
  final String nombre;

  /// Monto de inscripción sugerido para los atletas nuevos de este grupo.
  final double montoInscripcionDefecto;

  const Grupo({
    required this.id,
    required this.nombre,
    this.montoInscripcionDefecto = montoInscripcionDefectoPorDefecto,
  });

  Grupo copyWith({
    String? id,
    String? nombre,
    double? montoInscripcionDefecto,
  }) {
    return Grupo(
      id: id ?? this.id,
      nombre: nombre ?? this.nombre,
      montoInscripcionDefecto:
          montoInscripcionDefecto ?? this.montoInscripcionDefecto,
    );
  }

  factory Grupo.fromJson(Map<String, dynamic> json) {
    return Grupo(
      id: json['id'] as String,
      nombre: json['nombre'] as String,
      montoInscripcionDefecto: _leerMonto(json['montoInscripcionDefecto']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nombre': nombre,
      'montoInscripcionDefecto': montoInscripcionDefecto,
    };
  }

  static double _leerMonto(dynamic valor) {
    final monto = valor is num
        ? valor.toDouble()
        : valor is String
        ? double.tryParse(valor.replaceAll(',', '.'))
        : null;
    if (monto == null || !monto.isFinite || monto <= 0) {
      return montoInscripcionDefectoPorDefecto;
    }
    return monto;
  }
}
