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
    final service = StorageService._(prefs ?? await SharedPreferences.getInstance());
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

  /// Actualización rápida de los checkboxes de pago.
  /// Los campos omitidos conservan su valor anterior.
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

    final actual = atletas[index];
    atletas[index] = Atleta(
      id: actual.id,
      grupoId: actual.grupoId,
      nombre: actual.nombre,
      apellido: actual.apellido,
      cedula: actual.cedula,
      pagoDivisa: pagoDivisa ?? actual.pagoDivisa,
      notaDivisa: actual.notaDivisa,
      pagoBs: pagoBs ?? actual.pagoBs,
      referenciaBs: actual.referenciaBs,
    );

    await _guardarAtletas(atletas);
  }

  Future<void> actualizarPagoDivisa(String atletaId, bool pagado) {
    return actualizarPagos(atletaId, pagoDivisa: pagado);
  }

  Future<void> actualizarPagoBs(String atletaId, bool pagado) {
    return actualizarPagos(atletaId, pagoBs: pagado);
  }
}
