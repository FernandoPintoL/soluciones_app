import 'package:flutter/material.dart';

import '../../config/colores_app.dart';
import '../../services/comun/api_errors.dart';
import '../../services/impresora/impresora_service.dart';

enum _Estado { cargando, pendiente, imprimiendo, impreso, error, sinConfigurar }

/// Impresión del ticket de una venta recién registrada. Si la impresión automática está
/// activa en el teléfono y en la empresa, lo imprime al aparecer; si falla, muestra el motivo y permite reintentar.
/// La venta ya está guardada: un problema de la impresora nunca la afecta.
class EstadoImpresion extends StatefulWidget {
  final int ventaId;

  /// La empresa permite imprimir al registrar la venta. Si es false, no se imprime
  /// solo: queda el botón para imprimir a mano.
  final bool automaticaEmpresa;

  const EstadoImpresion({
    super.key,
    required this.ventaId,
    this.automaticaEmpresa = true,
  });

  @override
  State<EstadoImpresion> createState() => _EstadoImpresionState();
}

class _EstadoImpresionState extends State<EstadoImpresion> {
  _Estado _estado = _Estado.cargando;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _iniciar();
  }

  Future<void> _iniciar() async {
    final config = await impresoraService.leerConfig();
    if (!mounted) return;
    if (!config.configurada) {
      setState(() => _estado = _Estado.sinConfigurar);
    } else if (config.automatica && widget.automaticaEmpresa) {
      await _imprimir();
    } else {
      setState(() => _estado = _Estado.pendiente);
    }
  }

  Future<void> _imprimir() async {
    setState(() => _estado = _Estado.imprimiendo);
    try {
      await impresoraService.imprimirVenta(widget.ventaId);
      if (mounted) setState(() => _estado = _Estado.impreso);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _estado = _Estado.error;
        _error = e is ApiException
            ? e.message
            : 'No se pudo obtener el ticket. Revisa la conexión.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final colores = AppColores.estado(context);

    Widget aviso(IconData icono, String texto, Color color) => Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icono, size: 18, color: color),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            texto,
            style: tema.textTheme.bodyMedium?.copyWith(color: color),
          ),
        ),
      ],
    );

    return switch (_estado) {
      _Estado.cargando => const SizedBox(height: 24),
      _Estado.imprimiendo => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 10),
          Text('Imprimiendo ticket…', style: tema.textTheme.bodyMedium),
        ],
      ),
      _Estado.impreso => aviso(
        Icons.print_outlined,
        'Ticket enviado a la impresora',
        colores.verde,
      ),
      _Estado.pendiente => OutlinedButton.icon(
        onPressed: _imprimir,
        icon: const Icon(Icons.print_outlined),
        label: const Text('Imprimir ticket'),
      ),
      _Estado.sinConfigurar => aviso(
        Icons.print_disabled_outlined,
        'Para imprimir el ticket, configura la impresora en el menú',
        colores.gris,
      ),
      _Estado.error => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          aviso(Icons.error_outline, _error, colores.rojo),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _imprimir,
            icon: const Icon(Icons.refresh),
            label: const Text('Reintentar impresión'),
          ),
        ],
      ),
    };
  }
}
