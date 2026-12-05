import '../utils/cedula.dart';

/// Representa un atleta inscrito y lo que le corresponde pagar por cada medio.
///
/// Cada tramo es independiente:
/// - [montoDivisa]/[montoBs]: monto asignado.
/// - [abonoDivisa]/[abonoBs]: monto abonado (puede ser parcial).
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
  final double abonoDivisa;
  final double abonoBs;
  final String? notaDivisa;
  final String? referenciaBs;

  /// Nota libre del atleta (por ejemplo, "exonerada" o "ida y vuelta").
  final String? nota;

  /// Asistencia al evento o abordaje en transporte.
  final bool asistio;

  /// Objetivos individuales opcionales de recaudación.
  final double? metaDivisa;
  final double? metaBs;

  const Atleta._({
    required this.id,
    required this.grupoId,
    required this.nombre,
    required this.apellido,
    required this.cedula,
    required this.montoDivisa,
    required this.montoBs,
    required this.abonoDivisa,
    required this.abonoBs,
    this.notaDivisa,
    this.referenciaBs,
    this.nota,
    required this.asistio,
    this.metaDivisa,
    this.metaBs,
  });

  factory Atleta({
    required String id,
    required String grupoId,
    required String nombre,
    required String apellido,
    required String cedula,
    double montoDivisa = 0.0,
    double montoBs = 0.0,
    double abonoDivisa = 0.0,
    double abonoBs = 0.0,
    bool? pagoDivisa,
    bool? pagoBs,
    String? notaDivisa,
    String? referenciaBs,
    String? nota,
    bool asistio = false,
    double? metaDivisa,
    double? metaBs,
  }) {
    final ad = abonoDivisa != 0.0
        ? abonoDivisa
        : ((pagoDivisa ?? false) && montoDivisa > 0 ? montoDivisa : 0.0);
    final ab = abonoBs != 0.0
        ? abonoBs
        : ((pagoBs ?? false) && montoBs > 0 ? montoBs : 0.0);
    return Atleta._(
      id: id,
      grupoId: grupoId,
      nombre: nombre,
      apellido: apellido,
      cedula: cedula,
      montoDivisa: montoDivisa,
      montoBs: montoBs,
      abonoDivisa: ad,
      abonoBs: ab,
      notaDivisa: notaDivisa,
      referenciaBs: referenciaBs,
      nota: nota,
      asistio: asistio,
      metaDivisa: metaDivisa,
      metaBs: metaBs,
    );
  }

  /// Cédula con puntos cada tres dígitos, incluso si se guardó sin formatear.
  String get cedulaFormateada => formatearCedula(cedula);

  double get abonoDivisaEfectivo => _cap(abonoDivisa, montoDivisa);
  double get abonoBsEfectivo => _cap(abonoBs, montoBs);

  double get saldoDivisa => _saldo(montoDivisa, abonoDivisa);
  double get saldoBs => _saldo(montoBs, abonoBs);

  bool get divisaCubierta => montoDivisa <= 0 || abonoDivisaEfectivo >= montoDivisa;
  bool get bsCubierto => montoBs <= 0 || abonoBsEfectivo >= montoBs;

  // Compatibilidad con código/UI existente.
  bool get pagoDivisa => divisaCubierta && montoDivisa > 0;
  bool get pagoBs => bsCubierto && montoBs > 0;

  double get totalAsignado => montoDivisa + montoBs;

  /// Total efectivamente abonado (capado al monto asignado).
  double get totalPagado => abonoDivisaEfectivo + abonoBsEfectivo;

  double get recaudadoDivisa => abonoDivisaEfectivo;
  double get recaudadoBs => abonoBsEfectivo;

  static double _cap(double abono, double monto) {
    if (monto <= 0) return 0.0;
    if (abono <= 0) return 0.0;
    return abono >= monto ? monto : abono;
  }

  static double _saldo(double monto, double abono) {
    if (monto <= 0) return 0.0;
    final restante = monto - (abono < 0 ? 0 : abono);
    return restante > 0 ? restante : 0.0;
  }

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
    double? abonoDivisa,
    double? abonoBs,
    bool? pagoDivisa,
    bool? pagoBs,
    Object? notaDivisa = _sinCambio,
    Object? referenciaBs = _sinCambio,
    Object? nota = _sinCambio,
    bool? asistio,
    Object? metaDivisa = _sinCambio,
    Object? metaBs = _sinCambio,
  }) {
    final nuevoMontoDivisa = montoDivisa ?? this.montoDivisa;
    final nuevoMontoBs = montoBs ?? this.montoBs;
    final nuevoAbonoDivisa = abonoDivisa ??
        (pagoDivisa != null
            ? (pagoDivisa && nuevoMontoDivisa > 0 ? nuevoMontoDivisa : 0.0)
            : this.abonoDivisa);
    final nuevoAbonoBs = abonoBs ??
        (pagoBs != null
            ? (pagoBs && nuevoMontoBs > 0 ? nuevoMontoBs : 0.0)
            : this.abonoBs);

    return Atleta(
      id: id ?? this.id,
      grupoId: grupoId ?? this.grupoId,
      nombre: nombre ?? this.nombre,
      apellido: apellido ?? this.apellido,
      cedula: cedula ?? this.cedula,
      montoDivisa: nuevoMontoDivisa,
      montoBs: nuevoMontoBs,
      abonoDivisa: nuevoAbonoDivisa,
      abonoBs: nuevoAbonoBs,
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
        abonoDivisa: pagadoDivisa,
        abonoBs: pagadoBs > 0 ? pagadoBs : (restanteBs <= 0 ? (restanteBs > 0 ? restanteBs : 0.0) : 0.0),
        notaDivisa: json['notaDivisa'] as String?,
        referenciaBs: json['referenciaBs'] as String?,
        nota: json['nota'] as String?,
        asistio: json['asistio'] as bool? ?? false,
        metaDivisa: _leerMeta(json['metaDivisa']),
        metaBs: _leerMeta(json['metaBs']),
      );
    }

    final montoDivisa = _leerDouble(json['montoDivisa']) ?? 0.0;
    final montoBs = _leerDouble(json['montoBs']) ?? 0.0;
    final abonoDivisa = _leerDouble(json['abonoDivisa']);
    final abonoBs = _leerDouble(json['abonoBs']);

    return Atleta(
      id: json['id'] as String,
      grupoId: json['grupoId'] as String,
      nombre: nombre,
      apellido: apellido,
      cedula: cedula,
      montoDivisa: montoDivisa,
      montoBs: montoBs,
      abonoDivisa: abonoDivisa ?? ((json['pagoDivisa'] as bool? ?? false) ? montoDivisa : 0.0),
      abonoBs: abonoBs ?? ((json['pagoBs'] as bool? ?? false) ? montoBs : 0.0),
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
      'abonoDivisa': abonoDivisa,
      'abonoBs': abonoBs,
      // compat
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
