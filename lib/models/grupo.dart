/// Representa un grupo de competencia, por ejemplo "Grupo A".
class Grupo {
  final String id;
  final String nombre;

  const Grupo({
    required this.id,
    required this.nombre,
  });

  factory Grupo.fromJson(Map<String, dynamic> json) {
    return Grupo(
      id: json['id'] as String,
      nombre: json['nombre'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nombre': nombre,
    };
  }
}
