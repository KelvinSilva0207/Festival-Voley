import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/atleta.dart';
import '../models/grupo.dart';
import '../models/recaudacion.dart';
import '../services/storage_service.dart';
import '../services/update_service.dart';
import '../utils/monto.dart';
import '../widgets/recaudacion_resumen.dart';
import 'grupo_detail_screen.dart';

const String _solvente = 'solvente';
const String _parcial = 'parcial';
const String _pendiente = 'pendiente';

/// Texto en minúsculas y sin acentos para comparar búsquedas.
String _normalizarTexto(String valor) {
  const reemplazos = {
    'á': 'a',
    'é': 'e',
    'í': 'i',
    'ó': 'o',
    'ú': 'u',
    'ü': 'u',
    'ñ': 'n',
  };
  var resultado = valor.toLowerCase();
  reemplazos.forEach((original, reemplazo) {
    resultado = resultado.replaceAll(original, reemplazo);
  });
  return resultado;
}

String _soloDigitos(String valor) => valor.replaceAll(RegExp(r'\D'), '');

String? _validarMetaOpcional(String? valor) {
  final texto = valor?.trim() ?? '';
  if (texto.isEmpty) return null;
  final monto = parsearMonto(texto);
  if (monto == null || !monto.isFinite || monto < 0) return 'Monto inválido';
  return null;
}

double? _metaOpcional(String? valor) {
  final texto = valor?.trim() ?? '';
  if (texto.isEmpty) return null;
  return parsearMonto(texto);
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.storage});

  final StorageService? storage;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final Future<StorageService> _storageFuture;
  StorageService? _storage;
  List<Grupo> _grupos = const <Grupo>[];
  List<Atleta> _atletas = const <Atleta>[];
  final TextEditingController _busquedaController = TextEditingController();
  String _busqueda = '';
  bool _cargando = true;
  String? _error;
  bool _buscandoActualizacion = false;

  @override
  void dispose() {
    _busquedaController.dispose();
    super.dispose();
  }

  /// Atletas que coinciden por nombre, apellido, nombre completo o cédula.
  /// La cédula se compara con y sin formato, así que "34.125" y "34125"
  /// encuentran "34.125.789".
  List<Atleta> get _atletasBuscados {
    final consulta = _normalizarTexto(_busqueda.trim());
    if (consulta.isEmpty) return const <Atleta>[];

    final digitosConsulta = _soloDigitos(consulta);

    return _atletas.where((atleta) {
      final nombre = _normalizarTexto(atleta.nombre);
      final apellido = _normalizarTexto(atleta.apellido);
      final nombreCompleto = _normalizarTexto(
        '${atleta.nombre} ${atleta.apellido}',
      );
      if (nombre.contains(consulta) ||
          apellido.contains(consulta) ||
          nombreCompleto.contains(consulta)) {
        return true;
      }

      final digitosCedula = _soloDigitos(atleta.cedula);
      if (digitosConsulta.isNotEmpty) {
        return digitosCedula.contains(digitosConsulta);
      }
      return false;
    }).toList();
  }

  String _nombreGrupo(String grupoId) {
    final encontrados = _grupos.where((g) => g.id == grupoId);
    return encontrados.isEmpty ? 'Sin grupo' : encontrados.first.nombre;
  }

  void _abrirGrupoPorId(String grupoId) {
    final encontrados = _grupos.where((g) => g.id == grupoId);
    if (encontrados.isNotEmpty) {
      _abrirGrupo(encontrados.first);
    }
  }

  @override
  void initState() {
    super.initState();
    _storageFuture = widget.storage != null
        ? Future.value(widget.storage!)
        : StorageService.create();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      _storage ??= await _storageFuture;
      final grupos = await _storage!.obtenerGrupos();
      final atletas = await _storage!.obtenerAtletas();
      if (!mounted) return;
      setState(() {
        _grupos = grupos;
        _atletas = atletas;
        _error = null;
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _cargando = false;
      });
    }
  }

  int get _totalSolventes =>
      _atletas.where((a) => a.estadoPago == _solvente).length;

  int get _totalParciales =>
      _atletas.where((a) => a.estadoPago == _parcial).length;

  int get _totalPendientes =>
      _atletas.where((a) => a.estadoPago == _pendiente).length;

  int _cantidadAtletas(String grupoId) =>
      _atletas.where((a) => a.grupoId == grupoId).length;

  int _cantidadSolventes(String grupoId) => _atletas
      .where((a) => a.grupoId == grupoId && a.estadoPago == _solvente)
      .length;

  Recaudacion get _recaudacionGeneral =>
      Recaudacion.general(_grupos, _atletas);

  Recaudacion _recaudacionGrupo(Grupo grupo) => Recaudacion.deGrupo(
    grupo,
    _atletas.where((a) => a.grupoId == grupo.id),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Festival Voley'),
        actions: [
          IconButton(
            icon: const Icon(Icons.backup_outlined),
            tooltip: 'Respaldo y restauración',
            onPressed: _abrirRespaldo,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar',
            onPressed: _cargar,
          ),
          PopupMenuButton<String>(
            tooltip: 'Más opciones',
            onSelected: (valor) {
              if (valor == 'actualizacion') _buscarActualizacion();
            },
            itemBuilder: (_) => [
              PopupMenuItem<String>(
                value: 'actualizacion',
                child: Row(
                  children: [
                    _buscandoActualizacion
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.system_update),
                    const SizedBox(width: 12),
                    const Text('Buscar actualización'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _crearGrupo,
        tooltip: 'Nuevo grupo',
        child: const Icon(Icons.add, size: 32),
      ),
      body: SafeArea(
        child: _cargando
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? _construirError(theme)
                : RefreshIndicator(
                    onRefresh: _cargar,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                      children: [
                        if (_busqueda.trim().isEmpty) ...[
                          _ResumenGeneral(
                            total: _atletas.length,
                            solventes: _totalSolventes,
                            parciales: _totalParciales,
                            pendientes: _totalPendientes,
                            recaudacion: _recaudacionGeneral,
                          ),
                          const SizedBox(height: 16),
                        ],
                        _construirBuscador(theme),
                        const SizedBox(height: 16),
                        if (_busqueda.trim().isNotEmpty)
                          ..._construirResultadosBusqueda(theme)
                        else ...[
                          Row(
                            children: [
                              const Icon(
                                Icons.groups_outlined,
                                color: Color(0xFF2ECC71),
                                size: 28,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Grupos',
                                style: theme.textTheme.headlineMedium,
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF12352A),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 200),
                                  child: Text(
                                    '${_grupos.length}',
                                    key: ValueKey<int>(_grupos.length),
                                    style: const TextStyle(
                                      color: Color(0xFF2ECC71),
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (_grupos.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 48),
                              child: Center(
                                child: Text(
                                  'Todavía no hay grupos.\nUsa el botón + para crear uno.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 20),
                                ),
                              ),
                            )
                          else
                            ..._grupos.map(
                              (grupo) => _GrupoCard(
                                grupo: grupo,
                                cantidadAtletas: _cantidadAtletas(grupo.id),
                                cantidadSolventes: _cantidadSolventes(grupo.id),
                                recaudacion: _recaudacionGrupo(grupo),
                                onAbrir: () => _abrirGrupo(grupo),
                                onEditar: () => _editarGrupo(grupo),
                                onDuplicar: () => _duplicarGrupo(grupo),
                                onEliminar: () => _eliminarGrupo(grupo),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
      ),
    );
  }

  Widget _construirBuscador(ThemeData theme) {
    return TextField(
      controller: _busquedaController,
      textInputAction: TextInputAction.search,
      onChanged: (valor) => setState(() => _busqueda = valor),
      decoration: InputDecoration(
        hintText: 'Buscar atleta por nombre, apellido o cédula...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _busqueda.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'Limpiar búsqueda',
                onPressed: () {
                  _busquedaController.clear();
                  setState(() => _busqueda = '');
                },
              ),
      ),
    );
  }

  List<Widget> _construirResultadosBusqueda(ThemeData theme) {
    final resultados = _atletasBuscados;

    if (resultados.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 48),
          child: Center(
            child: Text(
              'No se encontraron atletas para "${_busqueda.trim()}".',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
          ),
        ),
      ];
    }

    return [
      Text(
        '${resultados.length} atleta(s) encontrado(s)',
        style: theme.textTheme.bodyMedium,
      ),
      const SizedBox(height: 8),
      ...resultados.map((atleta) {
        final inicial = atleta.nombre.isEmpty
            ? '?'
            : atleta.nombre[0].toUpperCase();
        final estado = atleta.estadoPago;
        final colorEstado = _colorEstadoBusqueda(estado);

        return Card(
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            onTap: () => _abrirGrupoPorId(atleta.grupoId),
            contentPadding: const EdgeInsets.fromLTRB(16, 8, 12, 12),
            leading: CircleAvatar(
              backgroundColor: const Color(0xFF12352A),
              child: Text(
                inicial,
                style: const TextStyle(
                  color: Color(0xFF2ECC71),
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            title: Text(
              '${atleta.nombre} ${atleta.apellido}',
              style: theme.textTheme.titleLarge,
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    atleta.cedulaFormateada.isEmpty
                        ? 'Sin cédula'
                        : 'CI ${atleta.cedulaFormateada}',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _EtiquetaBusqueda(
                        etiqueta: _nombreGrupo(atleta.grupoId),
                        color: const Color(0xFFD4AF37),
                        icono: Icons.group_outlined,
                      ),
                      _EtiquetaBusqueda(
                        etiqueta: _etiquetaEstadoBusqueda(estado),
                        color: colorEstado,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            trailing: const Icon(Icons.chevron_right),
          ),
        );
      }),
    ];
  }

  Widget _construirError(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off, size: 56, color: theme.colorScheme.secondary),
            const SizedBox(height: 16),
            Text(
              'No se pudo cargar la información',
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              _error ?? '',
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _cargar,
              child: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }

  void _mostrarMensaje(String texto) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(texto)));
  }

  Future<void> _buscarActualizacion() async {
    if (_buscandoActualizacion) return;
    setState(() => _buscandoActualizacion = true);

    try {
      final info = await UpdateService().buscarUltimaVersion();
      final paquete = await PackageInfo.fromPlatform();
      if (!mounted) return;

      if (info == null) {
        _mostrarMensaje('Todavía no hay versiones publicadas en GitHub.');
        return;
      }

      if (!UpdateService.esMasNueva(info.version, paquete.version)) {
        _mostrarMensaje('Ya tienes la última versión (${paquete.version}).');
        return;
      }

      final descargar = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Versión ${info.version} disponible'),
          content: SingleChildScrollView(
            child: Text(
              info.notas.trim().isEmpty
                  ? 'Hay una nueva versión de Festival Voley.'
                  : info.notas.trim(),
              style: const TextStyle(fontSize: 16),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Ahora no'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).pop(true),
              icon: const Icon(Icons.download),
              label: const Text('Descargar APK'),
            ),
          ],
        ),
      );
      if (descargar != true) return;

      final abierto = await launchUrl(
        Uri.parse(info.urlDescarga),
        mode: LaunchMode.externalApplication,
      );
      if (!abierto && mounted) {
        _mostrarMensaje('No se pudo abrir el navegador.');
      }
    } catch (e) {
      if (mounted) {
        _mostrarMensaje('No se pudo buscar actualizaciones: $e');
      }
    } finally {
      if (mounted) setState(() => _buscandoActualizacion = false);
    }
  }

  Future<void> _ejecutar(
    Future<void> Function() accion, {
    String? mensaje,
  }) async {
    try {
      await accion();
      await _cargar();
      if (mensaje != null && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(mensaje)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo completar la acción: $e')),
        );
      }
    }
  }

  String _nuevoIdGrupo() {
    final base = 'grupo-${DateTime.now().microsecondsSinceEpoch}';
    var id = base;
    var intento = 1;
    while (_grupos.any((g) => g.id == id)) {
      id = '$base-$intento';
      intento++;
    }
    return id;
  }

  Future<_GrupoDialogResult?> _pedirDatosGrupo({Grupo? grupo}) {
    return showDialog<_GrupoDialogResult>(
      context: context,
      builder: (_) => _GrupoDialog(grupo: grupo),
    );
  }

  Future<void> _crearGrupo() async {
    final datos = await _pedirDatosGrupo();
    if (datos == null || !mounted) return;
    await _ejecutar(
      () => _storage!.crearGrupo(
        Grupo(
          id: _nuevoIdGrupo(),
          nombre: datos.nombre,
          metaDivisa: datos.metaDivisa,
          metaBs: datos.metaBs,
          pagosActivos: datos.pagosActivos,
          permiteDivisa: datos.permiteDivisa,
          permiteBs: datos.permiteBs,
          transporteActivo: datos.transporteActivo,
          asistenciaActiva: datos.asistenciaActiva,
          notasActivas: datos.notasActivas,
        ),
      ),
      mensaje: 'Grupo creado',
    );
  }

  Future<void> _editarGrupo(Grupo grupo) async {
    final datos = await _pedirDatosGrupo(grupo: grupo);
    if (datos == null || !mounted) return;
    if (datos.nombre == grupo.nombre &&
        datos.metaDivisa == grupo.metaDivisa &&
        datos.metaBs == grupo.metaBs &&
        datos.pagosActivos == grupo.pagosActivos &&
        datos.permiteDivisa == grupo.permiteDivisa &&
        datos.permiteBs == grupo.permiteBs &&
        datos.transporteActivo == grupo.transporteActivo &&
        datos.asistenciaActiva == grupo.asistenciaActiva &&
        datos.notasActivas == grupo.notasActivas) {
      return;
    }
    await _ejecutar(
      () => _storage!.editarGrupo(
        grupo.copyWith(
          nombre: datos.nombre,
          metaDivisa: datos.metaDivisa,
          metaBs: datos.metaBs,
          pagosActivos: datos.pagosActivos,
          permiteDivisa: datos.permiteDivisa,
          permiteBs: datos.permiteBs,
          transporteActivo: datos.transporteActivo,
          asistenciaActiva: datos.asistenciaActiva,
          notasActivas: datos.notasActivas,
        ),
      ),
      mensaje: 'Grupo actualizado',
    );
  }

  Future<String?> _pedirNombreGrupo({
    required String titulo,
    required String etiquetaBoton,
    String? nombreInicial,
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) => _NombreGrupoDialog(
        titulo: titulo,
        etiquetaBoton: etiquetaBoton,
        nombreInicial: nombreInicial,
      ),
    );
  }

  Future<void> _duplicarGrupo(Grupo grupo) async {
    final nombre = await _pedirNombreGrupo(
      titulo: 'Duplicar grupo',
      etiquetaBoton: 'Duplicar',
      nombreInicial: '${grupo.nombre} (copia)',
    );
    if (nombre == null || !mounted) return;

    await _ejecutar(
      () => _storage!.duplicarGrupo(grupo.id, nombre),
      mensaje: 'Grupo duplicado con pagos y asistencia pendientes',
    );
  }

  Future<bool> _confirmarEliminacion(Grupo grupo) async {
    final resultado = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar grupo'),
        content: Text(
          '¿Eliminar "${grupo.nombre}"? También se eliminarán sus atletas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFC94242),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    return resultado ?? false;
  }

  Future<void> _eliminarGrupo(Grupo grupo) async {
    if (!await _confirmarEliminacion(grupo)) return;
    await _ejecutar(
      () => _storage!.eliminarGrupo(grupo.id),
      mensaje: 'Grupo eliminado',
    );
  }

  Future<void> _abrirRespaldo() async {
    final accion = await showDialog<String>(
      context: context,
      builder: (_) => const _RespaldoDialog(),
    );
    if (!mounted || accion == null) return;
    if (accion == 'copiar') {
      await _copiarRespaldo();
    } else if (accion == 'exportar') {
      await _exportarArchivoJson();
    } else if (accion == 'importar') {
      await _importarArchivoJson();
    } else if (accion == 'restaurar') {
      await _restaurarRespaldo();
    }
  }

  Future<void> _copiarRespaldo() async {
    final storage = _storage ?? await _storageFuture;
    if (!mounted) return;
    try {
      final json = storage.exportarTodoJson();
      await Clipboard.setData(ClipboardData(text: json));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Respaldo copiado. Guárdalo en WhatsApp, Notas o Drive.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo copiar el respaldo: $e')),
      );
    }
  }

  Future<void> _exportarArchivoJson() async {
    final storage = _storage ?? await _storageFuture;
    if (!mounted) return;

    try {
      final ahora = DateTime.now();
      final fecha = '${ahora.year.toString().padLeft(4, '0')}'
          '${ahora.month.toString().padLeft(2, '0')}'
          '${ahora.day.toString().padLeft(2, '0')}';
      final nombre = 'respaldo_grupos_$fecha.json';

      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              utf8.encode(storage.exportarTodoJson()),
              name: nombre,
              mimeType: 'application/json',
            ),
          ],
          fileNameOverrides: [nombre],
          subject: 'Respaldo Festival Voley',
          text: 'Respaldo de grupos y atletas del Festival Voley.',
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _mostrarMensaje('No se pudo exportar el respaldo: $e');
    }
  }

  Future<void> _importarArchivoJson() async {
    try {
      final archivo = await FilePicker.pickFile(
        dialogTitle: 'Importar respaldo',
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (archivo == null || !mounted) return;

      final contenido = utf8.decode(await archivo.readAsBytes());

      final storage = _storage ?? await _storageFuture;
      try {
        storage.validarTodoJson(contenido);
      } catch (e) {
        if (mounted) _mostrarMensaje('Archivo inválido: $e');
        return;
      }
      if (!mounted) return;

      final confirmado = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Importar respaldo'),
          content: Text(
            'El archivo "${archivo.name}" es válido y reemplazará todos los '
            'grupos y atletas actuales. ¿Deseas continuar?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFC94242),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Importar'),
            ),
          ],
        ),
      );
      if (confirmado != true || !mounted) return;

      await _ejecutar(
        () => storage.importarTodoJson(contenido),
        mensaje: 'Respaldo importado',
      );
    } catch (e) {
      if (!mounted) return;
      _mostrarMensaje('No se pudo importar el respaldo: $e');
    }
  }

  Future<void> _restaurarRespaldo() async {
    final raw = await showDialog<String>(
      context: context,
      builder: (_) => const _RestaurarDialog(),
    );
    if (!mounted || raw == null) return;

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Sobrescribir datos'),
        content: const Text(
          'Esto reemplazará todos los grupos y atletas actuales con los '
          'del respaldo. ¿Deseas continuar?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFC94242),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Restaurar'),
          ),
        ],
      ),
    );
    if (confirmado != true || !mounted) return;

    await _ejecutar(
      () async {
        final storage = _storage ?? await _storageFuture;
        await storage.importarTodoJson(raw);
      },
      mensaje: 'Respaldo restaurado',
    );
  }

  Future<void> _abrirGrupo(Grupo grupo) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GrupoDetailScreen(
          grupoId: grupo.id,
          nombreGrupo: grupo.nombre,
          storage: _storage,
        ),
      ),
    );
    if (mounted) await _cargar();
  }
}

class _GrupoDialogResult {
  const _GrupoDialogResult({
    required this.nombre,
    this.metaDivisa,
    this.metaBs,
    required this.pagosActivos,
    required this.permiteDivisa,
    required this.permiteBs,
    required this.transporteActivo,
    required this.asistenciaActiva,
    required this.notasActivas,
  });

  final String nombre;
  final double? metaDivisa;
  final double? metaBs;
  final bool pagosActivos;
  final bool permiteDivisa;
  final bool permiteBs;
  final bool transporteActivo;
  final bool asistenciaActiva;
  final bool notasActivas;
}

class _GrupoDialog extends StatefulWidget {
  const _GrupoDialog({this.grupo});

  final Grupo? grupo;

  @override
  State<_GrupoDialog> createState() => _GrupoDialogState();
}

class _GrupoDialogState extends State<_GrupoDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombre;
  late final TextEditingController _metaDivisa;
  late final TextEditingController _metaBs;
  late bool _pagosActivos;
  late bool _permiteDivisa;
  late bool _permiteBs;
  late bool _transporteActivo;
  late bool _asistenciaActiva;
  late bool _notasActivas;

  @override
  void initState() {
    super.initState();
    final g = widget.grupo;
    _nombre = TextEditingController(text: g?.nombre ?? '');
    _metaDivisa = TextEditingController(text: _textoMeta(g?.metaDivisa));
    _metaBs = TextEditingController(text: _textoMeta(g?.metaBs));
    _pagosActivos = g?.pagosActivos ?? true;
    _permiteDivisa = g?.permiteDivisa ?? true;
    _permiteBs = g?.permiteBs ?? true;
    _transporteActivo = g?.transporteActivo ?? false;
    _asistenciaActiva = g?.asistenciaActiva ?? true;
    _notasActivas = g?.notasActivas ?? true;
  }

  @override
  void dispose() {
    _nombre.dispose();
    _metaDivisa.dispose();
    _metaBs.dispose();
    super.dispose();
  }

  static String _textoMeta(double? meta) =>
      meta == null || meta == 0 ? '' : formatearMonto(meta);

  void _confirmar() {
    if (!_formKey.currentState!.validate()) return;
    final permiteDivisa = _pagosActivos ? _permiteDivisa : true;
    final permiteBs = _pagosActivos ? _permiteBs : true;
    if (_pagosActivos && !permiteDivisa && !permiteBs) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Elige al menos una moneda.')),
      );
      return;
    }
    Navigator.of(context).pop(
      _GrupoDialogResult(
        nombre: _nombre.text.trim(),
        metaDivisa: _metaOpcional(_metaDivisa.text),
        metaBs: _metaOpcional(_metaBs.text),
        pagosActivos: _pagosActivos,
        permiteDivisa: permiteDivisa,
        permiteBs: permiteBs,
        transporteActivo: _transporteActivo,
        asistenciaActiva: _asistenciaActiva,
        notasActivas: _notasActivas,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final esNuevo = widget.grupo == null;

    return AlertDialog(
      title: Text(esNuevo ? 'Nuevo grupo' : 'Editar grupo'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _nombre,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                validator: (valor) => valor == null || valor.trim().isEmpty
                    ? 'Escribe un nombre'
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Nombre del grupo',
                  hintText: 'Ej. Grupo 4',
                ),
                onFieldSubmitted: (_) => _confirmar(),
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Pagos'),
                subtitle: const Text('Activar cobros y recaudación'),
                value: _pagosActivos,
                onChanged: (v) => setState(() => _pagosActivos = v),
              ),
              if (_pagosActivos) ...[
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('Permitir Divisa (\$)'),
                  value: _permiteDivisa,
                  onChanged: (v) => setState(() => _permiteDivisa = v ?? false),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('Permitir Bolívares (Bs)'),
                  value: _permiteBs,
                  onChanged: (v) => setState(() => _permiteBs = v ?? false),
                ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Transporte / Pasaje'),
                subtitle: const Text('Control de transporte o pasaje'),
                value: _transporteActivo,
                onChanged: (v) => setState(() => _transporteActivo = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Asistencia'),
                subtitle: const Text('Pase de lista / abordaje'),
                value: _asistenciaActiva,
                onChanged: (v) => setState(() => _asistenciaActiva = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Notas'),
                subtitle: const Text('Notas por atleta'),
                value: _notasActivas,
                onChanged: (v) => setState(() => _notasActivas = v),
              ),
              const SizedBox(height: 8),
              const Text(
                'Meta de recaudación (opcional).',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _metaDivisa,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [MontoFormatter()],
                validator: _validarMetaOpcional,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Meta en \$ (opcional)',
                  hintText: '0,00',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _metaBs,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [MontoFormatter()],
                validator: _validarMetaOpcional,
                decoration: const InputDecoration(
                  labelText: 'Meta en Bs (opcional)',
                  hintText: '0,00',
                ),
                onFieldSubmitted: (_) => _confirmar(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _confirmar,
          child: Text(esNuevo ? 'Crear' : 'Guardar'),
        ),
      ],
    );
  }
}

class _NombreGrupoDialog extends StatefulWidget {
  const _NombreGrupoDialog({
    required this.titulo,
    required this.etiquetaBoton,
    this.nombreInicial,
  });

  final String titulo;
  final String etiquetaBoton;
  final String? nombreInicial;

  @override
  State<_NombreGrupoDialog> createState() => _NombreGrupoDialogState();
}

class _NombreGrupoDialogState extends State<_NombreGrupoDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombre;

  @override
  void initState() {
    super.initState();
    _nombre = TextEditingController(text: widget.nombreInicial ?? '');
  }

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  void _confirmar() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(_nombre.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.titulo),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _nombre,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          validator: (valor) => valor == null || valor.trim().isEmpty
              ? 'Escribe un nombre'
              : null,
          decoration: const InputDecoration(
            labelText: 'Nombre del nuevo grupo',
            hintText: 'Ej. Grupo 4',
          ),
          onFieldSubmitted: (_) => _confirmar(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _confirmar,
          child: Text(widget.etiquetaBoton),
        ),
      ],
    );
  }
}

class _RespaldoDialog extends StatelessWidget {
  const _RespaldoDialog();

  @override
  Widget build(BuildContext context) {
    return SimpleDialog(
      title: const Text('Respaldo de datos'),
      children: [
        SimpleDialogOption(
          onPressed: () => Navigator.of(context).pop('copiar'),
          child: const Row(
            children: [
              Icon(Icons.copy_all_outlined, size: 26),
              SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Copiar respaldo JSON',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Guárdalo en WhatsApp, Notas o Drive.',
                      style: TextStyle(fontSize: 14),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SimpleDialogOption(
          onPressed: () => Navigator.of(context).pop('exportar'),
          child: const Row(
            children: [
              Icon(Icons.share_outlined, size: 26),
              SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Exportar archivo .json',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Comparte respaldo_grupos_YYYYMMDD.json.',
                      style: TextStyle(fontSize: 14),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SimpleDialogOption(
          onPressed: () => Navigator.of(context).pop('importar'),
          child: const Row(
            children: [
              Icon(Icons.file_open_outlined, size: 26),
              SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Importar archivo .json',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Selecciona un respaldo guardado y valídalo.',
                      style: TextStyle(fontSize: 14),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SimpleDialogOption(
          onPressed: () => Navigator.of(context).pop('restaurar'),
          child: const Row(
            children: [
              Icon(Icons.restore, size: 26),
              SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Restaurar desde JSON',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Pega aquí un respaldo copiado antes.',
                      style: TextStyle(fontSize: 14),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RestaurarDialog extends StatefulWidget {
  const _RestaurarDialog();

  @override
  State<_RestaurarDialog> createState() => _RestaurarDialogState();
}

class _RestaurarDialogState extends State<_RestaurarDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tieneTexto = _controller.text.trim().isNotEmpty;

    return AlertDialog(
      title: const Text('Restaurar desde JSON'),
      content: SizedBox(
        width: double.maxFinite,
        child: TextField(
          controller: _controller,
          maxLines: 8,
          keyboardType: TextInputType.multiline,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Pega aquí el JSON del respaldo',
            hintText: '{"version":1,"grupos":[...],"atletas":[...]}',
            alignLabelWithHint: true,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: tieneTexto
              ? () => Navigator.of(context).pop(_controller.text.trim())
              : null,
          child: const Text('Continuar'),
        ),
      ],
    );
  }
}

Color _colorEstadoBusqueda(String estado) {
  switch (estado) {
    case _solvente:
      return const Color(0xFF2ECC71);
    case _parcial:
      return const Color(0xFFFFB300);
    default:
      return const Color(0xFFE57373);
  }
}

String _etiquetaEstadoBusqueda(String estado) {
  switch (estado) {
    case _solvente:
      return 'Solvente';
    case _parcial:
      return 'Parcial';
    default:
      return 'Pendiente';
  }
}

class _EtiquetaBusqueda extends StatelessWidget {
  const _EtiquetaBusqueda({
    required this.etiqueta,
    required this.color,
    this.icono,
  });

  final String etiqueta;
  final Color color;
  final IconData? icono;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icono != null) ...[
            Icon(icono, size: 14, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            etiqueta,
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ResumenGeneral extends StatelessWidget {
  const _ResumenGeneral({
    required this.total,
    required this.solventes,
    required this.parciales,
    required this.pendientes,
    required this.recaudacion,
  });

  final int total;
  final int solventes;
  final int parciales;
  final int pendientes;
  final Recaudacion recaudacion;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFF2E5E48)),
        gradient: const LinearGradient(
          colors: [Color(0xFF12352A), Color(0xFF1A1A1A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.assessment, color: Color(0xFFD4AF37), size: 28),
              const SizedBox(width: 12),
              Text('Resumen general', style: theme.textTheme.titleLarge),
            ],
          ),
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 2.1,
            children: [
              _Metrica(
                titulo: 'Inscritos',
                valor: total,
                color: const Color(0xFF2ECC71),
                icono: Icons.people,
              ),
              _Metrica(
                titulo: 'Solventes',
                valor: solventes,
                color: const Color(0xFF2ECC71),
                icono: Icons.check_circle,
              ),
              _Metrica(
                titulo: 'Parciales',
                valor: parciales,
                color: const Color(0xFFD4AF37),
                icono: Icons.hourglass_top,
              ),
              _Metrica(
                titulo: 'Pendientes',
                valor: pendientes,
                color: const Color(0xFFFF8A65),
                icono: Icons.pending_actions,
              ),
            ],
          ),
          const SizedBox(height: 12),
          RecaudacionResumen(recaudacion: recaudacion),
        ],
      ),
    );
  }
}

class _Metrica extends StatelessWidget {
  const _Metrica({
    required this.titulo,
    required this.valor,
    required this.color,
    required this.icono,
  });

  final String titulo;
  final int valor;
  final Color color;
  final IconData icono;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF202020),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icono, color: color, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$valor',
                  style: TextStyle(
                    color: color,
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    titulo,
                    maxLines: 1,
                    style: const TextStyle(
                      color: Color(0xFFD9D9D9),
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GrupoCard extends StatelessWidget {
  const _GrupoCard({
    required this.grupo,
    required this.cantidadAtletas,
    required this.cantidadSolventes,
    required this.recaudacion,
    required this.onAbrir,
    required this.onEditar,
    required this.onDuplicar,
    required this.onEliminar,
  });

  final Grupo grupo;
  final int cantidadAtletas;
  final int cantidadSolventes;
  final Recaudacion recaudacion;
  final VoidCallback onAbrir;
  final VoidCallback onEditar;
  final VoidCallback onDuplicar;
  final VoidCallback onEliminar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progreso = cantidadAtletas == 0
        ? 0.0
        : cantidadSolventes / cantidadAtletas;
    final inicial = grupo.nombre.isEmpty ? '?' : grupo.nombre[0].toUpperCase();

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            onTap: onAbrir,
            contentPadding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            leading: CircleAvatar(
              backgroundColor: const Color(0xFF12352A),
              child: Text(
                inicial,
                style: const TextStyle(
                  color: Color(0xFF2ECC71),
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            title: Text(grupo.nombre, style: theme.textTheme.titleLarge),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                grupo.pagosActivos
                    ? '$cantidadAtletas atletas  •  $cantidadSolventes solventes'
                    : '$cantidadAtletas atletas',
                style: theme.textTheme.bodyMedium,
              ),
            ),
            trailing: PopupMenuButton<String>(
              tooltip: 'Opciones del grupo',
              onSelected: (value) {
                if (value == 'editar') onEditar();
                if (value == 'duplicar') onDuplicar();
                if (value == 'eliminar') onEliminar();
              },
              itemBuilder: (context) => const [
                PopupMenuItem<String>(
                  value: 'editar',
                  child: Row(
                    children: [
                      Icon(Icons.edit, size: 22),
                      SizedBox(width: 12),
                      Text('Editar'),
                    ],
                  ),
                ),
                PopupMenuItem<String>(
                  value: 'duplicar',
                  child: Row(
                    children: [
                      Icon(Icons.copy_all_outlined, size: 22),
                      SizedBox(width: 12),
                      Text('Duplicar grupo'),
                    ],
                  ),
                ),
                PopupMenuItem<String>(
                  value: 'eliminar',
                  child: Row(
                    children: [
                      Icon(
                        Icons.delete_outline,
                        size: 22,
                        color: Color(0xFFFF8A65),
                      ),
                      SizedBox(width: 12),
                      Text('Eliminar'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (grupo.pagosActivos)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Progreso de pago', style: theme.textTheme.bodyMedium),
                      Text(
                        '${(progreso * 100).round()}%',
                        style: const TextStyle(
                          color: Color(0xFF2ECC71),
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: progreso,
                      minHeight: 12,
                    ),
                  ),
                ],
              ),
            ),
          if (grupo.pagosActivos)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: RecaudacionResumen(
                recaudacion: recaudacion,
                mostrarDivisa: grupo.permiteDivisa,
                mostrarBs: grupo.permiteBs,
              ),
            ),
        ],
      ),
    );
  }
}
