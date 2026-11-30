import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/atleta.dart';
import '../models/grupo.dart';

/// Persistencia local offline-first de grupos y atletas.
///
/// Los datos se guardan como JSON en SharedPreferences. Use [create] para
/// obtener una instancia lista para usar: ya se encarga de crear los tres
/// grupos por defecto cuando no existe información guardada.
class StorageService {
  StorageService._(this._prefs);

  static const String _gruposKey = 'festival_voley_grupos';
  static const String _atletasKey = 'festival_voley_atletas';
  static const String _montoTotalKey =
      'festival_voley_monto_total_inscripcion';
  static const int _versionRespaldo = 1;

  static const List<Grupo> _gruposPorDefecto = [
    Grupo(id: 'grupo-1', nombre: 'Grupo 1'),
    Grupo(id: 'grupo-2', nombre: 'Grupo 2'),
    Grupo(id: 'grupo-3', nombre: 'Grupo 3'),
  ];

  final SharedPreferences _prefs;

  /// Crea el servicio e inicializa los grupos por defecto si es la primera vez.
  ///
  /// El parámetro [prefs] es opcional y facilita inyectar preferencias en
  /// pruebas; en la app no hace falta pasar nada.
  static Future<StorageService> create([SharedPreferences? prefs]) async {
    final service = StorageService._(
      prefs ?? await SharedPreferences.getInstance(),
    );
    await service._inicializarSiEsNecesario();
    return service;
  }

  Future<void> _inicializarSiEsNecesario() async {
    if (_prefs.getString(_gruposKey) == null) {
      await _guardarGrupos(_gruposPorDefecto);
    }
    if (_prefs.getString(_atletasKey) == null) {
      await _guardarAtletas(const <Atleta>[]);
    }
    if (_prefs.get(_montoTotalKey) == null) {
      await _prefs.setDouble(
        _montoTotalKey,
        Atleta.montoTotalInscripcionPorDefecto,
      );
    }
  }

  /// Monto de inscripción sugerido para atletas nuevos, configurable por el
  /// usuario. Cada atleta puede sobrescribirlo al guardar su ficha.
  Future<double> montoTotalPorDefecto() async {
    final valor = _prefs.get(_montoTotalKey);
    if (valor is num && valor.isFinite && valor > 0) {
      return valor.toDouble();
    }
    if (valor is String) {
      final parseado = double.tryParse(valor.replaceAll(',', '.'));
      if (parseado != null && parseado.isFinite && parseado > 0) {
        return parseado;
      }
    }
    return Atleta.montoTotalInscripcionPorDefecto;
  }

  Future<void> establecerMontoTotalPorDefecto(double monto) async {
    if (!monto.isFinite || monto <= 0) {
      throw ArgumentError.value(
        monto,
        'monto',
        'El monto de inscripción debe ser mayor que cero.',
      );
    }
    await _prefs.setDouble(_montoTotalKey, monto);
  }

  // ---------------------------------------------------------------------------
  // Lectura y escritura de listas completas
  // ---------------------------------------------------------------------------

  Future<List<Grupo>> obtenerGrupos() async => _leerGrupos();

  Future<List<Atleta>> obtenerAtletas() async => _leerAtletas();

  Future<List<Atleta>> obtenerAtletasPorGrupo(String grupoId) async {
    return _leerAtletas().where((atleta) => atleta.grupoId == grupoId).toList();
  }

  List<Grupo> _leerGrupos() {
    final raw = _prefs.getString(_gruposKey);
    if (raw == null) return const <Grupo>[];

    final decoded = jsonDecode(raw);
    if (decoded is! List) return const <Grupo>[];

    return decoded
        .whereType<Map<String, dynamic>>()
        .map((json) => Grupo.fromJson(json))
        .toList();
  }

  List<Atleta> _leerAtletas() {
    final raw = _prefs.getString(_atletasKey);
    if (raw == null) return const <Atleta>[];

    final decoded = jsonDecode(raw);
    if (decoded is! List) return const <Atleta>[];

    return decoded
        .whereType<Map<String, dynamic>>()
        .map((json) => Atleta.fromJson(json))
        .toList();
  }

  Future<void> _guardarGrupos(List<Grupo> grupos) {
    final json = grupos.map((grupo) => grupo.toJson()).toList();
    return _prefs.setString(_gruposKey, jsonEncode(json));
  }

  Future<void> _guardarAtletas(List<Atleta> atletas) {
    final json = atletas.map((atleta) => atleta.toJson()).toList();
    return _prefs.setString(_atletasKey, jsonEncode(json));
  }

  // ---------------------------------------------------------------------------
  // CRUD de grupos
  // ---------------------------------------------------------------------------

  Future<void> crearGrupo(Grupo grupo) async {
    final grupos = _leerGrupos();
    if (grupos.any((g) => g.id == grupo.id)) {
      throw ArgumentError('Ya existe un grupo con id "${grupo.id}".');
    }
    await _guardarGrupos([...grupos, grupo]);
  }

  Future<void> editarGrupo(Grupo grupo) async {
    final grupos = _leerGrupos();
    final index = grupos.indexWhere((g) => g.id == grupo.id);
    if (index == -1) {
      throw StateError('No existe un grupo con id "${grupo.id}".');
    }
    grupos[index] = grupo;
    await _guardarGrupos(grupos);
  }

  /// Cambia el monto de inscripción por defecto de un grupo sin alterar sus
  /// atletas ni el resto de sus datos.
  Future<void> actualizarMontoInscripcionGrupo(
    String grupoId,
    double monto,
  ) async {
    if (!monto.isFinite || monto <= 0) {
      throw ArgumentError.value(
        monto,
        'monto',
        'El monto de inscripción debe ser mayor que cero.',
      );
    }

    final grupos = _leerGrupos();
    final index = grupos.indexWhere((g) => g.id == grupoId);
    if (index == -1) {
      throw StateError('No existe un grupo con id "$grupoId".');
    }
    grupos[index] = grupos[index].copyWith(montoInscripcionDefecto: monto);
    await _guardarGrupos(grupos);
  }

  /// Elimina un grupo y, en consecuencia, todos sus atletas asociados.
  Future<void> eliminarGrupo(String grupoId) async {
    final grupos = _leerGrupos();
    final gruposRestantes = grupos.where((g) => g.id != grupoId).toList();
    if (gruposRestantes.length == grupos.length) {
      throw StateError('No existe un grupo con id "$grupoId".');
    }

    final atletasRestantes =
        _leerAtletas().where((atleta) => atleta.grupoId != grupoId).toList();

    await _guardarGrupos(gruposRestantes);
    await _guardarAtletas(atletasRestantes);
  }

  // ---------------------------------------------------------------------------
  // CRUD de atletas
  // ---------------------------------------------------------------------------

  Future<void> crearAtleta(Atleta atleta) async {
    final atletas = _leerAtletas();
    if (atletas.any((a) => a.id == atleta.id)) {
      throw ArgumentError('Ya existe un atleta con id "${atleta.id}".');
    }
    await _guardarAtletas([...atletas, atleta]);
  }

  Future<void> editarAtleta(Atleta atleta) async {
    final atletas = _leerAtletas();
    final index = atletas.indexWhere((a) => a.id == atleta.id);
    if (index == -1) {
      throw StateError('No existe un atleta con id "${atleta.id}".');
    }
    atletas[index] = atleta;
    await _guardarAtletas(atletas);
  }

  Future<void> eliminarAtleta(String atletaId) async {
    final atletas = _leerAtletas();
    final atletasRestantes = atletas.where((a) => a.id != atletaId).toList();
    if (atletasRestantes.length == atletas.length) {
      throw StateError('No existe un atleta con id "$atletaId".');
    }
    await _guardarAtletas(atletasRestantes);
  }

  /// Actualización rápida de los montos pagados.
  /// Los campos omitidos conservan su valor anterior.
  Future<void> actualizarMontos(
    String atletaId, {
    double? montoDivisa,
    double? montoTransferencia,
  }) async {
    _validarMonto(montoDivisa, 'montoDivisa');
    _validarMonto(montoTransferencia, 'montoTransferencia');

    final atletas = _leerAtletas();
    final index = atletas.indexWhere((a) => a.id == atletaId);
    if (index == -1) {
      throw StateError('No existe un atleta con id "$atletaId".');
    }

    atletas[index] = atletas[index].copyWith(
      montoDivisa: montoDivisa,
      montoTransferencia: montoTransferencia,
    );

    await _guardarAtletas(atletas);
  }

  /// Compatibilidad con la antigua API de booleanos: marca un método como
  /// pagado abonando la mitad del total del atleta.
  Future<void> actualizarPagos(
    String atletaId, {
    bool? pagoDivisa,
    bool? pagoBs,
  }) async {
    final atletas = _leerAtletas();
    final index = atletas.indexWhere((a) => a.id == atletaId);
    if (index == -1) {
      throw StateError('No existe un atleta con id "$atletaId".');
    }
    final mitad = atletas[index].montoTotalInscripcion / 2;

    return actualizarMontos(
      atletaId,
      montoDivisa: pagoDivisa == null ? null : (pagoDivisa ? mitad : 0.0),
      montoTransferencia: pagoBs == null ? null : (pagoBs ? mitad : 0.0),
    );
  }

  Future<void> actualizarPagoDivisa(String atletaId, bool pagado) {
    return actualizarPagos(atletaId, pagoDivisa: pagado);
  }

  Future<void> actualizarPagoBs(String atletaId, bool pagado) {
    return actualizarPagos(atletaId, pagoBs: pagado);
  }

  // ---------------------------------------------------------------------------
  // Respaldo y restauración
  // ---------------------------------------------------------------------------

  /// Genera un JSON con versión, fecha y todos los grupos/atletas actuales.
  String exportarTodoJson() {
    final respaldo = <String, dynamic>{
      'app': 'Festival Voley',
      'version': _versionRespaldo,
      'fechaRespaldo': DateTime.now().toIso8601String(),
      'grupos': _leerGrupos().map((grupo) => grupo.toJson()).toList(),
      'atletas': _leerAtletas().map((atleta) => atleta.toJson()).toList(),
    };
    return jsonEncode(respaldo);
  }

  /// Valida y reemplaza todos los datos locales con los de un respaldo.
  ///
  /// Lanza [FormatException] con un mensaje claro si el texto está corrupto,
  /// incompleto, tiene ids repetidos o referencias a grupos inexistentes.
  Future<void> importarTodoJson(String rawJson) async {
    final grupos = <Grupo>[];
    final atletas = <Atleta>[];

    try {
      if (rawJson.trim().isEmpty) {
        throw const FormatException('El respaldo está vacío.');
      }

      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('La raíz del respaldo debe ser un objeto.');
      }

      final version = decoded['version'];
      if (version != _versionRespaldo) {
        throw FormatException(
          'Versión de respaldo no soportada: $version. '
          'Se esperaba la versión $_versionRespaldo.',
        );
      }

      final fecha = decoded['fechaRespaldo'];
      if (fecha is! String || fecha.isEmpty) {
        throw const FormatException(
          'Falta la fecha de respaldo ("fechaRespaldo").',
        );
      }

      final gruposRaw = decoded['grupos'];
      final atletasRaw = decoded['atletas'];
      if (gruposRaw is! List || atletasRaw is! List) {
        throw const FormatException(
          'El respaldo debe incluir las listas "grupos" y "atletas".',
        );
      }

      for (final item in gruposRaw) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('Hay un grupo con formato inválido.');
        }
        final grupo = Grupo.fromJson(item);
        if (grupo.id.isEmpty || grupo.nombre.isEmpty) {
          throw const FormatException('Hay un grupo sin id o nombre.');
        }
        if (grupos.any((g) => g.id == grupo.id)) {
          throw FormatException('El grupo "${grupo.id}" está repetido.');
        }
        grupos.add(grupo);
      }

      for (final item in atletasRaw) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('Hay un atleta con formato inválido.');
        }
        final atleta = Atleta.fromJson(item);
        if (atleta.id.isEmpty || atleta.nombre.isEmpty) {
          throw const FormatException('Hay un atleta sin id o nombre.');
        }
        if (atletas.any((a) => a.id == atleta.id)) {
          throw FormatException('El atleta "${atleta.id}" está repetido.');
        }
        atletas.add(atleta);
      }

      final idsGrupos = grupos.map((g) => g.id).toSet();
      for (final atleta in atletas) {
        if (!idsGrupos.contains(atleta.grupoId)) {
          throw FormatException(
            'El atleta "${atleta.id}" pertenece al grupo '
            '"${atleta.grupoId}", que no existe en el respaldo.',
          );
        }
      }
    } on FormatException {
      rethrow;
    } catch (e) {
      throw FormatException('El respaldo no tiene un formato válido: $e');
    }

    await _guardarGrupos(grupos);
    await _guardarAtletas(atletas);
  }

  void _validarMonto(double? monto, String nombre) {
    if (monto != null && (!monto.isFinite || monto < 0)) {
      throw ArgumentError.value(
        monto,
        nombre,
        'El monto debe ser un número mayor o igual que cero.',
      );
    }
  }
}
