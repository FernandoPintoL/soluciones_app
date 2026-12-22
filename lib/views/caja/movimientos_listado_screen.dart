import 'dart:async';

import 'package:flutter/material.dart';

import '../../config/colores_app.dart';
import '../../models/caja/movimiento_listado.dart';
import '../../models/ventas/venta_listado.dart';
import '../../services/comun/api_errors.dart';
import '../../services/caja/movimientos_service.dart';
import '../../widgets/comun/app_drawer.dart';
import '../../widgets/ventas/etiquetas_venta.dart';
import 'movimiento_caja_screen.dart';
import 'movimiento_detalle_screen.dart';

/// Listado de egresos (esIngreso = false) o ingresos (esIngreso = true) de caja.
/// Por defecto muestra los del día; con texto de búsqueda se busca en todas las fechas.
/// Scroll infinito y botón para registrar uno nuevo.
class MovimientosListadoScreen extends StatefulWidget {
  final bool esIngreso;

  const MovimientosListadoScreen({super.key, required this.esIngreso});

  @override
  State<MovimientosListadoScreen> createState() =>
      _MovimientosListadoScreenState();
}

class _MovimientosListadoScreenState extends State<MovimientosListadoScreen> {
  final _buscarCtrl = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;

  final List<MovimientoListado> _items = [];
  int _pagina = 0;
  bool _hayMas = true;
  bool _cargando = false;
  int _req = 0;
  String? _error;

  String _search = '';
  bool _soloHoy = true;

  String get _titulo => widget.esIngreso ? 'Ingresos' : 'Egresos';

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _recargar();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _buscarCtrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onBuscarChanged(String valor) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      final texto = valor.trim();
      if (texto != _search) {
        _search = texto;
        _recargar();
      }
    });
  }

  /// Vuelve a la primera página con los filtros actuales.
  Future<void> _recargar() async {
    final req = ++_req;
    setState(() {
      _items.clear();
      _pagina = 0;
      _hayMas = true;
      _cargando = false;
      _error = null;
    });
    await _cargarPagina(req);
  }

  Future<void> _cargarPagina(int req) async {
    if (_cargando || !_hayMas) return;
    setState(() => _cargando = true);
    try {
      final siguiente = _pagina + 1;
      final filtrarHoy = _soloHoy && _search.isEmpty;
      final hoy = _iso(DateTime.now());
      final r = await movimientosService.listarMovimientos(
        ingreso: widget.esIngreso,
        page: siguiente,
        search: _search,
        fechaDesde: filtrarHoy ? hoy : null,
        fechaHasta: filtrarHoy ? hoy : null,
      );
      if (!mounted || req != _req) return;
      setState(() {
        _items.addAll(r.items);
        _pagina = siguiente;
        _hayMas = r.hasMore;
      });
    } catch (e) {
      if (mounted && req == _req) setState(() => _error = _texto(e));
    } finally {
      if (mounted && req == _req) {
        setState(() => _cargando = false);
        WidgetsBinding.instance.addPostFrameCallback((_) => _onScroll());
      }
    }
  }

  void _onScroll() {
    if (!mounted || !_scroll.hasClients) return;
    final pos = _scroll.position;
    if (pos.extentAfter < 300 || pos.maxScrollExtent == 0) {
      _cargarPagina(_req);
    }
  }

  /// Abre el detalle; al volver se recarga el listado (puede haberse anulado).
  Future<void> _abrirDetalle(MovimientoListado m) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            MovimientoDetalleScreen(esIngreso: widget.esIngreso, id: m.id),
      ),
    );
    if (mounted) _recargar();
  }

  Future<void> _registrar() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MovimientoCajaScreen(esIngreso: widget.esIngreso),
      ),
    );
    if (mounted) _recargar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_titulo)),
      drawer: AppDrawer(
        currentRoute: widget.esIngreso ? 'ingresos' : 'egresos',
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _registrar,
        icon: const Icon(Icons.add),
        label: Text(
          widget.esIngreso ? 'Registrar ingreso' : 'Registrar egreso',
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _buscarCtrl,
              builder: (context, valor, _) => TextField(
                controller: _buscarCtrl,
                onChanged: _onBuscarChanged,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Número o descripción',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: valor.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Limpiar',
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _buscarCtrl.clear();
                            _onBuscarChanged('');
                          },
                        ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Hoy'),
                  selected: _soloHoy,
                  onSelected: (_) {
                    if (_soloHoy) return;
                    setState(() => _soloHoy = true);
                    _recargar();
                  },
                ),
                ChoiceChip(
                  label: const Text('Todas las fechas'),
                  selected: !_soloHoy,
                  onSelected: (_) {
                    if (!_soloHoy) return;
                    setState(() => _soloHoy = false);
                    _recargar();
                  },
                ),
              ],
            ),
          ),
          Expanded(child: _listado()),
        ],
      ),
    );
  }

  Widget _listado() {
    if (_items.isEmpty) {
      if (_cargando) return const Center(child: CircularProgressIndicator());
      if (_error != null) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _recargar,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        );
      }
      final mensaje = _search.isNotEmpty
          ? 'Sin resultados para "$_search"'
          : _soloHoy
          ? 'No hay ${_titulo.toLowerCase()} registrados hoy'
          : 'No hay ${_titulo.toLowerCase()} con estos filtros';
      return Center(
        child: Text(
          mensaje,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    final conPie = _cargando || _hayMas;
    return RefreshIndicator(
      onRefresh: _recargar,
      child: ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 96),
        itemCount: _items.length + (conPie ? 1 : 0),
        itemBuilder: (_, i) {
          if (i >= _items.length) {
            // Carga automática al llegar al final; el botón es respaldo
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: _cargando
                    ? const CircularProgressIndicator(strokeWidth: 2)
                    : TextButton.icon(
                        onPressed: () => _cargarPagina(_req),
                        icon: const Icon(Icons.expand_more),
                        label: const Text('Cargar más'),
                      ),
              ),
            );
          }
          return _tarjeta(_items[i]);
        },
      ),
    );
  }

  Widget _tarjeta(MovimientoListado m) {
    final theme = Theme.of(context);
    final estado = AppColores.estado(context);
    final colorMonto = widget.esIngreso ? estado.verde : estado.rojo;
    final signo = widget.esIngreso ? '+' : '-';
    final descripcion = m.descripcion.isNotEmpty
        ? m.descripcion
        : (m.tipoOperacionNombre.isNotEmpty
              ? m.tipoOperacionNombre
              : 'Sin descripción');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _abrirDetalle(m),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Opacity(
            opacity: m.anulado ? 0.55 : 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        m.numero,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    Text(
                      formatearFechaHoraVenta(m.fecha, m.createdAt),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(descripcion, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (m.tipoOperacionNombre.isNotEmpty &&
                    m.descripcion.isNotEmpty)
                  Text(
                    m.tipoOperacionNombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                const SizedBox(height: 6),
                Row(
                  children: [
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
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        m.usuarioNombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    Text(
                      '$signo Bs ${m.total.toStringAsFixed(2)}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colorMonto,
                        decoration: m.anulado
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _iso(DateTime d) {
    String dos(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${dos(d.month)}-${dos(d.day)}';
  }

  String _texto(Object e) => e is ApiException
      ? e.message
      : e.toString().replaceFirst('Exception: ', '');
}
