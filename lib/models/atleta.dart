import '../utils/cedula.dart';

/// Representa un atleta inscrito y lo que le corresponde pagar por cada medio.
///
/// Cada tramo es independiente:
/// - [montoDivisa]: monto asignado a pagar en divisa ($).
/// - [montoBs]: monto asignado a pagar en bolívares (Bs, transferencia/pago
///   móvil).
/// - [pagoDivisa] y [pagoBs]: si el atleta ya cubrió ese tramo.
///
/// Un monto en cero significa que ese tramo no aplica.
class Atleta {
  static const Object _sinCambio = Object();

  /// Monedas usadas en formularios, tarjetas y textos exportables.
  static const String monedaDivisa = r'$';
  static const String monedaBs = 'Bs';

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

  /// Nota libre del atleta (por ejemplo, "exonerada" o "ida y vuelta").
  final String? nota;

  /// Asistencia al evento o abordaje en transporte.
  final bool asistio;

  /// Objetivos individuales opcionales de recaudación.
  final double? metaDivisa;
  final double? metaBs;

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
    this.nota,
    this.asistio = false,
    this.metaDivisa,
    this.metaBs,
  });

  /// Cédula con puntos cada tres dígitos, incluso si se guardó sin formatear.
  String get cedulaFormateada => formatearCedula(cedula);

  bool get divisaCubierta => montoDivisa <= 0 || pagoDivisa;

  bool get bsCubierto => montoBs <= 0 || pagoBs;

  double get totalAsignado => montoDivisa + montoBs;

  /// Total efectivamente abonado; un tramo sin marcar no suma aunque tenga
  /// monto asignado.
  double get totalPagado =>
      (pagoDivisa ? montoDivisa : 0.0) + (pagoBs ? montoBs : 0.0);

  double get recaudadoDivisa => pagoDivisa ? montoDivisa : 0.0;

  double get recaudadoBs => pagoBs ? montoBs : 0.0;

  /// Lo que falta para la meta individual; null si no hay meta definida.
  double? get faltaDivisa => _calcularFalta(metaDivisa, recaudadoDivisa);

  double? get faltaBs => _calcularFalta(metaBs, recaudadoBs);

  static double? _calcularFalta(double? meta, double recaudado) {
    if (meta == null) return null;
    final falta = meta - recaudado;
    return falta > 0 ? falta : 0.0;
  }

  /// Estado según los montos abonados:
  /// - "pendiente": no hay pagos marcados o el monto pagado es 0.
  /// - "parcial": pagó algo pero aún falta para cubrir el total asignado.
  /// - "solvente": cubrió por completo el total asignado (que debe ser > 0).
  String get estadoPago {
    final pagado = totalPagado;
    if (pagado <= 0) return 'pendiente';

    final total = totalAsignado;
    if (total > 0 && pagado >= total) return 'solvente';

    return 'parcial';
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
    Object? nota = _sinCambio,
    bool? asistio,
    Object? metaDivisa = _sinCambio,
    Object? metaBs = _sinCambio,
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
      nota: identical(nota, _sinCambio) ? this.nota : nota as String?,
      asistio: asistio ?? this.asistio,
      metaDivisa: identical(metaDivisa, _sinCambio)
          ? this.metaDivisa
          : metaDivisa as double?,
      metaBs: identical(metaBs, _sinCambio) ? this.metaBs : metaBs as double?,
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
        nota: json['nota'] as String?,
        asistio: json['asistio'] as bool? ?? false,
        metaDivisa: _leerMeta(json['metaDivisa']),
        metaBs: _leerMeta(json['metaBs']),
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
      nota: json['nota'] as String?,
      asistio: json['asistio'] as bool? ?? false,
      metaDivisa: _leerMeta(json['metaDivisa']),
      metaBs: _leerMeta(json['metaBs']),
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
      'nota': nota,
      'asistio': asistio,
      'metaDivisa': metaDivisa,
      'metaBs': metaBs,
    };
  }

  static double? _leerDouble(dynamic valor) {
    if (valor is num) return valor.toDouble();
    if (valor is String) return double.tryParse(valor.replaceAll(',', '.'));
    return null;
  }

  static double? _leerMeta(dynamic valor) {
    final meta = _leerDouble(valor);
    if (meta == null || meta < 0 || !meta.isFinite) return null;
    return meta;
  }
}
