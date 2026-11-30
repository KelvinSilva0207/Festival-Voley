import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/atleta.dart';
import '../models/grupo.dart';
import '../services/storage_service.dart';
import '../utils/cedula.dart';
import '../utils/cedula_formatter.dart';
import '../utils/monto.dart';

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

  late final Future<StorageService> _storageFuture;
  StorageService? _storage;
  List<Grupo> _grupos = const <Grupo>[];
  List<Atleta> _atletas = const <Atleta>[];
  String _filtro = _todos;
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
    final atletas = _atletasDelGrupo;
    if (_filtro == _todos) return atletas;
    return atletas.where((a) => a.estadoPago == _filtro).toList();
  }

  int _cantidad(String estado) {
    final atletas = _atletasDelGrupo;
    if (estado == _todos) return atletas.length;
    return atletas.where((a) => a.estadoPago == estado).length;
  }

  Grupo? get _grupoActual {
    final encontrados = _grupos.where((g) => g.id == widget.grupoId);
    return encontrados.isEmpty ? null : encontrados.first;
  }

  double get _montoInscripcionGrupo =>
      _grupoActual?.montoInscripcionDefecto ??
      Grupo.montoInscripcionDefectoPorDefecto;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.nombreGrupo),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'Editar monto de inscripción del grupo',
            onPressed: _configurarMontoTotal,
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
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF12352A),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.local_offer,
                                color: Color(0xFFD4AF37),
                                size: 22,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Inscripción: Bs ${formatearMonto(_montoInscripcionGrupo)}',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: _configurarMontoTotal,
                                icon: const Icon(Icons.edit, size: 18),
                                label: const Text('Editar'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _construirChip(_todos, 'Todos', const Color(0xFF2ECC71)),
                            _construirChip(
                              _solvente,
                              'Solventes',
                              const Color(0xFF2ECC71),
                            ),
                            _construirChip(
                              _parcial,
                              'Parciales',
                              const Color(0xFFFFB300),
                            ),
                            _construirChip(
                              _pendiente,
                              'Pendientes',
                              const Color(0xFFE57373),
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
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  8,
                                  16,
                                  100,
                                ),
                                itemCount: _atletasFiltrados.length,
                                itemBuilder: (context, index) {
                                  final atleta = _atletasFiltrados[index];
                                  return _AtletaCard(
                                    atleta: atleta,
                                    onEditar: () =>
                                        _abrirFormulario(atleta: atleta),
                                    onCambiarMonto:
                                        ({montoDivisa, montoTransferencia}) =>
                                            _cambiarMonto(
                                      atleta,
                                      montoDivisa: montoDivisa,
                                      montoTransferencia: montoTransferencia,
                                    ),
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

  Widget _construirChip(String valor, String etiqueta, Color color) {
    final seleccionado = _filtro == valor;
    return ChoiceChip(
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

  Future<void> _cambiarMonto(
    Atleta atleta, {
    double? montoDivisa,
    double? montoTransferencia,
  }) {
    return _ejecutar(
      () => _storage!.actualizarMontos(
        atleta.id,
        montoDivisa: montoDivisa,
        montoTransferencia: montoTransferencia,
      ),
    );
  }

  Future<void> _configurarMontoTotal() async {
    if (!mounted) return;
    final monto = await _pedirMonto(
      context,
      titulo: 'Monto de inscripción del grupo',
      valorInicial: _montoInscripcionGrupo,
      obligatorio: true,
      soloPositivo: true,
    );
    if (monto == null || !mounted) return;
    await _ejecutar(
      () => _storage!.actualizarMontoInscripcionGrupo(widget.grupoId, monto),
      mensaje: 'Monto del grupo actualizado',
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

  Future<void> _abrirFormulario({Atleta? atleta}) async {
    final id = atleta?.id ?? _nuevoIdAtleta();
    final montoTotalInicial =
        atleta?.montoTotalInscripcion ?? _montoInscripcionGrupo;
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
        grupoIdInicial: atleta?.grupoId ?? widget.grupoId,
        montoTotalInicial: montoTotalInicial,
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
    final buffer = StringBuffer()
      ..writeln('Resumen Festival Voley - ${widget.nombreGrupo}')
      ..writeln();

    if (atletas.isEmpty) {
      buffer.writeln('No hay atletas inscritos en este grupo.');
    } else {
      for (var i = 0; i < atletas.length; i++) {
        final atleta = atletas[i];
        buffer.writeln(
          '${i + 1}. ${atleta.nombre} ${atleta.apellido} - '
          'CI ${atleta.cedulaFormateada} - '
          'Estado: ${_estadoParaExportar(atleta)}',
        );
        buffer.writeln(
          '   Divisa: Bs ${formatearMonto(atleta.montoDivisa)} | '
          'Transferencia/Pago Móvil: Bs '
          '${formatearMonto(atleta.montoTransferencia)} | '
          'Pagado: Bs ${formatearMonto(atleta.totalPagado)} / '
          'Total: Bs ${formatearMonto(atleta.montoTotalInscripcion)}',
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
      return 'Parcial (faltan Bs ${formatearMonto(atleta.saldoPendiente)})';
    default:
      return 'Sin pagar';
  }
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

String? _validarCedula(String? valor) {
  final digitos = (valor ?? '').replaceAll(RegExp(r'\D'), '');
  if (digitos.isEmpty) return 'La cédula es obligatoria';
  return null;
}

String? _validarMontoCampo(
  String? valor, {
  bool obligatorio = false,
  bool soloPositivo = false,
}) {
  final texto = valor?.trim() ?? '';
  if (texto.isEmpty) {
    return obligatorio ? 'Ingresa un monto' : null;
  }
  final monto = parsearMonto(texto);
  if (monto == null || !monto.isFinite) return 'Monto inválido';
  if (monto < 0) return 'No puede ser negativo';
  if (soloPositivo && monto <= 0) return 'Debe ser mayor que cero';
  return null;
}

double _montoOZero(String? valor) => parsearMonto(valor ?? '') ?? 0.0;

String _textoResumenPago(double pagado, double saldo) {
  if (pagado <= 0) return 'Aún no hay abonos';
  if (saldo > 0) return 'Faltan Bs ${formatearMonto(saldo)}';
  return 'Inscripción cubierta';
}

Future<double?> _pedirMonto(
  BuildContext context, {
  required String titulo,
  required double valorInicial,
  bool obligatorio = false,
  bool soloPositivo = false,
  double? montoTotal,
  double? otroMonto,
}) {
  return showDialog<double>(
    context: context,
    builder: (_) => _MontoDialog(
      titulo: titulo,
      valorInicial: valorInicial,
      obligatorio: obligatorio,
      soloPositivo: soloPositivo,
      montoTotal: montoTotal,
      otroMonto: otroMonto,
    ),
  );
}

class _AtletaCard extends StatelessWidget {
  const _AtletaCard({
    required this.atleta,
    required this.onEditar,
    required this.onCambiarMonto,
  });

  final Atleta atleta;
  final VoidCallback onEditar;
  final void Function({double? montoDivisa, double? montoTransferencia})
  onCambiarMonto;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final estado = atleta.estadoPago;
    final color = _colorEstado(estado);
    final inicial = atleta.nombre.isEmpty ? '?' : atleta.nombre[0].toUpperCase();

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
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
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Cédula: ${atleta.cedulaFormateada}',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              trailing: IconButton(
                icon: const Icon(Icons.edit),
                tooltip: 'Editar atleta',
                onPressed: onEditar,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: color),
              ),
              child: Text(
                _etiquetaEstado(estado),
                style: TextStyle(
                  color: color,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Bs ${formatearMonto(atleta.totalPagado)} / '
                        'Bs ${formatearMonto(atleta.montoTotalInscripcion)}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${(atleta.progresoPago * 100).round()}%',
                        style: const TextStyle(
                          color: Color(0xFF2ECC71),
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: atleta.progresoPago,
                    minHeight: 8,
                  ),
                  if (atleta.saldoPendiente > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        'Faltan Bs ${formatearMonto(atleta.saldoPendiente)}',
                        style: const TextStyle(
                          color: Color(0xFFFFB300),
                          fontSize: 15,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const Divider(height: 12),
            _construirFilaPago(
              context,
              titulo: 'Divisa',
              monto: atleta.montoDivisa,
              detalle: atleta.notaDivisa,
              onEditarMonto: () async {
                final monto = await _pedirMonto(
                  context,
                  titulo: 'Monto en divisa',
                  valorInicial: atleta.montoDivisa,
                  montoTotal: atleta.montoTotalInscripcion,
                  otroMonto: atleta.montoTransferencia,
                );
                if (monto != null) onCambiarMonto(montoDivisa: monto);
              },
            ),
            _construirFilaPago(
              context,
              titulo: 'Pago Móvil / Transf.',
              monto: atleta.montoTransferencia,
              detalle: atleta.referenciaBs,
              onEditarMonto: () async {
                final monto = await _pedirMonto(
                  context,
                  titulo: 'Monto por transferencia / pago móvil',
                  valorInicial: atleta.montoTransferencia,
                  montoTotal: atleta.montoTotalInscripcion,
                  otroMonto: atleta.montoDivisa,
                );
                if (monto != null) {
                  onCambiarMonto(montoTransferencia: monto);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _construirFilaPago(
    BuildContext context, {
    required String titulo,
    required double monto,
    String? detalle,
    required VoidCallback onEditarMonto,
  }) {
    final detalleLimpio = detalle?.trim() ?? '';
    final subtitulo = detalleLimpio.isEmpty
        ? 'Bs ${formatearMonto(monto)}'
        : 'Bs ${formatearMonto(monto)} • $detalleLimpio';

    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(
        titulo,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(subtitulo, style: const TextStyle(fontSize: 15)),
      trailing: TextButton.icon(
        onPressed: onEditarMonto,
        icon: const Icon(Icons.edit, size: 18),
        label: const Text('Monto'),
      ),
    );
  }
}

class _AtletaSheet extends StatefulWidget {
  const _AtletaSheet({
    required this.id,
    required this.grupos,
    required this.grupoIdInicial,
    required this.montoTotalInicial,
    this.atleta,
  });

  final String id;
  final List<Grupo> grupos;
  final String grupoIdInicial;
  final double montoTotalInicial;
  final Atleta? atleta;

  @override
  State<_AtletaSheet> createState() => _AtletaSheetState();
}

class _AtletaSheetState extends State<_AtletaSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombre;
  late final TextEditingController _apellido;
  late final TextEditingController _cedula;
  late final TextEditingController _montoTotal;
  late final TextEditingController _montoDivisa;
  late final TextEditingController _montoTransferencia;
  late final TextEditingController _notaDivisa;
  late final TextEditingController _referenciaBs;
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
    _montoTotal = TextEditingController(
      text: formatearMonto(
        atleta?.montoTotalInscripcion ?? widget.montoTotalInicial,
      ),
    );
    _montoDivisa = TextEditingController(
      text: _textoMontoInicial(atleta?.montoDivisa ?? 0.0),
    );
    _montoTransferencia = TextEditingController(
      text: _textoMontoInicial(atleta?.montoTransferencia ?? 0.0),
    );
    _notaDivisa = TextEditingController(text: atleta?.notaDivisa ?? '');
    _referenciaBs = TextEditingController(text: atleta?.referenciaBs ?? '');
    _grupoId = atleta?.grupoId ?? widget.grupoIdInicial;
  }

  @override
  void dispose() {
    _nombre.dispose();
    _apellido.dispose();
    _cedula.dispose();
    _montoTotal.dispose();
    _montoDivisa.dispose();
    _montoTransferencia.dispose();
    _notaDivisa.dispose();
    _referenciaBs.dispose();
    super.dispose();
  }

  String _textoMontoInicial(double monto) =>
      monto == 0 ? '' : formatearMonto(monto);

  @override
  Widget build(BuildContext context) {
    final esEdicion = widget.atleta != null;
    final total = _montoOZero(_montoTotal.text);
    final pagado =
        _montoOZero(_montoDivisa.text) + _montoOZero(_montoTransferencia.text);
    final saldo = (total - pagado) > 0 ? total - pagado : 0.0;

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
                validator: _validarCedula,
                decoration: const InputDecoration(labelText: 'Cédula'),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _montoTotal,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [MontoFormatter()],
                validator: (valor) => _validarMontoCampo(
                  valor,
                  obligatorio: true,
                  soloPositivo: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Monto total de inscripción (Bs)',
                  hintText: '10.00',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _montoDivisa,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [MontoFormatter()],
                validator: (valor) => _validarMontoCampo(valor),
                decoration: const InputDecoration(
                  labelText: 'Monto pagado en divisa (Bs)',
                  hintText: '0.00',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _notaDivisa,
                decoration: const InputDecoration(
                  labelText: 'Nota Divisa (opcional)',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _montoTransferencia,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [MontoFormatter()],
                validator: (valor) => _validarMontoCampo(valor),
                decoration: const InputDecoration(
                  labelText: 'Monto pagado por transferencia / pago móvil (Bs)',
                  hintText: '0.00',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _referenciaBs,
                decoration: const InputDecoration(
                  labelText: 'Referencia / últimos dígitos (opcional)',
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF12352A),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Pagado: Bs ${formatearMonto(pagado)} de '
                  'Bs ${formatearMonto(total)}\n'
                  '${_textoResumenPago(pagado, saldo)}',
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

  void _guardar() {
    if (!_formKey.currentState!.validate()) return;

    final nota = _notaDivisa.text.trim();
    final referencia = _referenciaBs.text.trim();

    Navigator.of(context).pop(
      Atleta(
        id: widget.id,
        grupoId: _grupoId,
        nombre: _nombre.text.trim(),
        apellido: _apellido.text.trim(),
        cedula: _cedula.text.trim(),
        montoDivisa: _montoOZero(_montoDivisa.text),
        montoTransferencia: _montoOZero(_montoTransferencia.text),
        montoTotalInscripcion: _montoOZero(_montoTotal.text),
        notaDivisa: nota.isEmpty ? null : nota,
        referenciaBs: referencia.isEmpty ? null : referencia,
      ),
    );
  }
}

class _MontoDialog extends StatefulWidget {
  const _MontoDialog({
    required this.titulo,
    required this.valorInicial,
    required this.obligatorio,
    required this.soloPositivo,
    this.montoTotal,
    this.otroMonto,
  });

  final String titulo;
  final double valorInicial;
  final bool obligatorio;
  final bool soloPositivo;
  final double? montoTotal;
  final double? otroMonto;

  @override
  State<_MontoDialog> createState() => _MontoDialogState();
}

class _MontoDialogState extends State<_MontoDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.valorInicial == 0
          ? ''
          : formatearMonto(widget.valorInicial),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _confirmar() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(_montoOZero(_controller.text));
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.montoTotal ?? 0.0;
    final acumulado = _montoOZero(_controller.text) + (widget.otroMonto ?? 0.0);
    final saldo = (total - acumulado) > 0 ? total - acumulado : 0.0;

    return AlertDialog(
      title: Text(widget.titulo),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _controller,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: const [MontoFormatter()],
              validator: (valor) => _validarMontoCampo(
                valor,
                obligatorio: widget.obligatorio,
                soloPositivo: widget.soloPositivo,
              ),
              decoration: const InputDecoration(
                labelText: 'Monto (Bs)',
                hintText: '0.00',
              ),
              onChanged: widget.montoTotal == null ? null : (_) => setState(() {}),
              onFieldSubmitted: (_) => _confirmar(),
            ),
            if (widget.montoTotal != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF12352A),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Acumulado: Bs ${formatearMonto(acumulado)} de '
                  'Bs ${formatearMonto(total)}\n'
                  '${_textoResumenPago(acumulado, saldo)}',
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _confirmar, child: const Text('Guardar')),
      ],
    );
  }
}
