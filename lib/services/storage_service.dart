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

  /// Clona un grupo y sus atletas con pagos y asistencia reiniciados.
  Future<void> duplicarGrupo(String grupoId, String nuevoNombre) async {
    final nombre = nuevoNombre.trim();
    if (nombre.isEmpty) {
      throw ArgumentError.value(nuevoNombre, 'nuevoNombre', 'No puede estar vacío.');
    }

    final grupos = _leerGrupos();
    final grupoOriginal = grupos.where((g) => g.id == grupoId).firstOrNull;
    if (grupoOriginal == null) {
      throw StateError('No existe un grupo con id "$grupoId".');
    }

    final atletas = _leerAtletas();
    final idsOcupados = <String>{
      ...grupos.map((g) => g.id),
      ...atletas.map((a) => a.id),
    };

    final nuevoGrupoId = _idUnico('grupo', idsOcupados);
    idsOcupados.add(nuevoGrupoId);
    final grupoCopia = Grupo(
      id: nuevoGrupoId,
      nombre: nombre,
      metaDivisa: grupoOriginal.metaDivisa,
      metaBs: grupoOriginal.metaBs,
      pagosActivos: grupoOriginal.pagosActivos,
      permiteDivisa: grupoOriginal.permiteDivisa,
      permiteBs: grupoOriginal.permiteBs,
      transporteActivo: grupoOriginal.transporteActivo,
      asistenciaActiva: grupoOriginal.asistenciaActiva,
      notasActivas: grupoOriginal.notasActivas,
    );

    final atletasCopia = atletas
        .where((atleta) => atleta.grupoId == grupoId)
        .map((atleta) {
          final id = _idUnico('atleta', idsOcupados);
          idsOcupados.add(id);
          return Atleta(
            id: id,
            grupoId: nuevoGrupoId,
            nombre: atleta.nombre,
            apellido: atleta.apellido,
            cedula: atleta.cedula,
            montoDivisa: atleta.montoDivisa,
            montoBs: atleta.montoBs,
            pagoDivisa: false,
            pagoBs: false,
            notaDivisa: atleta.notaDivisa,
            referenciaBs: atleta.referenciaBs,
            nota: atleta.nota,
            asistio: false,
            metaDivisa: atleta.metaDivisa,
            metaBs: atleta.metaBs,
          );
        })
        .toList();

    await _guardarGrupos([...grupos, grupoCopia]);
    await _guardarAtletas([...atletas, ...atletasCopia]);
  }

  static String _idUnico(String prefijo, Set<String> ocupados) {
    var id = '$prefijo-${DateTime.now().microsecondsSinceEpoch}';
    var intento = 1;
    while (ocupados.contains(id)) {
      id = '$prefijo-${DateTime.now().microsecondsSinceEpoch}-$intento';
      intento++;
    }
    return id;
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

  /// Cambia los montos asignados a cada tramo. Los campos omitidos conservan
  /// su valor anterior.
  Future<void> actualizarMontos(
    String atletaId, {
    double? montoDivisa,
    double? montoBs,
  }) async {
    _validarMonto(montoDivisa, 'montoDivisa');
    _validarMonto(montoBs, 'montoBs');

    await _actualizarAtleta(
      atletaId,
      (atleta) => atleta.copyWith(
        montoDivisa: montoDivisa,
        montoBs: montoBs,
      ),
    );
  }

  Future<void> actualizarPagoDivisa(String atletaId, bool pagado) async {
    await _actualizarAtleta(
      atletaId,
      (atleta) => atleta.copyWith(pagoDivisa: pagado),
    );
  }

  Future<void> actualizarPagoBs(String atletaId, bool pagado) async {
    await _actualizarAtleta(
      atletaId,
      (atleta) => atleta.copyWith(pagoBs: pagado),
    );
  }

  Future<void> actualizarAbonoDivisa(String atletaId, double abono) async {
    _validarMonto(abono, 'abonoDivisa');
    await _actualizarAtleta(
      atletaId,
      (atleta) => atleta.copyWith(abonoDivisa: abono),
    );
  }

  Future<void> actualizarAbonoBs(String atletaId, double abono) async {
    _validarMonto(abono, 'abonoBs');
    await _actualizarAtleta(
      atletaId,
      (atleta) => atleta.copyWith(abonoBs: abono),
    );
  }

  /// Marca en un solo paso los tramos que tienen monto asignado.
  Future<void> marcarTodoPagado(String atletaId) async {
    await _actualizarAtleta(atletaId, (atleta) {
      return atleta.copyWith(
        abonoDivisa: atleta.montoDivisa > 0 ? atleta.montoDivisa : atleta.abonoDivisa,
        abonoBs: atleta.montoBs > 0 ? atleta.montoBs : atleta.abonoBs,
      );
    });
  }

  Future<void> actualizarAsistencia(String atletaId, bool asistio) async {
    await _actualizarAtleta(
      atletaId,
      (atleta) => atleta.copyWith(asistio: asistio),
    );
  }

  /// Deja toda la asistencia del grupo en pendiente.
  Future<void> reiniciarAsistenciaGrupo(String grupoId) async {
    final atletas = _leerAtletas();
    for (var i = 0; i < atletas.length; i++) {
      final atleta = atletas[i];
      if (atleta.grupoId == grupoId && atleta.asistio) {
        atletas[i] = atleta.copyWith(asistio: false);
      }
    }
    await _guardarAtletas(atletas);
  }

  /// Reinicia pagos (abonos) del grupo.
  Future<void> reiniciarPagosGrupo(String grupoId) async {
    final atletas = _leerAtletas();
    for (var i = 0; i < atletas.length; i++) {
      final a = atletas[i];
      if (a.grupoId == grupoId && (a.abonoDivisa != 0 || a.abonoBs != 0)) {
        atletas[i] = a.copyWith(abonoDivisa: 0.0, abonoBs: 0.0);
      }
    }
    await _guardarAtletas(atletas);
  }

  Future<void> actualizarAsistenciaLote(List<String> ids, bool asistio) async {
    final set = ids.toSet();
    final atletas = _leerAtletas();
    for (var i = 0; i < atletas.length; i++) {
      if (set.contains(atletas[i].id)) {
        atletas[i] = atletas[i].copyWith(asistio: asistio);
      }
    }
    await _guardarAtletas(atletas);
  }

  Future<void> aplicarNotaLote(List<String> ids, String? nota) async {
    final set = ids.toSet();
    final atletas = _leerAtletas();
    for (var i = 0; i < atletas.length; i++) {
      if (set.contains(atletas[i].id)) {
        atletas[i] = atletas[i].copyWith(nota: nota);
      }
    }
    await _guardarAtletas(atletas);
  }

  Future<void> marcarPagadoLote(List<String> ids) async {
    final set = ids.toSet();
    final atletas = _leerAtletas();
    for (var i = 0; i < atletas.length; i++) {
      final a = atletas[i];
      if (set.contains(a.id)) {
        atletas[i] = a.copyWith(
          abonoDivisa: a.montoDivisa > 0 ? a.montoDivisa : a.abonoDivisa,
          abonoBs: a.montoBs > 0 ? a.montoBs : a.abonoBs,
        );
      }
    }
    await _guardarAtletas(atletas);
  }

  Future<void> _actualizarAtleta(
    String atletaId,
    Atleta Function(Atleta actual) cambio,
  ) async {
    final atletas = _leerAtletas();
    final index = atletas.indexWhere((a) => a.id == atletaId);
    if (index == -1) {
      throw StateError('No existe un atleta con id "$atletaId".');
    }
    atletas[index] = cambio(atletas[index]);
    await _guardarAtletas(atletas);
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

  /// Valida un respaldo y devuelve los datos que se importarían.
  ///
  /// Lanza [FormatException] con un mensaje claro si el texto está corrupto,
  /// incompleto, tiene ids repetidos o referencias a grupos inexistentes.
  ({List<Grupo> grupos, List<Atleta> atletas}) validarTodoJson(
    String rawJson,
  ) {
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

    return (grupos: grupos, atletas: atletas);
  }

  /// Valida y reemplaza todos los datos locales con los de un respaldo.
  Future<void> importarTodoJson(String rawJson) async {
    final datos = validarTodoJson(rawJson);
    await _guardarGrupos(datos.grupos);
    await _guardarAtletas(datos.atletas);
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
