import 'package:flutter/material.dart';

import '../models/atleta.dart';
import '../models/grupo.dart';
import '../services/storage_service.dart';
import 'grupo_detail_screen.dart';

const String _solvente = 'solvente';
const String _parcial = 'parcial';
const String _pendiente = 'pendiente';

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
  bool _cargando = true;
  String? _error;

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Festival Voley'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar',
            onPressed: _cargar,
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
                        _ResumenGeneral(
                          total: _atletas.length,
                          solventes: _totalSolventes,
                          parciales: _totalParciales,
                          pendientes: _totalPendientes,
                        ),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            Text('Grupos', style: theme.textTheme.headlineMedium),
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
                              child: Text(
                                '${_grupos.length}',
                                style: const TextStyle(
                                  color: Color(0xFF2ECC71),
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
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
                              onAbrir: () => _abrirGrupo(grupo),
                              onRenombrar: () => _renombrarGrupo(grupo),
                              onEliminar: () => _eliminarGrupo(grupo),
                            ),
                          ),
                      ],
                    ),
                  ),
      ),
    );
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

  Future<String?> _pedirNombre({Grupo? grupo}) {
    return showDialog<String>(
      context: context,
      builder: (_) => _NombreDialog(grupo: grupo),
    );
  }

  Future<void> _crearGrupo() async {
    final nombre = await _pedirNombre();
    if (nombre == null) return;
    await _ejecutar(
      () => _storage!.crearGrupo(
        Grupo(id: _nuevoIdGrupo(), nombre: nombre),
      ),
      mensaje: 'Grupo creado',
    );
  }

  Future<void> _renombrarGrupo(Grupo grupo) async {
    final nombre = await _pedirNombre(grupo: grupo);
    if (nombre == null || nombre == grupo.nombre) return;
    await _ejecutar(
      () => _storage!.editarGrupo(
        Grupo(id: grupo.id, nombre: nombre),
      ),
      mensaje: 'Grupo renombrado',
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

  void _abrirGrupo(Grupo grupo) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GrupoDetailScreen(
          grupoId: grupo.id,
          nombreGrupo: grupo.nombre,
          storage: _storage,
        ),
      ),
    );
  }
}

class _NombreDialog extends StatefulWidget {
  const _NombreDialog({this.grupo});

  final Grupo? grupo;

  @override
  State<_NombreDialog> createState() => _NombreDialogState();
}

class _NombreDialogState extends State<_NombreDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.grupo?.nombre ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final esNuevo = widget.grupo == null;
    final nombre = _controller.text.trim();

    void confirmar() {
      if (nombre.isNotEmpty) Navigator.of(context).pop(nombre);
    }

    return AlertDialog(
      title: Text(esNuevo ? 'Nuevo grupo' : 'Renombrar grupo'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => confirmar(),
        decoration: const InputDecoration(
          labelText: 'Nombre del grupo',
          hintText: 'Ej. Grupo 4',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: nombre.isEmpty ? null : confirmar,
          child: Text(esNuevo ? 'Crear' : 'Guardar'),
        ),
      ],
    );
  }
}

class _ResumenGeneral extends StatelessWidget {
  const _ResumenGeneral({
    required this.total,
    required this.solventes,
    required this.parciales,
    required this.pendientes,
  });

  final int total;
  final int solventes;
  final int parciales;
  final int pendientes;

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
                Text(
                  titulo,
                  style: const TextStyle(
                    color: Color(0xFFD9D9D9),
                    fontSize: 16,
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
    required this.onAbrir,
    required this.onRenombrar,
    required this.onEliminar,
  });

  final Grupo grupo;
  final int cantidadAtletas;
  final int cantidadSolventes;
  final VoidCallback onAbrir;
  final VoidCallback onRenombrar;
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
                '$cantidadAtletas atletas  •  $cantidadSolventes solventes',
                style: theme.textTheme.bodyMedium,
              ),
            ),
            trailing: PopupMenuButton<String>(
              tooltip: 'Opciones del grupo',
              onSelected: (value) {
                if (value == 'renombrar') onRenombrar();
                if (value == 'eliminar') onEliminar();
              },
              itemBuilder: (context) => const [
                PopupMenuItem<String>(
                  value: 'renombrar',
                  child: Row(
                    children: [
                      Icon(Icons.edit, size: 22),
                      SizedBox(width: 12),
                      Text('Renombrar'),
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
        ],
      ),
    );
  }
}
