import '../utils/cedula.dart';

/// Representa un atleta inscrito y lo que le corresponde pagar por cada medio.
///
/// Cada tramo es independiente:
/// - [montoDivisa]: monto asignado a pagar en divisa.
/// - [montoBs]: monto asignado a pagar en bolívares (transferencia/pago móvil).
/// - [pagoDivisa] y [pagoBs]: si el atleta ya cubrió ese tramo.
///
/// Un monto en cero significa que ese tramo no aplica y se considera cubierto.
class Atleta {
  static const Object _sinCambio = Object();

  final String id;
  final String grupoId;
  final String nombre;
  final String apellido;
  final String cedula;
  final double montoDivisa;
  final double montoBs;
  final bool pagoDivisa;
  final bool pagoBs;
  final String? notaDivisa;
  final String? referenciaBs;

  const Atleta({
    required this.id,
    required this.grupoId,
    required this.nombre,
    required this.apellido,
    required this.cedula,
    this.montoDivisa = 0.0,
    this.montoBs = 0.0,
    this.pagoDivisa = false,
    this.pagoBs = false,
    this.notaDivisa,
    this.referenciaBs,
  });

  /// Cédula con puntos cada tres dígitos, incluso si se guardó sin formatear.
  String get cedulaFormateada => formatearCedula(cedula);

  bool get divisaCubierta => montoDivisa <= 0 || pagoDivisa;

  bool get bsCubierto => montoBs <= 0 || pagoBs;

  double get totalAsignado => montoDivisa + montoBs;

  /// Estado según lo pagado en cada tramo asignado:
  /// - "solvente": cubrió divisa y bolívares (los montos en cero cuentan como
  ///   cubiertos).
  /// - "parcial": pagó uno de los dos tramos y aún debe el otro.
  /// - "pendiente": no ha pagado ninguno de los montos asignados.
  String get estadoPago {
    if (divisaCubierta && bsCubierto) return 'solvente';

    final pagoDivisaReal = montoDivisa > 0 && pagoDivisa;
    final pagoBsReal = montoBs > 0 && pagoBs;
    if (pagoDivisaReal || pagoBsReal) return 'parcial';

    return 'pendiente';
  }

  Atleta copyWith({
    String? id,
    String? grupoId,
    String? nombre,
    String? apellido,
    String? cedula,
    double? montoDivisa,
    double? montoBs,
    bool? pagoDivisa,
    bool? pagoBs,
    Object? notaDivisa = _sinCambio,
    Object? referenciaBs = _sinCambio,
  }) {
    return Atleta(
      id: id ?? this.id,
      grupoId: grupoId ?? this.grupoId,
      nombre: nombre ?? this.nombre,
      apellido: apellido ?? this.apellido,
      cedula: cedula ?? this.cedula,
      montoDivisa: montoDivisa ?? this.montoDivisa,
      montoBs: montoBs ?? this.montoBs,
      pagoDivisa: pagoDivisa ?? this.pagoDivisa,
      pagoBs: pagoBs ?? this.pagoBs,
      notaDivisa: identical(notaDivisa, _sinCambio)
          ? this.notaDivisa
          : notaDivisa as String?,
      referenciaBs: identical(referenciaBs, _sinCambio)
          ? this.referenciaBs
          : referenciaBs as String?,
    );
  }

  factory Atleta.fromJson(Map<String, dynamic> json) {
    final nombre = json['nombre'] as String? ?? '';
    final apellido = json['apellido'] as String? ?? '';
    final cedula = json['cedula'] as String? ?? '';

    // Los respaldos anteriores guardaban un total y los montos ya abonados.
    // En ese esquema no existía un monto asignado por tramo, así que se
    // reconstruye: lo abonado en divisa se conserva como tramo cubierto y el
    // resto del total queda como deuda en bolívares.
    final tieneEsquemaAnterior = json.containsKey('montoTotalInscripcion');
    if (tieneEsquemaAnterior) {
      final total = _leerDouble(json['montoTotalInscripcion']) ?? 0.0;
      final pagadoDivisa = _leerDouble(json['montoDivisa']) ?? 0.0;
      final pagadoBs = _leerDouble(json['montoTransferencia']) ?? 0.0;
      final restanteBs = total - pagadoDivisa;

      return Atleta(
        id: json['id'] as String,
        grupoId: json['grupoId'] as String,
        nombre: nombre,
        apellido: apellido,
        cedula: cedula,
        montoDivisa: pagadoDivisa,
        montoBs: restanteBs > 0 ? restanteBs : pagadoBs,
        pagoDivisa: pagadoDivisa > 0,
        pagoBs: pagadoBs > 0 || restanteBs <= 0,
        notaDivisa: json['notaDivisa'] as String?,
        referenciaBs: json['referenciaBs'] as String?,
      );
    }

    return Atleta(
      id: json['id'] as String,
      grupoId: json['grupoId'] as String,
      nombre: nombre,
      apellido: apellido,
      cedula: cedula,
      montoDivisa: _leerDouble(json['montoDivisa']) ?? 0.0,
      montoBs: _leerDouble(json['montoBs']) ?? 0.0,
      pagoDivisa: json['pagoDivisa'] as bool? ?? false,
      pagoBs: json['pagoBs'] as bool? ?? false,
      notaDivisa: json['notaDivisa'] as String?,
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
      'montoDivisa': montoDivisa,
      'montoBs': montoBs,
      'pagoDivisa': pagoDivisa,
      'pagoBs': pagoBs,
      'notaDivisa': notaDivisa,
      'referenciaBs': referenciaBs,
    };
  }

  static double? _leerDouble(dynamic valor) {
    if (valor is num) return valor.toDouble();
    if (valor is String) return double.tryParse(valor.replaceAll(',', '.'));
    return null;
  }
}
