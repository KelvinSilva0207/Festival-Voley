import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/atleta.dart';
import '../models/grupo.dart';
import '../models/recaudacion.dart';
import '../services/storage_service.dart';
import '../utils/cedula.dart';
import '../utils/cedula_formatter.dart';
import '../utils/monto.dart';
import '../widgets/recaudacion_resumen.dart';

class GrupoDetailScreen extends StatefulWidget {
  const GrupoDetailScreen({
    super.key,
    required this.grupoId,
    required this.nombreGrupo,
    this.storage,
  });

  final String grupoId;
  final String nombreGrupo;
  final StorageService? storage;

  @override
  State<GrupoDetailScreen> createState() => _GrupoDetailScreenState();
}

class _GrupoDetailScreenState extends State<GrupoDetailScreen> {
  static const String _todos = 'todos';
  static const String _solvente = 'solvente';
  static const String _parcial = 'parcial';
  static const String _pendiente = 'pendiente';

  static const String _ordenPendientes = 'pendientes';
  static const String _ordenNombre = 'nombre';
  static const String _ordenCedula = 'cedula';

  late final Future<StorageService> _storageFuture;
  StorageService? _storage;
  List<Grupo> _grupos = const <Grupo>[];
  List<Atleta> _atletas = const <Atleta>[];
  String _filtro = _todos;
  String _orden = _ordenPendientes;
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

  List<Atleta> get _atletasDelGrupo =>
      _atletas.where((a) => a.grupoId == widget.grupoId).toList();

  List<Atleta> get _atletasFiltrados {
    final atletas = _filtro == _todos
        ? _atletasDelGrupo
        : _atletasDelGrupo.where((a) => a.estadoPago == _filtro).toList();

    switch (_orden) {
      case _ordenNombre:
        atletas.sort(
          (a, b) => _textoOrden('${a.nombre} ${a.apellido}').compareTo(
            _textoOrden('${b.nombre} ${b.apellido}'),
          ),
        );
      case _ordenCedula:
        atletas.sort(
          (a, b) => _soloDigitos(a.cedula).compareTo(_soloDigitos(b.cedula)),
        );
      default:
        atletas.sort((a, b) {
          final porEstado = _prioridadEstado(
            a.estadoPago,
          ).compareTo(_prioridadEstado(b.estadoPago));
          if (porEstado != 0) return porEstado;
          return _textoOrden(a.nombre).compareTo(_textoOrden(b.nombre));
        });
    }
    return atletas;
  }

  static String _textoOrden(String valor) => valor.toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ñ', 'n');

  static String _soloDigitos(String valor) =>
      valor.replaceAll(RegExp(r'\D'), '');

  static int _prioridadEstado(String estado) {
    switch (estado) {
      case _pendiente:
        return 0;
      case _parcial:
        return 1;
      default:
        return 2;
    }
  }

  int get _asistencias =>
      _atletasDelGrupo.where((atleta) => atleta.asistio).length;

  int _cantidad(String estado) {
    final atletas = _atletasDelGrupo;
    if (estado == _todos) return atletas.length;
    return atletas.where((a) => a.estadoPago == estado).length;
  }

  Grupo get _grupoActual => _grupos.firstWhere(
    (grupo) => grupo.id == widget.grupoId,
    orElse: () => Grupo(id: widget.grupoId, nombre: widget.nombreGrupo),
  );

  Recaudacion get _recaudacion =>
      Recaudacion.deGrupo(_grupoActual, _atletasDelGrupo);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.nombreGrupo),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort),
            tooltip: 'Ordenar atletas',
            onSelected: (valor) => setState(() => _orden = valor),
            itemBuilder: (_) => [
              _itemOrden(
                _ordenPendientes,
                'Pendientes primero',
                Icons.priority_high,
              ),
              _itemOrden(_ordenNombre, 'Nombre (A-Z)', Icons.sort_by_alpha),
              _itemOrden(_ordenCedula, 'Cédula', Icons.numbers),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.fact_check_outlined),
            tooltip: 'Reiniciar asistencia del grupo',
            onPressed: _reiniciarAsistencia,
          ),
          IconButton(
            icon: const Icon(Icons.content_copy),
            tooltip: 'Copiar resumen para WhatsApp',
            onPressed: _exportarResumen,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _abrirFormulario(),
        tooltip: 'Agregar atleta',
        child: const Icon(Icons.person_add, size: 30),
      ),
      body: SafeArea(
        child: _cargando
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? _construirError(theme)
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: RecaudacionResumen(recaudacion: _recaudacion),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _construirChip(
                          _todos,
                          'Todos',
                          const Color(0xFF2ECC71),
                          Icons.groups_outlined,
                        ),
                        _construirChip(
                          _solvente,
                          'Solventes',
                          const Color(0xFF2ECC71),
                          Icons.check_circle_outline,
                        ),
                        _construirChip(
                          _parcial,
                          'Parciales',
                          const Color(0xFFFFB300),
                          Icons.timelapse,
                        ),
                        _construirChip(
                          _pendiente,
                          'Pendientes',
                          const Color(0xFFE57373),
                          Icons.schedule,
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFD4AF37).withValues(
                              alpha: 0.16,
                            ),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xFFD4AF37),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.directions_bus,
                                size: 18,
                                color: Color(0xFFD4AF37),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Asistencia: $_asistencias/${_atletasDelGrupo.length}',
                                style: const TextStyle(
                                  color: Color(0xFFD4AF37),
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: _atletasFiltrados.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                'No hay atletas con este filtro.',
                                style: theme.textTheme.bodyLarge,
                                textAlign: TextAlign.center,
                              ),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                            itemCount: _atletasFiltrados.length,
                            itemBuilder: (context, index) {
                              final atleta = _atletasFiltrados[index];
                              return _AtletaCard(
                                atleta: atleta,
                                onEditar: () => _abrirFormulario(atleta: atleta),
                                onCambiarPagoDivisa: (pagado) => _cambiarPago(
                                  atleta,
                                  pagoDivisa: pagado,
                                ),
                                onCambiarPagoBs: (pagado) =>
                                    _cambiarPago(atleta, pagoBs: pagado),
                                onCambiarAsistencia: (asistio) =>
                                    _cambiarAsistencia(atleta, asistio),
                                onMarcarTodoPagado: () =>
                                    _marcarTodoPagado(atleta),
                                onCopiarFicha: () => _copiarFicha(atleta),
                              );
                            },
                          ),
                  ),
                ],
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

  PopupMenuItem<String> _itemOrden(
    String valor,
    String etiqueta,
    IconData icono,
  ) {
    final seleccionado = _orden == valor;
    return PopupMenuItem<String>(
      value: valor,
      child: Row(
        children: [
          Icon(icono, size: 20),
          const SizedBox(width: 12),
          Expanded(child: Text(etiqueta)),
          if (seleccionado)
            const Icon(Icons.check, size: 20, color: Color(0xFF2ECC71)),
        ],
      ),
    );
  }

  Widget _construirChip(
    String valor,
    String etiqueta,
    Color color,
    IconData icono,
  ) {
    final seleccionado = _filtro == valor;
    return ChoiceChip(
      avatar: Icon(
        icono,
        size: 18,
        color: seleccionado ? color : const Color(0xFFBDBDBD),
      ),
      label: Text(
        '$etiqueta (${_cantidad(valor)})',
        style: TextStyle(
          fontSize: 16,
          fontWeight: seleccionado ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      labelStyle: TextStyle(
        color: seleccionado ? color : const Color(0xFFD9D9D9),
      ),
      selected: seleccionado,
      showCheckmark: false,
      backgroundColor: const Color(0xFF242424),
      selectedColor: color.withValues(alpha: 0.22),
      side: BorderSide(
        color: seleccionado ? color : const Color(0xFF3D3D3D),
      ),
      onSelected: (_) => setState(() => _filtro = valor),
    );
  }

  Future<void> _ejecutar(Future<void> Function() accion, {String? mensaje}) async {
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

  Future<void> _cambiarPago(
    Atleta atleta, {
    bool? pagoDivisa,
    bool? pagoBs,
  }) async {
    await _ejecutar(() async {
      if (pagoDivisa != null) {
        await _storage!.actualizarPagoDivisa(atleta.id, pagoDivisa);
      }
      if (pagoBs != null) {
        await _storage!.actualizarPagoBs(atleta.id, pagoBs);
      }
    });
  }

  Future<void> _cambiarAsistencia(Atleta atleta, bool asistio) async {
    await _ejecutar(
      () => _storage!.actualizarAsistencia(atleta.id, asistio),
      mensaje: asistio ? 'Asistencia marcada' : 'Asistencia pendiente',
    );
  }

  Future<void> _marcarTodoPagado(Atleta atleta) async {
    if (atleta.totalAsignado <= 0) {
      _mostrarMensaje('No hay montos asignados para marcar.');
      return;
    }
    await _ejecutar(
      () => _storage!.marcarTodoPagado(atleta.id),
      mensaje: 'Todo marcado como pagado',
    );
  }

  Future<void> _copiarFicha(Atleta atleta) async {
    final buffer = StringBuffer()
      ..writeln('Ficha Festival Voley')
      ..writeln('Nombre: ${atleta.nombre} ${atleta.apellido}')
      ..writeln(_textoCedula(atleta))
      ..writeln('Grupo: ${widget.nombreGrupo}')
      ..writeln('Estado: ${_etiquetaEstado(atleta.estadoPago)}')
      ..writeln(
        'Divisa (${Atleta.monedaDivisa}): '
        '${formatearMonto(atleta.montoDivisa)} '
        '(${atleta.pagoDivisa ? 'pagado' : 'pendiente'})',
      )
      ..writeln(
        'Bolívares (${Atleta.monedaBs}): '
        '${formatearMonto(atleta.montoBs)} '
        '(${atleta.pagoBs ? 'pagado' : 'pendiente'})',
      );

    final nota = atleta.nota?.trim() ?? '';
    if (nota.isNotEmpty) buffer.writeln('Nota: $nota');

    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    _mostrarMensaje('Ficha copiada para WhatsApp');
  }

  void _mostrarMensaje(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(texto)));
  }

  Future<void> _reiniciarAsistencia() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reiniciar asistencia'),
        content: Text(
          '¿Marcar toda la asistencia de "${widget.nombreGrupo}" como pendiente?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Reiniciar'),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;

    await _ejecutar(
      () => _storage!.reiniciarAsistenciaGrupo(widget.grupoId),
      mensaje: 'Asistencia reiniciada',
    );
  }

  String _nuevoIdAtleta() {
    final base = 'atleta-${DateTime.now().microsecondsSinceEpoch}';
    var id = base;
    var intento = 1;
    while (_atletas.any((a) => a.id == id)) {
      id = '$base-$intento';
      intento++;
    }
    return id;
  }

  String _nombreGrupo(String grupoId) {
    final encontrados = _grupos.where((grupo) => grupo.id == grupoId);
    return encontrados.isEmpty ? 'Sin grupo' : encontrados.first.nombre;
  }

  Future<void> _abrirFormulario({Atleta? atleta}) async {
    final id = atleta?.id ?? _nuevoIdAtleta();
    if (!mounted) return;
    final resultado = await showModalBottomSheet<Atleta>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFF1C1C1C),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _AtletaSheet(
        id: id,
        atleta: atleta,
        grupos: _grupos,
        atletas: _atletas,
        nombreGrupo: _nombreGrupo,
        grupoIdInicial: atleta?.grupoId ?? widget.grupoId,
      ),
    );
    if (resultado == null) return;

    await _ejecutar(
      () => atleta == null
          ? _storage!.crearAtleta(resultado)
          : _storage!.editarAtleta(resultado),
      mensaje: atleta == null ? 'Atleta agregado' : 'Atleta actualizado',
    );
  }

  Future<void> _exportarResumen() async {
    final atletas = _atletasDelGrupo;
    final recaudacion = _recaudacion;
    final buffer = StringBuffer()
      ..writeln('Resumen Festival Voley - ${widget.nombreGrupo}')
      ..writeln('Recaudación:')
      ..writeln(
        '  Divisa (${Atleta.monedaDivisa}): '
        '${formatearMonto(recaudacion.recaudadoDivisa)}'
        '${_metaParaExportar(Atleta.monedaDivisa, recaudacion.metaDivisa, recaudacion.faltaDivisa)}',
      )
      ..writeln(
        '  Bolívares (${Atleta.monedaBs}): '
        '${formatearMonto(recaudacion.recaudadoBs)}'
        '${_metaParaExportar(Atleta.monedaBs, recaudacion.metaBs, recaudacion.faltaBs)}',
      )
      ..writeln();

    if (atletas.isEmpty) {
      buffer.writeln('No hay atletas inscritos en este grupo.');
    } else {
      for (var i = 0; i < atletas.length; i++) {
        final atleta = atletas[i];
        buffer.writeln(
          '${i + 1}. ${atleta.nombre} ${atleta.apellido} - '
          '${_textoCedula(atleta)} - '
          'Estado: ${_estadoParaExportar(atleta)}',
        );
        buffer.writeln(
          '   Divisa: ${_tramoParaExportar(atleta.montoDivisa, atleta.pagoDivisa, Atleta.monedaDivisa)} | '
          'Bolívares: ${_tramoParaExportar(atleta.montoBs, atleta.pagoBs, Atleta.monedaBs)}',
        );
        buffer.writeln(
          '   Recaudado: ${Atleta.monedaDivisa} '
          '${formatearMonto(atleta.recaudadoDivisa)} | ${Atleta.monedaBs} '
          '${formatearMonto(atleta.recaudadoBs)}'
          '${_metaParaExportar(Atleta.monedaDivisa, atleta.metaDivisa, atleta.faltaDivisa)}'
          '${_metaParaExportar(Atleta.monedaBs, atleta.metaBs, atleta.faltaBs)}',
        );
      }
    }

    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Resumen copiado. Pégalo en WhatsApp.')),
    );
  }
}

String _estadoParaExportar(Atleta atleta) {
  switch (atleta.estadoPago) {
    case 'solvente':
      return 'Solvente';
    case 'parcial':
      return 'Parcial';
    default:
      return 'Pendiente';
  }
}

String _tramoParaExportar(double monto, bool pagado, String moneda) {
  if (monto <= 0) return 'sin asignar';
  final estado = pagado ? 'pagado' : 'pendiente';
  return '$moneda ${formatearMonto(monto)} ($estado)';
}

String _metaParaExportar(String moneda, double? meta, double? falta) {
  if (meta == null) return '';
  return ' / meta $moneda ${formatearMonto(meta)}, '
      'falta $moneda ${formatearMonto(falta ?? 0)}';
}

String _textoMetaAtleta(Atleta atleta) {
  final metas = <String>[];
  final faltas = <String>[];
  if (atleta.metaDivisa != null) {
    metas.add('${Atleta.monedaDivisa} ${formatearMonto(atleta.metaDivisa!)}');
    faltas.add(
      '${Atleta.monedaDivisa} ${formatearMonto(atleta.faltaDivisa ?? 0)}',
    );
  }
  if (atleta.metaBs != null) {
    metas.add('${Atleta.monedaBs} ${formatearMonto(atleta.metaBs!)}');
    faltas.add('${Atleta.monedaBs} ${formatearMonto(atleta.faltaBs ?? 0)}');
  }
  if (metas.isEmpty) return '';
  return 'Meta: ${metas.join('  •  ')}  |  Falta: ${faltas.join('  •  ')}';
}

Color _colorEstado(String estado) {
  switch (estado) {
    case 'solvente':
      return const Color(0xFF2ECC71);
    case 'parcial':
      return const Color(0xFFFFB300);
    default:
      return const Color(0xFFE57373);
  }
}

String _etiquetaEstado(String estado) {
  switch (estado) {
    case 'solvente':
      return 'Solvente';
    case 'parcial':
      return 'Parcial';
    default:
      return 'Pendiente';
  }
}

String? _validarRequerido(String? valor) {
  if (valor == null || valor.trim().isEmpty) {
    return 'Este campo es obligatorio';
  }
  return null;
}

String? _validarMontoCampo(String? valor) {
  final texto = valor?.trim() ?? '';
  if (texto.isEmpty) return null;
  final monto = parsearMonto(texto);
  if (monto == null || !monto.isFinite) return 'Monto inválido';
  if (monto < 0) return 'No puede ser negativo';
  return null;
}

double _montoOZero(String? valor) => parsearMonto(valor ?? '') ?? 0.0;

String _textoCedula(Atleta atleta) {
  final cedula = atleta.cedulaFormateada;
  return cedula.isEmpty ? 'Sin cédula' : 'CI $cedula';
}

class _AtletaCard extends StatelessWidget {
  const _AtletaCard({
    required this.atleta,
    required this.onEditar,
    required this.onCambiarPagoDivisa,
    required this.onCambiarPagoBs,
    required this.onCambiarAsistencia,
    required this.onMarcarTodoPagado,
    required this.onCopiarFicha,
  });

  final Atleta atleta;
  final VoidCallback onEditar;
  final ValueChanged<bool> onCambiarPagoDivisa;
  final ValueChanged<bool> onCambiarPagoBs;
  final ValueChanged<bool> onCambiarAsistencia;
  final VoidCallback onMarcarTodoPagado;
  final VoidCallback onCopiarFicha;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final estado = atleta.estadoPago;
    final color = _colorEstado(estado);
    final inicial = atleta.nombre.isEmpty ? '?' : atleta.nombre[0].toUpperCase();
    final textoMeta = _textoMetaAtleta(atleta);
    final notaTexto = atleta.nota?.trim() ?? '';

    final cedula = atleta.cedulaFormateada;

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: const Color(0xFF12352A),
                  child: Text(
                    inicial,
                    style: const TextStyle(
                      color: Color(0xFF2ECC71),
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${atleta.nombre} ${atleta.apellido}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Row(
                        children: [
                          Icon(
                            cedula.isEmpty
                                ? Icons.person_outline
                                : Icons.badge_outlined,
                            size: 13,
                            color: const Color(0xFF9E9E9E),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _textoCedula(atleta),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF9E9E9E),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                _BadgeEstado(estado: estado, color: color),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, size: 20),
                  padding: EdgeInsets.zero,
                  tooltip: 'Acciones rápidas',
                  onSelected: (value) {
                    if (value == 'editar') onEditar();
                    if (value == 'pagar') onMarcarTodoPagado();
                    if (value == 'copiar') onCopiarFicha();
                  },
                  itemBuilder: (_) => const [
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
                      value: 'pagar',
                      child: Row(
                        children: [
                          Icon(Icons.payments_outlined, size: 22),
                          SizedBox(width: 12),
                          Text('Marcar todo pagado'),
                        ],
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'copiar',
                      child: Row(
                        children: [
                          Icon(Icons.copy_outlined, size: 22),
                          SizedBox(width: 12),
                          Text('Copiar ficha WhatsApp'),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: _PagoChip(
                    etiqueta: 'Divisa',
                    moneda: Atleta.monedaDivisa,
                    monto: atleta.montoDivisa,
                    pagado: atleta.pagoDivisa,
                    nota: atleta.notaDivisa,
                    icono: Icons.attach_money,
                    onCambiarPago: onCambiarPagoDivisa,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _PagoChip(
                    etiqueta: 'Bolívares',
                    moneda: Atleta.monedaBs,
                    monto: atleta.montoBs,
                    pagado: atleta.pagoBs,
                    nota: atleta.referenciaBs,
                    icono: Icons.account_balance_wallet_outlined,
                    onCambiarPago: onCambiarPagoBs,
                  ),
                ),
                _BotonAsistencia(
                  asistio: atleta.asistio,
                  onCambiar: onCambiarAsistencia,
                ),
              ],
            ),
            if (notaTexto.isNotEmpty || textoMeta.isNotEmpty) ...[
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Row(
                  children: [
                    const Icon(
                      Icons.sticky_note_2_outlined,
                      size: 13,
                      color: Color(0xFFBDBDBD),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        [
                          if (notaTexto.isNotEmpty) notaTexto,
                          if (textoMeta.isNotEmpty) textoMeta,
                        ].join('  •  '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFBDBDBD),
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BadgeEstado extends StatelessWidget {
  const _BadgeEstado({required this.estado, required this.color});

  final String estado;
  final Color color;

  static IconData _icono(String estado) {
    switch (estado) {
      case 'solvente':
        return Icons.check_circle;
      case 'parcial':
        return Icons.timelapse;
      default:
        return Icons.schedule;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      transitionBuilder: (child, animacion) =>
          FadeTransition(opacity: animacion, child: child),
      child: Container(
        key: ValueKey<String>(estado),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_icono(estado), size: 13, color: color),
            const SizedBox(width: 4),
            Text(
              _etiquetaEstado(estado),
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PagoChip extends StatelessWidget {
  const _PagoChip({
    required this.etiqueta,
    required this.moneda,
    required this.monto,
    required this.pagado,
    required this.icono,
    required this.onCambiarPago,
    this.nota,
  });

  final String etiqueta;
  final String moneda;
  final double monto;
  final bool pagado;
  final IconData icono;
  final ValueChanged<bool> onCambiarPago;
  final String? nota;

  @override
  Widget build(BuildContext context) {
    final notaTexto = nota?.trim() ?? '';
    final sinMonto = monto <= 0;
    final color = sinMonto
        ? const Color(0xFF757575)
        : (pagado ? const Color(0xFF2ECC71) : const Color(0xFFD4AF37));
    final detalle = notaTexto.isNotEmpty
        ? notaTexto
        : (pagado ? 'Pagado' : 'Pendiente');
    final estadoIcono = sinMonto ? 'sin' : (pagado ? 'pagado' : 'pendiente');

    return Tooltip(
      message: sinMonto
          ? '$etiqueta sin monto asignado'
          : '$etiqueta: toca para marcar ${pagado ? 'pendiente' : 'pagado'}',
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: sinMonto ? null : () => onCambiarPago(!pagado),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withValues(alpha: 0.7)),
          ),
          child: Row(
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Icon(
                  sinMonto
                      ? Icons.remove_circle_outline
                      : (pagado ? Icons.check_circle : icono),
                  key: ValueKey<String>(estadoIcono),
                  size: 16,
                  color: color,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        sinMonto
                            ? etiqueta
                            : '$moneda ${formatearMonto(monto)}',
                        maxLines: 1,
                        style: TextStyle(
                          color: color,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      sinMonto ? 'Sin monto' : detalle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFFBDBDBD),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BotonAsistencia extends StatelessWidget {
  const _BotonAsistencia({required this.asistio, required this.onCambiar});

  final bool asistio;
  final ValueChanged<bool> onCambiar;

  static const _activo = Color(0xFF2ECC71);
  static const _inactivo = Color(0xFF757575);

  @override
  Widget build(BuildContext context) {
    final color = asistio ? _activo : _inactivo;
    return Tooltip(
      message: asistio ? 'Asistió / abordó transporte' : 'Marcar asistencia',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => onCambiar(!asistio),
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: asistio ? const Color(0x242ECC71) : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: asistio ? _activo : const Color(0xFF424242),
                width: 1.2,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    asistio ? Icons.directions_bus : Icons.directions_bus_outlined,
                    key: ValueKey<bool>(asistio),
                    size: 16,
                    color: color,
                  ),
                ),
                const SizedBox(width: 4),
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 200),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                  child: const Text('Asistió'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AtletaSheet extends StatefulWidget {
  const _AtletaSheet({
    required this.id,
    required this.grupos,
    required this.atletas,
    required this.nombreGrupo,
    required this.grupoIdInicial,
    this.atleta,
  });

  final String id;
  final List<Grupo> grupos;
  final List<Atleta> atletas;

  /// Devuelve el nombre del grupo para el aviso de cédulas repetidas.
  final String Function(String grupoId) nombreGrupo;
  final String grupoIdInicial;
  final Atleta? atleta;

  @override
  State<_AtletaSheet> createState() => _AtletaSheetState();
}

class _AtletaSheetState extends State<_AtletaSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombre;
  late final TextEditingController _apellido;
  late final TextEditingController _cedula;
  late final TextEditingController _montoDivisa;
  late final TextEditingController _montoBs;
  late final TextEditingController _notaDivisa;
  late final TextEditingController _referenciaBs;
  late final TextEditingController _nota;
  late final TextEditingController _metaDivisa;
  late final TextEditingController _metaBs;
  late bool _pagoDivisa;
  late bool _pagoBs;
  late bool _asistio;
  late String _grupoId;

  @override
  void initState() {
    super.initState();
    final atleta = widget.atleta;
    _nombre = TextEditingController(text: atleta?.nombre ?? '');
    _apellido = TextEditingController(text: atleta?.apellido ?? '');
    _cedula = TextEditingController(
      text: atleta == null ? '' : formatearCedula(atleta.cedula),
    );
    _montoDivisa = TextEditingController(
      text: _textoMontoInicial(atleta?.montoDivisa ?? 0.0),
    );
    _montoBs = TextEditingController(
      text: _textoMontoInicial(atleta?.montoBs ?? 0.0),
    );
    _notaDivisa = TextEditingController(text: atleta?.notaDivisa ?? '');
    _referenciaBs = TextEditingController(text: atleta?.referenciaBs ?? '');
    _nota = TextEditingController(text: atleta?.nota ?? '');
    _metaDivisa = TextEditingController(
      text: _textoMeta(atleta?.metaDivisa),
    );
    _metaBs = TextEditingController(text: _textoMeta(atleta?.metaBs));
    _pagoDivisa = atleta?.pagoDivisa ?? false;
    _pagoBs = atleta?.pagoBs ?? false;
    _asistio = atleta?.asistio ?? false;
    _grupoId = atleta?.grupoId ?? widget.grupoIdInicial;
  }

  @override
  void dispose() {
    _nombre.dispose();
    _apellido.dispose();
    _cedula.dispose();
    _montoDivisa.dispose();
    _montoBs.dispose();
    _notaDivisa.dispose();
    _referenciaBs.dispose();
    _nota.dispose();
    _metaDivisa.dispose();
    _metaBs.dispose();
    super.dispose();
  }

  String _textoMontoInicial(double monto) =>
      monto == 0 ? '' : formatearMonto(monto);

  static String _textoMeta(double? meta) =>
      meta == null || meta == 0 ? '' : formatearMonto(meta);

  double? _metaOpcional(String? valor) {
    final texto = valor?.trim() ?? '';
    if (texto.isEmpty) return null;
    return parsearMonto(texto);
  }

  double get _divisaAsignada => _montoOZero(_montoDivisa.text);

  double get _bsAsignado => _montoOZero(_montoBs.text);

  String get _estadoActual {
    final asignado = _divisaAsignada + _bsAsignado;
    final pagado =
        (_pagoDivisa ? _divisaAsignada : 0.0) +
        (_pagoBs ? _bsAsignado : 0.0);
    if (pagado <= 0) return 'Pendiente';
    if (asignado > 0 && pagado >= asignado) return 'Solvente';
    return 'Parcial';
  }

  @override
  Widget build(BuildContext context) {
    final esEdicion = widget.atleta != null;
    final sinMontoDivisa = _divisaAsignada <= 0;
    final sinMontoBs = _bsAsignado <= 0;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                esEdicion ? 'Editar atleta' : 'Agregar atleta',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nombre,
                textCapitalization: TextCapitalization.words,
                validator: _validarRequerido,
                decoration: const InputDecoration(labelText: 'Nombre'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _apellido,
                textCapitalization: TextCapitalization.words,
                validator: _validarRequerido,
                decoration: const InputDecoration(labelText: 'Apellido'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _cedula,
                keyboardType: TextInputType.number,
                inputFormatters: [const CedulaFormatter()],
                decoration: const InputDecoration(
                  labelText: 'Cédula (opcional)',
                  hintText: '34.125.789',
                  helperText: 'Déjala vacía si el atleta no tiene cédula',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nota,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Nota (opcional)',
                  hintText: 'Ej. exonerada, abonó mitad, ida y vuelta',
                ),
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _montoDivisa,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [MontoFormatter()],
                validator: (valor) => _validarMontoCampo(valor),
                decoration: const InputDecoration(
                  labelText: 'Monto a pagar en Divisa (\$)',
                  hintText: '0,00',
                ),
                onChanged: (_) => setState(() {}),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Divisa pagada'),
                subtitle: Text(
                  sinMontoDivisa
                      ? 'Sin monto asignado: no cuenta como pago'
                      : 'Marca cuando el atleta ya pagó este tramo',
                ),
                value: sinMontoDivisa ? false : _pagoDivisa,
                onChanged: sinMontoDivisa
                    ? null
                    : (valor) => setState(() => _pagoDivisa = valor),
              ),
              TextFormField(
                controller: _notaDivisa,
                decoration: const InputDecoration(
                  labelText: 'Nota o referencia de la divisa (opcional)',
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _montoBs,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [MontoFormatter()],
                validator: (valor) => _validarMontoCampo(valor),
                decoration: const InputDecoration(
                  labelText: 'Monto a pagar en Bolívares (Bs)',
                  hintText: '0,00',
                ),
                onChanged: (_) => setState(() {}),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Bolívares pagados'),
                subtitle: Text(
                  sinMontoBs
                      ? 'Sin monto asignado: no cuenta como pago'
                      : 'Incluye transferencia y pago móvil',
                ),
                value: sinMontoBs ? false : _pagoBs,
                onChanged: sinMontoBs
                    ? null
                    : (valor) => setState(() => _pagoBs = valor),
              ),
              TextFormField(
                controller: _referenciaBs,
                decoration: const InputDecoration(
                  labelText: 'Referencia o últimos dígitos (opcional)',
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Meta individual opcional: inscripción, pasajes, transporte, '
                'aportes o colaboraciones.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _metaDivisa,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [MontoFormatter()],
                validator: _validarMontoCampo,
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
                validator: _validarMontoCampo,
                decoration: const InputDecoration(
                  labelText: 'Meta en Bs (opcional)',
                  hintText: '0,00',
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF12352A),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Divisa: ${Atleta.monedaDivisa} ${formatearMonto(_divisaAsignada)} | '
                  'Bolívares: ${Atleta.monedaBs} ${formatearMonto(_bsAsignado)}\n'
                  'Estado: $_estadoActual',
                  style: const TextStyle(fontSize: 16),
                ),
              ),
              if (esEdicion) ...[
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _grupoId,
                  dropdownColor: const Color(0xFF242424),
                  decoration: const InputDecoration(labelText: 'Grupo'),
                  items: widget.grupos
                      .map(
                        (grupo) => DropdownMenuItem<String>(
                          value: grupo.id,
                          child: Text(grupo.nombre),
                        ),
                      )
                      .toList(),
                  onChanged: (valor) {
                    if (valor != null) setState(() => _grupoId = valor);
                  },
                ),
              ],
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _guardar,
                    child: Text(esEdicion ? 'Guardar' : 'Agregar'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Avisa si la cédula ya existe en otro atleta y devuelve si se debe guardar.
  Future<bool> _confirmarCedulaRepetida() async {
    final digitos = _cedula.text.replaceAll(RegExp(r'\D'), '');
    if (digitos.isEmpty) return true;

    final repetidos = widget.atletas
        .where(
          (otro) =>
              otro.id != widget.atleta?.id &&
              otro.cedula.replaceAll(RegExp(r'\D'), '') == digitos,
        )
        .toList();
    if (repetidos.isEmpty) return true;

    final detalle = repetidos
        .map(
          (otro) =>
              '• ${otro.nombre} ${otro.apellido} '
              '(${widget.nombreGrupo(otro.grupoId)})',
        )
        .join('\n');

    final continuar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(
          Icons.warning_amber_rounded,
          color: Color(0xFFFFB300),
          size: 32,
        ),
        title: const Text('Cédula repetida'),
        content: Text(
          'La cédula ${formatearCedula(digitos)} ya está registrada en:\n\n'
          '$detalle\n\n¿Deseas guardar igual?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Corregir'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Guardar igual'),
          ),
        ],
      ),
    );
    return continuar ?? false;
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    if (!await _confirmarCedulaRepetida()) return;
    if (!mounted) return;

    final notaDivisaTexto = _notaDivisa.text.trim();
    final referencia = _referenciaBs.text.trim();
    final notaGeneral = _nota.text.trim();
    final montoDivisa = _divisaAsignada;
    final montoBs = _bsAsignado;

    Navigator.of(context).pop(
      Atleta(
        id: widget.id,
        grupoId: _grupoId,
        nombre: _nombre.text.trim(),
        apellido: _apellido.text.trim(),
        cedula: _cedula.text.trim(),
        montoDivisa: montoDivisa,
        montoBs: montoBs,
        pagoDivisa: montoDivisa > 0 && _pagoDivisa,
        pagoBs: montoBs > 0 && _pagoBs,
        notaDivisa: notaDivisaTexto.isEmpty ? null : notaDivisaTexto,
        referenciaBs: referencia.isEmpty ? null : referencia,
        nota: notaGeneral.isEmpty ? null : notaGeneral,
        asistio: _asistio,
        metaDivisa: _metaOpcional(_metaDivisa.text),
        metaBs: _metaOpcional(_metaBs.text),
      ),
    );
  }
}

