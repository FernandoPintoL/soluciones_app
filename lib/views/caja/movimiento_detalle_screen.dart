import 'package:flutter/material.dart';

import 'package:open_filex/open_filex.dart';

import '../../models/caja/movimiento_detalle.dart';
import '../../models/ventas/venta_listado.dart';
import '../../services/comun/api_errors.dart';
import '../../services/caja/movimientos_service.dart';
import '../../widgets/ventas/etiquetas_venta.dart';

/// Detalle de un egreso (esIngreso = false) o ingreso (esIngreso = true):
/// cabecera, líneas con cómo se pagó o cobró, totales y anulación.
class MovimientoDetalleScreen extends StatefulWidget {
  final bool esIngreso;
  final int id;

  const MovimientoDetalleScreen({
    super.key,
    required this.esIngreso,
    required this.id,
  });

  @override
  State<MovimientoDetalleScreen> createState() =>
      _MovimientoDetalleScreenState();
}

class _MovimientoDetalleScreenState extends State<MovimientoDetalleScreen> {
  MovimientoDetalle? _mov;
  bool _cargando = true;
  bool _anulando = false;
  bool _imprimiendo = false;

  // Formatos del PDF que genera el backend (mismos que en ventas)
  static const _formatosPdf = [
    (codigo: 'TICKET_80', titulo: 'Ticket 80 mm', icono: Icons.receipt_long),
    (
      codigo: 'TICKET_58',
      titulo: 'Ticket 58 mm',
      icono: Icons.receipt_outlined,
    ),
    (codigo: 'A4', titulo: 'Hoja A4', icono: Icons.description_outlined),
  ];
  String? _error;

  String get _capital => widget.esIngreso ? 'Ingreso' : 'Egreso';
  String get _minuscula => widget.esIngreso ? 'ingreso' : 'egreso';

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final m = await movimientosService.getMovimiento(
        ingreso: widget.esIngreso,
        id: widget.id,
      );
      if (!mounted) return;
      setState(() => _mov = m);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _texto(e));
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  /// Elige el formato, descarga el PDF y lo abre con la app del teléfono.
  Future<void> _imprimir() async {
    final formato = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Descargar PDF en formato',
                  style: Theme.of(ctx).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
            ),
            for (final f in _formatosPdf)
              ListTile(
                leading: Icon(f.icono),
                title: Text(f.titulo),
                onTap: () => Navigator.pop(ctx, f.codigo),
              ),
          ],
        ),
      ),
    );
    if (formato == null) return;

    setState(() => _imprimiendo = true);
    try {
      final ruta = await movimientosService.descargarPdfMovimiento(
        ingreso: widget.esIngreso,
        id: widget.id,
        formato: formato,
      );
      final resultado = await OpenFilex.open(ruta);
      if (resultado.type != ResultType.done) {
        _mensaje(
          'No hay una app para abrir el PDF. Se guardó en: $ruta',
          error: true,
        );
      }
    } catch (e) {
      _mensaje(_texto(e), error: true);
    } finally {
      if (mounted) setState(() => _imprimiendo = false);
    }
  }

  Future<void> _anular() async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Anular $_minuscula'),
        content: Text(
          'Se eliminarán los movimientos de caja de este $_minuscula. '
          'Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Anular'),
          ),
        ],
      ),
    );
    if (confirmado != true) return;

    setState(() => _anulando = true);
    try {
      await movimientosService.anularMovimiento(
        ingreso: widget.esIngreso,
        id: widget.id,
      );
      _mensaje('$_capital anulado');
      await _cargar();
    } catch (e) {
      _mensaje(_texto(e), error: true);
    } finally {
      if (mounted) setState(() => _anulando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mov = _mov;
    return Scaffold(
      appBar: AppBar(
        title: Text(mov == null ? _capital : '$_capital ${mov.numero}'),
        actions: [
          IconButton(
            tooltip: 'Descargar PDF',
            icon: _imprimiendo
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.print_outlined),
            onPressed: mov == null || _imprimiendo ? null : _imprimir,
          ),
          IconButton(
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh),
            onPressed: _cargando ? null : _cargar,
          ),
        ],
      ),
      body: _cargando && mov == null
          ? const Center(child: CircularProgressIndicator())
          : _error != null && mov == null
          ? _estadoError()
          : mov == null
          ? const SizedBox.shrink()
          : _contenido(mov),
      bottomNavigationBar: mov == null || mov.anulado
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.error,
                    foregroundColor: Theme.of(context).colorScheme.onError,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: _anulando ? null : _anular,
                  icon: _anulando
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.block),
                  label: Text('Anular $_minuscula'),
                ),
              ),
            ),
    );
  }

  Widget _estadoError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _cargar,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _contenido(MovimientoDetalle m) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (m.anulado) _bannerAnulado(),
        _cabecera(m),
        const SizedBox(height: 16),
        _seccionLineas(m),
        const SizedBox(height: 16),
        _seccionTotales(m),
      ],
    );
  }

  Widget _bannerAnulado() {
    final theme = Theme.of(context);
    final colores = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colores.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.block, color: colores.onErrorContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '$_capital anulado',
              style: theme.textTheme.titleSmall?.copyWith(
                color: colores.onErrorContainer,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cabecera(MovimientoDetalle m) {
    final theme = Theme.of(context);
    final sinDescripcion = m.descripcion.isEmpty;
    final titulo = !sinDescripcion
        ? m.descripcion
        : (m.tipoOperacionNombre.isNotEmpty
              ? m.tipoOperacionNombre
              : 'Sin descripción');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titulo,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            EtiquetaEstado(
              texto: textoEstadoDocumento(
                m.estadoDocumentoNombre,
                m.estadoDocumentoCodigo,
              ),
              color: colorEstadoDocumento(
                context,
                m.estadoDocumentoCodigo,
                m.estadoDocumentoColor,
              ),
            ),
            const Divider(height: 24),
            _dato(
              Icons.calendar_today_outlined,
              'Fecha',
              formatearFechaHoraVenta(m.fecha, m.createdAt),
            ),
            if (m.tipoOperacionNombre.isNotEmpty)
              _dato(Icons.category_outlined, 'Tipo', m.tipoOperacionNombre),
            if (m.usuarioNombre.isNotEmpty)
              _dato(Icons.person_outline, 'Registró', m.usuarioNombre),
            if (m.observaciones.isNotEmpty)
              _bloqueObservaciones(m.observaciones),
          ],
        ),
      ),
    );
  }

  Widget _dato(IconData icono, String etiqueta, String valor) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, size: 18, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 12),
          SizedBox(
            width: 92,
            child: Text(
              etiqueta,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(valor, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }

  Widget _bloqueObservaciones(String texto) {
    final theme = Theme.of(context);
    final colores = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colores.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Observaciones',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colores.onSurfaceVariant,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          SelectableText(texto, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }

  /// Cada línea: concepto y subtotal, con el desglose de efectivo y transferencia.
  Widget _seccionLineas(MovimientoDetalle m) {
    final theme = Theme.of(context);
    final colores = theme.colorScheme;
    final filas = <Widget>[];
    for (var i = 0; i < m.lineas.length; i++) {
      if (i > 0) filas.add(const Divider(height: 16));
      filas.add(_linea(m.lineas[i]));
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Detalle',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  m.lineas.length == 1
                      ? '1 línea'
                      : '${m.lineas.length} líneas',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colores.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (filas.isEmpty)
              Text(
                'Sin detalle',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colores.onSurfaceVariant,
                ),
              )
            else
              ...filas,
          ],
        ),
      ),
    );
  }

  Widget _linea(LineaMovimiento l) {
    final theme = Theme.of(context);
    final colores = theme.colorScheme;
    final pagos = <String>[
      if (l.montoEfectivo > 0)
        'Efectivo Bs ${l.montoEfectivo.toStringAsFixed(2)}',
      if (l.montoTransferencia > 0)
        'Transferencia Bs ${l.montoTransferencia.toStringAsFixed(2)}',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.concepto,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (l.tipoOperacion.isNotEmpty)
                    Text(
                      l.tipoOperacion,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colores.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              'Bs ${l.subtotal.toStringAsFixed(2)}',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        if (pagos.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              pagos.join('  ·  '),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colores.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }

  Widget _seccionTotales(MovimientoDetalle m) {
    final colores = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _filaTotal('Subtotal', m.subtotal),
            if (m.descuento > 0) _filaTotal('Descuento', -m.descuento),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: colores.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: _filaTotal(
                'Total',
                m.total,
                destacado: true,
                color: colores.onPrimaryContainer,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filaTotal(
    String etiqueta,
    double valor, {
    bool destacado = false,
    Color? color,
  }) {
    final theme = Theme.of(context);
    final estilo =
        (destacado ? theme.textTheme.titleMedium : theme.textTheme.bodyMedium)
            ?.copyWith(
              fontWeight: destacado ? FontWeight.bold : FontWeight.normal,
              color: color,
            );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(etiqueta, style: estilo),
          Text('Bs ${valor.toStringAsFixed(2)}', style: estilo),
        ],
      ),
    );
  }

  void _mensaje(String texto, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(texto),
        backgroundColor: error ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  String _texto(Object e) => e is ApiException
      ? e.message
      : e.toString().replaceFirst('Exception: ', '');
}
