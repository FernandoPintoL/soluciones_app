import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/ventas/venta_listado.dart';
import '../../services/comun/api_errors.dart';
import '../../services/impresora/impresora_service.dart';
import '../../services/ventas/ventas_service.dart';
import '../../widgets/ventas/etiquetas_venta.dart';

/// Detalle de una venta: cliente, totales, líneas y anulación.
class VentaDetalleScreen extends StatefulWidget {
  final int ventaId;

  const VentaDetalleScreen({super.key, required this.ventaId});

  @override
  State<VentaDetalleScreen> createState() => _VentaDetalleScreenState();
}

class _VentaDetalleScreenState extends State<VentaDetalleScreen> {
  VentaDetalle? _venta;
  bool _cargando = true;
  bool _anulando = false;
  bool _imprimiendo = false;
  String? _error;

  // Formatos del PDF que genera el backend
  static const _formatosPdf = [
    (codigo: 'TICKET_80', titulo: 'Ticket 80 mm', icono: Icons.receipt_long),
    (
      codigo: 'TICKET_58',
      titulo: 'Ticket 58 mm',
      icono: Icons.receipt_outlined,
    ),
    (codigo: 'A4', titulo: 'Hoja A4', icono: Icons.description_outlined),
  ];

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
      final v = await ventasService.getVenta(widget.ventaId);
      if (!mounted) return;
      setState(() => _venta = v);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _texto(e));
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  /// Manda el ticket directo a la impresora térmica de la tienda.
  Future<void> _imprimirEnTermica() async {
    setState(() => _imprimiendo = true);
    try {
      await impresoraService.imprimirVenta(widget.ventaId);
      _mensaje('Ticket enviado a la impresora');
    } catch (e) {
      _mensaje(_texto(e), error: true);
    } finally {
      if (mounted) setState(() => _imprimiendo = false);
    }
  }

  /// Elige el formato, descarga el PDF de la venta y lo abre con la app del teléfono.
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
      final ruta = await ventasService.descargarPdfVenta(
        widget.ventaId,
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
    final motivo = await showDialog<String>(
      context: context,
      builder: (_) => const _DialogoAnular(),
    );
    if (motivo == null) return;

    setState(() => _anulando = true);
    try {
      await ventasService.anularVenta(widget.ventaId, motivo);
      _mensaje(
        'Venta anulada. Se restauró el stock y se anularon los movimientos.',
      );
      await _cargar();
    } catch (e) {
      _mensaje(_texto(e), error: true);
    } finally {
      if (mounted) setState(() => _anulando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final venta = _venta;
    return Scaffold(
      appBar: AppBar(
        title: Text(venta == null ? 'Venta' : 'Venta ${venta.numero}'),
        actions: [
          IconButton(
            tooltip: 'Descargar PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: venta == null || _imprimiendo ? null : _imprimir,
          ),
          IconButton(
            tooltip: 'Imprimir ticket',
            icon: _imprimiendo
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.print_outlined),
            onPressed: venta == null || _imprimiendo
                ? null
                : _imprimirEnTermica,
          ),
          IconButton(
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh),
            onPressed: _cargando ? null : _cargar,
          ),
        ],
      ),
      body: _cargando && venta == null
          ? const Center(child: CircularProgressIndicator())
          : _error != null && venta == null
          ? _estadoError()
          : venta == null
          ? const SizedBox.shrink()
          : _contenido(venta),
      bottomNavigationBar: venta == null || venta.anulada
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
                  label: const Text('Anular venta'),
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

  Widget _contenido(VentaDetalle v) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (v.anulada) _bannerAnulada(),
        _cabecera(v),
        const SizedBox(height: 16),
        _seccionProductos(v),
        const SizedBox(height: 16),
        _seccionTotales(v),
      ],
    );
  }

  /// Aviso de venta anulada, con icono para que se distinga de un texto cualquiera.
  Widget _bannerAnulada() {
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
              'Esta venta fue anulada',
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

  /// Cliente, estados con color y datos de la venta en filas etiqueta/valor.
  Widget _cabecera(VentaDetalle v) {
    final theme = Theme.of(context);
    final colores = theme.colorScheme;
    final sinCliente = v.clienteNombre.isEmpty;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              sinCliente ? 'Sin cliente' : v.clienteNombre,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                fontStyle: sinCliente ? FontStyle.italic : null,
                color: sinCliente ? colores.onSurfaceVariant : null,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                EtiquetaEstado(
                  texto: textoEstadoDocumento(
                    v.estadoDocumentoNombre,
                    v.estadoDocumentoCodigo,
                  ),
                  color: colorEstadoDocumento(
                    context,
                    v.estadoDocumentoCodigo,
                    v.estadoDocumentoColor,
                  ),
                ),
                // Una venta anulada no muestra estado de pago
                if (!v.anulada)
                  EtiquetaEstado(
                    texto: textoEstadoPago(v.estadoPago),
                    color: colorEstadoPago(context, v.estadoPago),
                  ),
              ],
            ),
            const Divider(height: 24),
            _dato(
              Icons.calendar_today_outlined,
              'Fecha',
              formatearFechaHoraVenta(v.fecha, v.createdAt),
            ),
            _dato(
              Icons.payments_outlined,
              'Pago',
              v.tipoPagoNombre.isEmpty ? '—' : v.tipoPagoNombre,
            ),
            if (v.clienteNit != null && v.clienteNit!.isNotEmpty)
              _dato(
                Icons.badge_outlined,
                'NIT',
                v.clienteNit!,
                // Mantener presionado para copiar el NIT (para facturas)
                onLongPress: () => _copiar(v.clienteNit!, 'NIT copiado'),
              ),
            if (v.clienteTelefono != null && v.clienteTelefono!.isNotEmpty)
              _dato(
                Icons.phone_outlined,
                'Teléfono',
                v.clienteTelefono!,
                onTap: () => _llamar(v.clienteTelefono!),
              ),
            if (v.observaciones.isNotEmpty)
              _bloqueObservaciones(v.observaciones),
          ],
        ),
      ),
    );
  }

  /// Fila con icono, etiqueta fija y valor. Si tiene [onTap] o [onLongPress],
  /// el valor se marca como accionable (subrayado e icono a la derecha).
  Widget _dato(
    IconData icono,
    String etiqueta,
    String valor, {
    VoidCallback? onTap,
    VoidCallback? onLongPress,
  }) {
    final theme = Theme.of(context);
    final colores = theme.colorScheme;
    final accionable = onTap != null || onLongPress != null;
    final fila = Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, size: 18, color: colores.onSurfaceVariant),
          const SizedBox(width: 12),
          SizedBox(
            width: 92,
            child: Text(
              etiqueta,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colores.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              valor,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: accionable ? colores.primary : null,
                decoration: accionable ? TextDecoration.underline : null,
                decorationColor: colores.primary,
              ),
            ),
          ),
          if (onTap != null)
            Icon(Icons.call_outlined, size: 18, color: colores.primary),
        ],
      ),
    );
    if (!accionable) return fila;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      onLongPress: onLongPress,
      child: fila,
    );
  }

  /// Observaciones en un bloque propio con texto seleccionable.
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
          Row(
            children: [
              Icon(
                Icons.notes_outlined,
                size: 18,
                color: colores.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Text(
                'Observaciones',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colores.onSurfaceVariant,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SelectableText(texto, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }

  /// Llama al número del cliente con el marcador del teléfono.
  Future<void> _llamar(String telefono) async {
    // Se dejan solo dígitos y el "+" para que el marcador lo entienda
    final numero = telefono.replaceAll(RegExp(r'[^0-9+]'), '');
    if (numero.isEmpty) {
      _mensaje('El número no es válido', error: true);
      return;
    }
    try {
      final abierto = await launchUrl(Uri(scheme: 'tel', path: numero));
      if (!abierto) _mensaje('No se pudo abrir el marcador', error: true);
    } catch (_) {
      _mensaje('No se pudo abrir el marcador', error: true);
    }
  }

  Future<void> _copiar(String texto, String aviso) async {
    await Clipboard.setData(ClipboardData(text: texto));
    _mensaje(aviso);
  }

  /// Productos con cantidad, precio y subtotal alineados, y un contador de ítems.
  Widget _seccionProductos(VentaDetalle v) {
    final theme = Theme.of(context);
    final n = v.lineas.length;
    final filas = <Widget>[];
    for (var i = 0; i < v.lineas.length; i++) {
      if (i > 0) filas.add(const Divider(height: 16));
      filas.add(_lineaProducto(v.lineas[i]));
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
                    'Productos',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  n == 1 ? '1 ítem' : '$n ítems',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (filas.isEmpty)
              Text(
                'Sin productos',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else
              ...filas,
          ],
        ),
      ),
    );
  }

  Widget _lineaProducto(VentaLinea l) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            l.producto,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              'Bs ${l.subtotal.toStringAsFixed(2)}',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              '${l.cantidad.toStringAsFixed(0)} × Bs ${l.precioUnitario.toStringAsFixed(2)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Subtotal y descuento, con el total destacado en un bloque propio.
  Widget _seccionTotales(VentaDetalle v) {
    final colores = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _filaTotal('Subtotal', v.subtotal),
            if (v.descuento > 0) _filaTotal('Descuento', -v.descuento),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: colores.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: _filaTotal(
                'Total',
                v.total,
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

/// Pide el motivo de anulación. El controlador vive en su propio State.
class _DialogoAnular extends StatefulWidget {
  const _DialogoAnular();

  @override
  State<_DialogoAnular> createState() => _DialogoAnularState();
}

class _DialogoAnularState extends State<_DialogoAnular> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _confirmar() {
    final motivo = _ctrl.text.trim();
    Navigator.pop(context, motivo.isEmpty ? 'Anulada desde la app' : motivo);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Anular venta'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Se restaurará el stock y se anularán los movimientos de caja.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            autofocus: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _confirmar(),
            decoration: const InputDecoration(labelText: 'Motivo (opcional)'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
          onPressed: _confirmar,
          child: const Text('Anular'),
        ),
      ],
    );
  }
}
