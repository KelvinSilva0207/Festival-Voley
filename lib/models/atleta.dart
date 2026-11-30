/// Representa un atleta inscrito y el estado de las dos partes de su pago.
class Atleta {
  final String id;
  final String grupoId;
  final String nombre;
  final String apellido;
  final String cedula;
  final bool pagoDivisa;
  final String? notaDivisa;
  final bool pagoBs;
  final String? referenciaBs;

  const Atleta({
    required this.id,
    required this.grupoId,
    required this.nombre,
    required this.apellido,
    required this.cedula,
    required this.pagoDivisa,
    this.notaDivisa,
    required this.pagoBs,
    this.referenciaBs,
  });

  /// Estado calculado de la inscripción:
  /// "solvente" si ambos pagos están confirmados,
  /// "parcial" si solo uno lo está y
  /// "pendiente" si ninguno lo está.
  String get estadoPago {
    if (pagoDivisa && pagoBs) return 'solvente';
    if (pagoDivisa || pagoBs) return 'parcial';
    return 'pendiente';
  }

  factory Atleta.fromJson(Map<String, dynamic> json) {
    return Atleta(
      id: json['id'] as String,
      grupoId: json['grupoId'] as String,
      nombre: json['nombre'] as String,
      apellido: json['apellido'] as String,
      cedula: json['cedula'] as String,
      pagoDivisa: json['pagoDivisa'] as bool? ?? false,
      notaDivisa: json['notaDivisa'] as String?,
      pagoBs: json['pagoBs'] as bool? ?? false,
      referenciaBs: json['referenciaBs'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'grupoId': grupoId,
      'nombre': nombre,
      'apellido': apellido,
      'cedula': cedula,
      'pagoDivisa': pagoDivisa,
      'notaDivisa': notaDivisa,
      'pagoBs': pagoBs,
      'referenciaBs': referenciaBs,
    };
  }
}
