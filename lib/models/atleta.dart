import '../utils/cedula.dart';

/// Representa un atleta inscrito y los montos abonados de su inscripción.
///
/// El pago ya no está limitado a un 50/50: cada atleta puede cubrir el total
/// con cualquier combinación de divisa y transferencia/pago móvil.
class Atleta {
  static const double montoTotalInscripcionPorDefecto = 10.0;
  static const Object _sinCambio = Object();

  final String id;
  final String grupoId;
  final String nombre;
  final String apellido;
  final String cedula;
  final double montoDivisa;
  final double montoTransferencia;
  final double montoTotalInscripcion;
  final String? notaDivisa;
  final String? referenciaBs;

  const Atleta({
    required this.id,
    required this.grupoId,
    required this.nombre,
    required this.apellido,
    required this.cedula,
    this.montoDivisa = 0.0,
    this.montoTransferencia = 0.0,
    this.montoTotalInscripcion = montoTotalInscripcionPorDefecto,
    this.notaDivisa,
    this.referenciaBs,
  });

  /// Cédula con puntos cada tres dígitos, incluso si se guardó sin formatear.
  String get cedulaFormateada => formatearCedula(cedula);

  /// Compatibilidad con código que aún consulta si hay pago por un método.
  bool get pagoDivisa => montoDivisa > 0;
  bool get pagoBs => montoTransferencia > 0;

  double get totalPagado => montoDivisa + montoTransferencia;

  double get saldoPendiente {
    final saldo = montoTotalInscripcion - totalPagado;
    return saldo > 0 ? saldo : 0.0;
  }

  double get progresoPago {
    if (montoTotalInscripcion <= 0) return 0.0;
    return (totalPagado / montoTotalInscripcion).clamp(0.0, 1.0).toDouble();
  }

  /// Estado calculado dinámicamente a partir de los montos abonados:
  /// - "solvente" si `montoDivisa + montoTransferencia` cubre el total
  ///   de inscripción (que debe ser mayor que cero).
  /// - "parcial" si hay abonos pero aún no cubren el total.
  /// - "pendiente" si no hay abonos.
  String get estadoPago {
    final pagado = totalPagado;

    if (pagado <= 0) return 'pendiente';
    if (montoTotalInscripcion > 0 && pagado >= montoTotalInscripcion) {
      return 'solvente';
    }
    return 'parcial';
  }

  Atleta copyWith({
    String? id,
    String? grupoId,
    String? nombre,
    String? apellido,
    String? cedula,
    double? montoDivisa,
    double? montoTransferencia,
    double? montoTotalInscripcion,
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
      montoTransferencia: montoTransferencia ?? this.montoTransferencia,
      montoTotalInscripcion:
          montoTotalInscripcion ?? this.montoTotalInscripcion,
      notaDivisa: identical(notaDivisa, _sinCambio)
          ? this.notaDivisa
          : notaDivisa as String?,
      referenciaBs: identical(referenciaBs, _sinCambio)
          ? this.referenciaBs
          : referenciaBs as String?,
    );
  }

  factory Atleta.fromJson(Map<String, dynamic> json) {
    final total = _leerDouble(json['montoTotalInscripcion']) ??
        montoTotalInscripcionPorDefecto;

    var divisa = _leerDouble(json['montoDivisa']);
    var transferencia = _leerDouble(json['montoTransferencia']);

    // Migración de registros guardados con los antiguos booleanos 50/50.
    final divisaLegacy = json['pagoDivisa'] as bool?;
    final transferenciaLegacy = json['pagoBs'] as bool?;
    if (divisa == null && divisaLegacy != null) {
      divisa = divisaLegacy ? total / 2 : 0.0;
    }
    if (transferencia == null && transferenciaLegacy != null) {
      transferencia = transferenciaLegacy ? total / 2 : 0.0;
    }

    return Atleta(
      id: json['id'] as String,
      grupoId: json['grupoId'] as String,
      nombre: json['nombre'] as String,
      apellido: json['apellido'] as String,
      cedula: json['cedula'] as String,
      montoDivisa: divisa ?? 0.0,
      montoTransferencia: transferencia ?? 0.0,
      montoTotalInscripcion: total,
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
      'montoTransferencia': montoTransferencia,
      'montoTotalInscripcion': montoTotalInscripcion,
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
