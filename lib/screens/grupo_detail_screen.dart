import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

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
  static const String _sinAsistencia = 'sinAsistencia';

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
  final Set<String> _seleccionados = <String>{};
  bool get _modoSeleccion => _seleccionados.isNotEmpty;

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
    final grupo = _grupoActual;
    final base = _atletasDelGrupo;
    var atletas = base.toList();
    if (_filtro == _sinAsistencia) {
      atletas = atletas.where((a) => !a.asistio).toList();
    } else if (grupo.pagosActivos && _filtro != _todos) {
      atletas = atletas.where((a) => a.estadoPago == _filtro).toList();
    }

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
    if (estado == _sinAsistencia) return atletas.where((a) => !a.asistio).length;
    return atletas.where((a) => a.estadoPago == estado).length;
  }

  Grupo get _grupoActual => _grupos.firstWhere(
    (grupo) => grupo.id == widget.grupoId,
    orElse: () => Grupo(id: widget.grupoId, nombre: widget.nombreGrupo),
  );

  Recaudacion get _recaudacion =>
      Recaudacion.deGrupo(_grupoActual, _atletasDelGrupo);

  void _alternarSeleccion(String id) {
    setState(() {
      if (!_seleccionados.remove(id)) _seleccionados.add(id);
    });
  }

  Future<void> _aplicarLote(String accion) async {
    final ids = _seleccionados.toList();
    if (ids.isEmpty) return;
    if (accion == 'asistencia_si' || accion == 'asistencia_no') {
      await _ejecutar(() => _storage!.actualizarAsistenciaLote(ids, accion == 'asistencia_si'), mensaje: 'Asistencia actualizada');
    } else if (accion == 'pagar') {
      await _ejecutar(() => _storage!.marcarPagadoLote(ids), mensaje: 'Pago aplicado al lote');
    } else if (accion == 'nota') {
      final controller = TextEditingController();
      final nota = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Nota para seleccionados'),
          content: TextField(controller: controller, decoration: const InputDecoration(hintText: 'Dejar vacío para quitar nota')),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.of(context).pop(controller.text.trim()), child: const Text('Aplicar')),
          ],
        ),
      );
      if (nota == null) return;
      await _ejecutar(() => _storage!.aplicarNotaLote(ids, nota.isEmpty ? null : nota), mensaje: 'Nota aplicada');
    }
    if (mounted) setState(_seleccionados.clear);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = _grupoActual;

    return Scaffold(
      appBar: AppBar(
        leading: _modoSeleccion
            ? IconButton(icon: const Icon(Icons.close), onPressed: () => setState(_seleccionados.clear))
            : null,
        title: Text(_modoSeleccion ? '${_seleccionados.length} seleccionados' : widget.nombreGrupo),
        actions: _modoSeleccion
            ? [
                if (g.pagosActivos)
                  IconButton(icon: const Icon(Icons.payments_outlined), tooltip: 'Marcar pagado (lote)', onPressed: () => _aplicarLote('pagar')),
                if (g.asistenciaActiva)
                  IconButton(icon: const Icon(Icons.how_to_reg), tooltip: 'Marcar asistencia (lote)', onPressed: () => _aplicarLote('asistencia_si')),
                if (g.asistenciaActiva)
                  IconButton(icon: const Icon(Icons.person_off_outlined), tooltip: 'Quitar asistencia (lote)', onPressed: () => _aplicarLote('asistencia_no')),
                if (g.notasActivas)
                  IconButton(icon: const Icon(Icons.note_alt_outlined), tooltip: 'Aplicar nota (lote)', onPressed: () => _aplicarLote('nota')),
              ]
            : [
                PopupMenuButton<String>(
                  icon: const Icon(Icons.sort),
                  tooltip: 'Ordenar atletas',
                  onSelected: (valor) => setState(() => _orden = valor),
                  itemBuilder: (_) => [
                    _itemOrden(_ordenPendientes, 'Pendientes primero', Icons.priority_high),
                    _itemOrden(_ordenNombre, 'Nombre (A-Z)', Icons.sort_by_alpha),
                    _itemOrden(_ordenCedula, 'Cédula', Icons.numbers),
                  ],
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.ios_share),
                  tooltip: 'Resumen',
                  onSelected: (v) {
                    if (v == 'copiar') _copiarResumen();
                    if (v == 'compartir') _compartirResumen();
                    if (v == 'reiniciar_pagos') _reiniciarPagos();
                    if (v == 'reiniciar_asistencia') _reiniciarAsistencia();
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'copiar', child: Text('Copiar resumen')),
                    const PopupMenuItem(value: 'compartir', child: Text('Compartir resumen')),
                    if (g.pagosActivos) const PopupMenuItem(value: 'reiniciar_pagos', child: Text('Reiniciar pagos (grupo)')),
                    if (g.asistenciaActiva) const PopupMenuItem(value: 'reiniciar_asistencia', child: Text('Reiniciar asistencia (grupo)')),
                  ],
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
                  if (_grupoActual.pagosActivos)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: RecaudacionResumen(
                        recaudacion: _recaudacion,
                        mostrarDivisa: _grupoActual.permiteDivisa,
                        mostrarBs: _grupoActual.permiteBs,
                      ),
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
                        if (_grupoActual.pagosActivos) ...[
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
                        ],
                        if (_grupoActual.asistenciaActiva || _grupoActual.transporteActivo)
                          _construirChip(
                            _sinAsistencia,
                            'Sin asistencia',
                            const Color(0xFFFFB300),
                            Icons.person_off_outlined,
                          ),
                        if (_grupoActual.asistenciaActiva)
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
                              final seleccionado = _seleccionados.contains(atleta.id);
                              return _AtletaCard(
                                atleta: atleta,
                                grupo: _grupoActual,
                                seleccionado: seleccionado,
                                modoSeleccion: _modoSeleccion,
                                onEditar: () => _abrirFormulario(atleta: atleta),
                                onCambiarPagoDivisa: (pagado) => _cambiarPago(atleta, pagoDivisa: pagado),
                                onCambiarPagoBs: (pagado) => _cambiarPago(atleta, pagoBs: pagado),
                                onCambiarAsistencia: (asistio) => _cambiarAsistencia(atleta, asistio),
                                onMarcarTodoPagado: () => _marcarTodoPagado(atleta),
                                onCopiarFicha: () => _copiarFicha(atleta),
                                onEliminar: () => _eliminarAtleta(atleta),
                                onEditarAbonoDivisa: () => _editarAbono(atleta, esDivisa: true),
                                onEditarAbonoBs: () => _editarAbono(atleta, esDivisa: false),
                                onSeleccionar: () => _alternarSeleccion(atleta.id),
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
        final valor = pagoDivisa
            ? (atleta.montoDivisa > 0 ? atleta.montoDivisa : (atleta.abonoDivisa > 0 ? atleta.abonoDivisa : 0.0))
            : 0.0;
        if (pagoDivisa && atleta.montoDivisa <= 0 && valor <= 0) {
          // colaboración libre sin monto: abrir editor
        } else {
          await _storage!.actualizarAbonoDivisa(atleta.id, valor);
        }
      }
      if (pagoBs != null) {
        final valor = pagoBs
            ? (atleta.montoBs > 0 ? atleta.montoBs : (atleta.abonoBs > 0 ? atleta.abonoBs : 0.0))
            : 0.0;
        if (!(pagoBs && atleta.montoBs <= 0 && valor <= 0)) {
          await _storage!.actualizarAbonoBs(atleta.id, valor);
        }
      }
    });
  }

  Future<void> _editarAbono(Atleta atleta, {required bool esDivisa}) async {
    final actual = esDivisa ? atleta.abonoDivisa : atleta.abonoBs;
    final asignado = esDivisa ? atleta.montoDivisa : atleta.montoBs;
    final restante = (asignado - actual) > 0 ? (asignado - actual) : 0.0;
    final controller = TextEditingController(text: actual == 0 ? '' : formatearMonto(actual));
    final formKey = GlobalKey<FormState>();
    final nuevo = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${asignado > 0 ? 'Abono' : 'Colaboración'} ${esDivisa ? 'Divisa' : 'Bolívares'}'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: const [MontoFormatter()],
            decoration: InputDecoration(
              labelText: asignado > 0 ? 'Abonado (asignado: ${formatearMonto(asignado)})' : 'Monto entregado (opcional)',
              hintText: '0,00',
            ),
            validator: (v) => _validarMontoCampo(v),
          ),
        ),
        actions: [
          if (asignado > 0 && restante > 0)
            TextButton(
              onPressed: () => Navigator.of(context).pop(asignado),
              child: const Text('Pago completo'),
            ),
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              Navigator.of(context).pop(_montoOZero(controller.text));
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (nuevo == null) return;
    await _ejecutar(() async {
      if (esDivisa) {
        await _storage!.actualizarAbonoDivisa(atleta.id, nuevo);
      } else {
        await _storage!.actualizarAbonoBs(atleta.id, nuevo);
      }
    }, mensaje: 'Abono actualizado');
  }

  Future<void> _cambiarAsistencia(Atleta atleta, bool asistio) async {
    await _ejecutar(
      () => _storage!.actualizarAsistencia(atleta.id, asistio),
      mensaje: asistio ? 'Asistencia marcada' : 'Asistencia pendiente',
    );
  }

  Future<void> _marcarTodoPagado(Atleta atleta) async {
    final g = _grupoActual;
    final tieneMonto = (g.permiteDivisa && atleta.montoDivisa > 0) || (g.permiteBs && atleta.montoBs > 0);
    if (!tieneMonto) {
      // Modo colaboración libre: marcar como colaboró (sin monto).
      await _ejecutar(() async {
        if (g.permiteDivisa) await _storage!.actualizarAbonoDivisa(atleta.id, atleta.abonoDivisa > 0 ? atleta.abonoDivisa : 1);
        if (g.permiteBs) await _storage!.actualizarAbonoBs(atleta.id, atleta.abonoBs > 0 ? atleta.abonoBs : 1);
      }, mensaje: 'Marcado como colaboró');
      return;
    }
    await _ejecutar(() => _storage!.marcarTodoPagado(atleta.id), mensaje: 'Todo marcado como pagado');
  }

  Future<void> _copiarFicha(Atleta atleta) async {
    final buffer = StringBuffer()
      ..writeln('Ficha Festival Voley')
      ..writeln('Nombre: ${atleta.nombre} ${atleta.apellido}')
      ..writeln(_textoCedula(atleta))
      ..writeln('Grupo: ${widget.nombreGrupo}')
      ..writeln('Estado: ${_etiquetaEstado(atleta.estadoPago)}')
      ..writeln(
        'Divisa (${Atleta.monedaDivisa}): abonado ${formatearMonto(atleta.abonoDivisaEfectivo)} / ${formatearMonto(atleta.montoDivisa)} '
        '(saldo ${formatearMonto(atleta.saldoDivisa)})',
      )
      ..writeln(
        'Bolívares (${Atleta.monedaBs}): abonado ${formatearMonto(atleta.abonoBsEfectivo)} / ${formatearMonto(atleta.montoBs)} '
        '(saldo ${formatearMonto(atleta.saldoBs)})',
      );

    final nota = atleta.nota?.trim() ?? '';
    if (nota.isNotEmpty) buffer.writeln('Nota: $nota');

    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    _mostrarMensaje('Ficha copiada para WhatsApp');
  }

  Future<void> _eliminarAtleta(Atleta atleta) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar atleta'),
        content: Text(
          '¿Eliminar a "${atleta.nombre} ${atleta.apellido}" de este grupo?',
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
    if (confirmar != true || !mounted) return;

    await _ejecutar(
      () => _storage!.eliminarAtleta(atleta.id),
      mensaje: 'Atleta eliminado',
    );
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
        content: Text('¿Marcar toda la asistencia de "${widget.nombreGrupo}" como pendiente?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Reiniciar')),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;
    await _ejecutar(() => _storage!.reiniciarAsistenciaGrupo(widget.grupoId), mensaje: 'Asistencia reiniciada');
  }

  Future<void> _reiniciarPagos() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reiniciar pagos'),
        content: Text('¿Reiniciar todos los abonos/pagos de "${widget.nombreGrupo}" a pendiente?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Reiniciar')),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;
    await _ejecutar(() => _storage!.reiniciarPagosGrupo(widget.grupoId), mensaje: 'Pagos reiniciados');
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

  String _construirResumenTexto() {
    final atletas = _atletasDelGrupo;
    final g = _grupoActual;
    final rec = _recaudacion;
    final solventes = atletas.where((a) => a.estadoPago == 'solvente').length;
    final pendientes = atletas.where((a) => a.estadoPago != 'solvente').toList();
    final b = StringBuffer()
      ..writeln('Resumen Festival Voley - ${widget.nombreGrupo}')
      ..writeln('Atletas: ${atletas.length} | Solventes: $solventes | Pendientes: ${pendientes.length}');
    if (g.pagosActivos) {
      final partes = <String>[];
      if (g.permiteDivisa) partes.add('${Atleta.monedaDivisa} ${formatearMonto(rec.recaudadoDivisa)}');
      if (g.permiteBs) partes.add('${Atleta.monedaBs} ${formatearMonto(rec.recaudadoBs)}');
      if (partes.isNotEmpty) b.writeln('Recaudado: ${partes.join(' / ')}');
    }
    if (g.asistenciaActiva) {
      final asis = atletas.where((a) => a.asistio).length;
      b.writeln('Asistencia: $asis/${atletas.length}');
    }
    b.writeln('');
    if (pendientes.isEmpty) {
      b.writeln('Sin pendientes.');
    } else {
      b.writeln('Pendientes:');
      for (final a in pendientes) {
        final detalle = <String>[];
        if (g.pagosActivos && g.permiteDivisa && a.saldoDivisa > 0) {
          detalle.add('${Atleta.monedaDivisa} falta ${formatearMonto(a.saldoDivisa)}');
        }
        if (g.pagosActivos && g.permiteBs && a.saldoBs > 0) {
          detalle.add('Bs falta ${formatearMonto(a.saldoBs)}');
        }
        if (g.asistenciaActiva && !a.asistio) detalle.add('sin asistencia');
        b.writeln('- ${a.nombre} ${a.apellido}${detalle.isEmpty ? '' : ' (${detalle.join(', ')})'}');
      }
    }
    return b.toString().trim();
  }

  Future<void> _copiarResumen() async {
    await Clipboard.setData(ClipboardData(text: _construirResumenTexto()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Resumen copiado.')));
  }

  Future<void> _compartirResumen() async {
    await SharePlus.instance.share(ShareParams(text: _construirResumenTexto(), subject: 'Resumen ${widget.nombreGrupo}'));
  }
}

String _textoMetaAtleta(
  Atleta atleta, {
  bool mostrarDivisa = true,
  bool mostrarBs = true,
}) {
  final metas = <String>[];
  final faltas = <String>[];
  if (mostrarDivisa && atleta.metaDivisa != null) {
    metas.add('${Atleta.monedaDivisa} ${formatearMonto(atleta.metaDivisa!)}');
    faltas.add(
      '${Atleta.monedaDivisa} ${formatearMonto(atleta.faltaDivisa ?? 0)}',
    );
  }
  if (mostrarBs && atleta.metaBs != null) {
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
    required this.grupo,
    required this.seleccionado,
    required this.modoSeleccion,
    required this.onEditar,
    required this.onCambiarPagoDivisa,
    required this.onCambiarPagoBs,
    required this.onCambiarAsistencia,
    required this.onMarcarTodoPagado,
    required this.onCopiarFicha,
    required this.onEliminar,
    required this.onEditarAbonoDivisa,
    required this.onEditarAbonoBs,
    required this.onSeleccionar,
  });

  final Atleta atleta;
  final Grupo grupo;
  final bool seleccionado;
  final bool modoSeleccion;
  final VoidCallback onEditar;
  final ValueChanged<bool> onCambiarPagoDivisa;
  final ValueChanged<bool> onCambiarPagoBs;
  final ValueChanged<bool> onCambiarAsistencia;
  final VoidCallback onMarcarTodoPagado;
  final VoidCallback onCopiarFicha;
  final VoidCallback onEliminar;
  final VoidCallback onEditarAbonoDivisa;
  final VoidCallback onEditarAbonoBs;
  final VoidCallback onSeleccionar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final estado = atleta.estadoPago;
    final color = _colorEstado(estado);
    final inicial = atleta.nombre.isEmpty ? '?' : atleta.nombre[0].toUpperCase();
    final textoMeta = _textoMetaAtleta(
      atleta,
      mostrarDivisa: grupo.permiteDivisa,
      mostrarBs: grupo.permiteBs,
    );
    final notaTexto = grupo.notasActivas ? (atleta.nota?.trim() ?? '') : '';
    final mostrarPagos = grupo.pagosActivos;
    final mostrarDivisa = mostrarPagos && grupo.permiteDivisa;
    final mostrarBs = mostrarPagos && grupo.permiteBs;

    final cedula = atleta.cedulaFormateada;

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 8),
      color: seleccionado ? const Color(0xFF1E3A2F) : null,
      child: InkWell(
        onLongPress: onSeleccionar,
        onTap: modoSeleccion ? onSeleccionar : null,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 4, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (modoSeleccion)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Icon(seleccionado ? Icons.check_circle : Icons.radio_button_unchecked, color: seleccionado ? const Color(0xFF2ECC71) : const Color(0xFF9E9E9E), size: 22),
                    ),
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
                if (mostrarPagos) _BadgeEstado(estado: estado, color: color),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, size: 20),
                  padding: EdgeInsets.zero,
                  tooltip: 'Acciones rápidas',
                  onSelected: (value) {
                    if (value == 'editar') onEditar();
                    if (value == 'pagar') onMarcarTodoPagado();
                    if (value == 'copiar') onCopiarFicha();
                    if (value == 'eliminar') onEliminar();
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem<String>(
                      value: 'editar',
                      child: Row(
                        children: [
                          Icon(Icons.edit, size: 22),
                          SizedBox(width: 12),
                          Text('Editar'),
                        ],
                      ),
                    ),
                    if (mostrarPagos)
                      const PopupMenuItem<String>(
                        value: 'pagar',
                        child: Row(
                          children: [
                            Icon(Icons.payments_outlined, size: 22),
                            SizedBox(width: 12),
                            Text('Marcar todo pagado'),
                          ],
                        ),
                      ),
                    const PopupMenuItem<String>(
                      value: 'copiar',
                      child: Row(
                        children: [
                          Icon(Icons.copy_outlined, size: 22),
                          SizedBox(width: 12),
                          Text('Copiar ficha WhatsApp'),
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
                            color: Color(0xFFC94242),
                          ),
                          const SizedBox(width: 12),
                          const Text(
                            'Eliminar',
                            style: TextStyle(color: Color(0xFFC94242)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (mostrarPagos || grupo.asistenciaActiva) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  if (mostrarDivisa)
                    Expanded(
                      child: _PagoChip(
                        etiqueta: 'Divisa',
                        moneda: Atleta.monedaDivisa,
                        monto: atleta.montoDivisa,
                        abonado: atleta.abonoDivisaEfectivo,
                        saldo: atleta.saldoDivisa,
                        pagado: atleta.pagoDivisa,
                        nota: atleta.notaDivisa,
                        icono: Icons.attach_money,
                        onCambiarPago: onCambiarPagoDivisa,
                        onEditarAbono: onEditarAbonoDivisa,
                      ),
                    ),
                  if (mostrarDivisa && mostrarBs) const SizedBox(width: 8),
                  if (mostrarBs)
                    Expanded(
                      child: _PagoChip(
                        etiqueta: 'Bolívares',
                        moneda: Atleta.monedaBs,
                        monto: atleta.montoBs,
                        abonado: atleta.abonoBsEfectivo,
                        saldo: atleta.saldoBs,
                        pagado: atleta.pagoBs,
                        nota: atleta.referenciaBs,
                        icono: Icons.account_balance_wallet_outlined,
                        onCambiarPago: onCambiarPagoBs,
                        onEditarAbono: onEditarAbonoBs,
                      ),
                    ),
                  if (!mostrarDivisa && !mostrarBs)
                    const Expanded(child: SizedBox.shrink()),
                  if (grupo.asistenciaActiva)
                    _BotonAsistencia(
                      asistio: atleta.asistio,
                      onCambiar: onCambiarAsistencia,
                    ),
                ],
              ),
            ],
            if (notaTexto.isNotEmpty || (mostrarPagos && textoMeta.isNotEmpty)) ...[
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
    required this.abonado,
    required this.saldo,
    required this.pagado,
    required this.icono,
    required this.onCambiarPago,
    required this.onEditarAbono,
    this.nota,
  });

  final String etiqueta;
  final String moneda;
  final double monto;
  final double abonado;
  final double saldo;
  final bool pagado;
  final IconData icono;
  final ValueChanged<bool> onCambiarPago;
  final VoidCallback onEditarAbono;
  final String? nota;

  @override
  Widget build(BuildContext context) {
    final notaTexto = nota?.trim() ?? '';
    final sinMonto = monto <= 0;
    final colaboro = sinMonto && abonado > 0;
    final parcial = !sinMonto && abonado > 0 && saldo > 0;
    final completo = !sinMonto && saldo <= 0 && abonado > 0;
    final color = sinMonto
        ? (colaboro ? const Color(0xFF2ECC71) : const Color(0xFF757575))
        : (completo ? const Color(0xFF2ECC71) : (parcial ? const Color(0xFFFFB300) : const Color(0xFFD4AF37)));
    final detalle = notaTexto.isNotEmpty
        ? notaTexto
        : (sinMonto
            ? (colaboro ? 'Colaboró $moneda ${formatearMonto(abonado)}' : 'Sin monto (toca para registrar)')
            : (completo
                ? (abonado > monto ? 'Pagado $moneda ${formatearMonto(abonado)}' : 'Pagado')
                : 'Abonado $moneda ${formatearMonto(abonado)} • Falta $moneda ${formatearMonto(saldo)}'));
    final estadoIcono = sinMonto ? (colaboro ? 'colaboro' : 'sin') : (completo ? 'pagado' : (parcial ? 'parcial' : 'pendiente'));

    return Tooltip(
      message: sinMonto
          ? '$etiqueta: toca para registrar colaboración'
          : '$etiqueta: toca para editar abono (mantén para marcar pagado)',
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onEditarAbono,
        onLongPress: sinMonto ? () => onCambiarPago(!colaboro) : () => onCambiarPago(!pagado),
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
                      ? (colaboro ? Icons.check_circle : Icons.volunteer_activism_outlined)
                      : (completo ? Icons.check_circle : (parcial ? Icons.timelapse : icono)),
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
                        sinMonto ? (colaboro ? '$moneda ${formatearMonto(abonado)}' : etiqueta) : '$moneda ${formatearMonto(monto)}',
                        maxLines: 1,
                        style: TextStyle(color: color, fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      detalle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: Color(0xFFBDBDBD)),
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
  late final TextEditingController _abonoDivisa;
  late final TextEditingController _abonoBs;
  late final TextEditingController _notaDivisa;
  late final TextEditingController _referenciaBs;
  late final TextEditingController _nota;
  late final TextEditingController _metaDivisa;
  late final TextEditingController _metaBs;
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
    _abonoDivisa = TextEditingController(
      text: _textoMontoInicial(atleta?.abonoDivisa ?? 0.0),
    );
    _abonoBs = TextEditingController(
      text: _textoMontoInicial(atleta?.abonoBs ?? 0.0),
    );
    _notaDivisa = TextEditingController(text: atleta?.notaDivisa ?? '');
    _referenciaBs = TextEditingController(text: atleta?.referenciaBs ?? '');
    _nota = TextEditingController(text: atleta?.nota ?? '');
    _metaDivisa = TextEditingController(
      text: _textoMeta(atleta?.metaDivisa),
    );
    _metaBs = TextEditingController(text: _textoMeta(atleta?.metaBs));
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
    _abonoDivisa.dispose();
    _abonoBs.dispose();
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

  Grupo get _grupoSeleccionado => widget.grupos.firstWhere(
    (g) => g.id == _grupoId,
    orElse: () => Grupo(id: _grupoId, nombre: widget.nombreGrupo(_grupoId)),
  );

  double get _divisaAsignada => _montoOZero(_montoDivisa.text);

  double get _bsAsignado => _montoOZero(_montoBs.text);

  double get _abonoDivisaValor => _montoOZero(_abonoDivisa.text);
  double get _abonoBsValor => _montoOZero(_abonoBs.text);

  String get _estadoActual {
    final g = _grupoSeleccionado;
    final divisa = g.pagosActivos && g.permiteDivisa ? _divisaAsignada : 0.0;
    final bs = g.pagosActivos && g.permiteBs ? _bsAsignado : 0.0;
    final asignado = divisa + bs;
    final cubreDivisa = divisa <= 0 ? _abonoDivisaValor > 0 : _abonoDivisaValor >= divisa;
    final cubreBs = bs <= 0 ? _abonoBsValor > 0 : _abonoBsValor >= bs;
    final hayAbono = _abonoDivisaValor > 0 || _abonoBsValor > 0;
    if (!hayAbono) return 'Pendiente';
    if (asignado <= 0) return 'Solvente';
    if (cubreDivisa && cubreBs) return 'Solvente';
    return 'Parcial';
  }

  @override
  Widget build(BuildContext context) {
    final esEdicion = widget.atleta != null;
    final grupo = _grupoSeleccionado;
    final mostrarDivisa = grupo.pagosActivos && grupo.permiteDivisa;
    final mostrarBs = grupo.pagosActivos && grupo.permiteBs;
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
              if (grupo.notasActivas) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nota,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Nota (opcional)',
                    hintText: 'Ej. exonerada, abonó mitad, ida y vuelta',
                  ),
                ),
              ],
              if (grupo.pagosActivos) ...[
                const SizedBox(height: 24),
                if (mostrarDivisa) ...[
                  TextFormField(
                    controller: _montoDivisa,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: const [MontoFormatter()],
                    validator: (valor) => _validarMontoCampo(valor),
                    decoration: const InputDecoration(
                      labelText: 'Monto esperado Divisa (\$) (opcional)',
                      hintText: '0,00',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _abonoDivisa,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: const [MontoFormatter()],
                    validator: (valor) => _validarMontoCampo(valor),
                    decoration: InputDecoration(
                      labelText: sinMontoDivisa ? 'Colaboración en Divisa (\$) (opcional)' : 'Abonado en Divisa (\$)',
                      hintText: '0,00',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => setState(() {
                        _abonoDivisa.text = formatearMonto(sinMontoDivisa ? (_abonoDivisaValor > 0 ? _abonoDivisaValor : 1) : _divisaAsignada);
                      }),
                      icon: const Icon(Icons.check_circle_outline),
                      label: Text(sinMontoDivisa ? 'Marcar colaboró' : 'Marcar pagado'),
                    ),
                  ),
                  TextFormField(
                    controller: _notaDivisa,
                    decoration: const InputDecoration(labelText: 'Nota o referencia de la divisa (opcional)'),
                  ),
                  const SizedBox(height: 20),
                ],
                if (mostrarBs) ...[
                  TextFormField(
                    controller: _montoBs,
                    keyboardType: TextInputType.number,
                    inputFormatters: const [MontoFormatter(centavos: true)],
                    validator: (valor) => _validarMontoCampo(valor),
                    decoration: const InputDecoration(
                      labelText: 'Monto esperado Bolívares (Bs) (opcional)',
                      hintText: '0,00',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _abonoBs,
                    keyboardType: TextInputType.number,
                    inputFormatters: const [MontoFormatter(centavos: true)],
                    validator: (valor) => _validarMontoCampo(valor),
                    decoration: InputDecoration(
                      labelText: sinMontoBs ? 'Colaboración en Bolívares (Bs) (opcional)' : 'Abonado en Bolívares (Bs)',
                      hintText: '0,00',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => setState(() {
                        _abonoBs.text = formatearMonto(sinMontoBs ? (_abonoBsValor > 0 ? _abonoBsValor : 1) : _bsAsignado);
                      }),
                      icon: const Icon(Icons.check_circle_outline),
                      label: Text(sinMontoBs ? 'Marcar colaboró' : 'Marcar pagado'),
                    ),
                  ),
                  TextFormField(
                    controller: _referenciaBs,
                    decoration: const InputDecoration(labelText: 'Referencia o últimos dígitos (opcional)'),
                  ),
                ],
                const SizedBox(height: 20),
                const Text(
                  'Meta individual opcional: inscripción, pasajes, transporte, '
                  'aportes o colaboraciones.',
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 8),
                if (mostrarDivisa)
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
                if (mostrarDivisa && mostrarBs) const SizedBox(height: 12),
                if (mostrarBs)
                  TextFormField(
                    controller: _metaBs,
                    keyboardType: TextInputType.number,
                    inputFormatters: const [MontoFormatter(centavos: true)],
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
                    'Divisa: abonado ${Atleta.monedaDivisa} ${formatearMonto(mostrarDivisa ? _abonoDivisaValor : 0)} / ${formatearMonto(mostrarDivisa ? _divisaAsignada : 0)} | '
                    'saldo ${Atleta.monedaDivisa} ${formatearMonto(mostrarDivisa ? ((_divisaAsignada - _abonoDivisaValor) < 0 ? 0 : (_divisaAsignada - _abonoDivisaValor)) : 0)}\n'
                    'Bs: abonado ${Atleta.monedaBs} ${formatearMonto(mostrarBs ? _abonoBsValor : 0)} / ${formatearMonto(mostrarBs ? _bsAsignado : 0)} | '
                    'saldo ${Atleta.monedaBs} ${formatearMonto(mostrarBs ? ((_bsAsignado - _abonoBsValor) < 0 ? 0 : (_bsAsignado - _abonoBsValor)) : 0)}\n'
                    'Estado: $_estadoActual',
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ],
              if (grupo.transporteActivo)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Transporte/Pasaje: activo para este grupo.',
                    style: TextStyle(fontSize: 13, color: Color(0xFFBDBDBD)),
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

    final grupo = _grupoSeleccionado;
    final notaDivisaTexto = _notaDivisa.text.trim();
    final referencia = _referenciaBs.text.trim();
    final notaGeneral = _nota.text.trim();
    final montoDivisa = grupo.pagosActivos && grupo.permiteDivisa ? _divisaAsignada : 0.0;
    final montoBs = grupo.pagosActivos && grupo.permiteBs ? _bsAsignado : 0.0;
    final metaDivisa = grupo.pagosActivos && grupo.permiteDivisa ? _metaOpcional(_metaDivisa.text) : null;
    final metaBs = grupo.pagosActivos && grupo.permiteBs ? _metaOpcional(_metaBs.text) : null;
    final abonoDivisa = grupo.pagosActivos && grupo.permiteDivisa ? _abonoDivisaValor : 0.0;
    final abonoBs = grupo.pagosActivos && grupo.permiteBs ? _abonoBsValor : 0.0;

    Navigator.of(context).pop(
      Atleta(
        id: widget.id,
        grupoId: _grupoId,
        nombre: _nombre.text.trim(),
        apellido: _apellido.text.trim(),
        cedula: _cedula.text.trim(),
        montoDivisa: montoDivisa,
        montoBs: montoBs,
        abonoDivisa: abonoDivisa,
        abonoBs: abonoBs,
        notaDivisa: notaDivisaTexto.isEmpty ? null : notaDivisaTexto,
        referenciaBs: referencia.isEmpty ? null : referencia,
        nota: grupo.notasActivas && notaGeneral.isNotEmpty ? notaGeneral : null,
        asistio: grupo.asistenciaActiva ? _asistio : false,
        metaDivisa: metaDivisa,
        metaBs: metaBs,
      ),
    );
  }
}

