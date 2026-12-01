double _numDet(dynamic v) {
  if (v is num) return v.toDouble();
  return double.tryParse('${v ?? 0}') ?? 0;
}

String _textoDet(dynamic v) => v?.toString() ?? '';

/// Una línea de un egreso o ingreso: concepto y cómo se pagó o cobró.
class LineaMovimiento {
  final String concepto;
  final double cantidad;
  final double montoUnitario;
  final double subtotal;
  final double montoEfectivo;
  final double montoTransferencia;
  final String tipoOperacion;

  LineaMovimiento({
    required this.concepto,
    required this.cantidad,
    required this.montoUnitario,
    required this.subtotal,
    required this.montoEfectivo,
    required this.montoTransferencia,
    required this.tipoOperacion,
  });

  factory LineaMovimiento.fromJson(Map<String, dynamic> json) {
    return LineaMovimiento(
      concepto: _textoDet(json['concepto']),
      cantidad: _numDet(json['cantidad']),
      montoUnitario: _numDet(json['monto_unitario']),
      subtotal: _numDet(json['subtotal']),
      montoEfectivo: _numDet(json['monto_efectivo']),
      montoTransferencia: _numDet(json['monto_transferencia']),
      tipoOperacion: _textoDet(json['tipo_operacion']),
    );
  }
}

/// Detalle completo de un egreso o ingreso (GET /api/app/egresos|ingresos/{id}).
class MovimientoDetalle {
  final int id;
  final String numero;
  final String fecha; // yyyy-MM-dd
  final String? createdAt;
  final double subtotal;
  final double descuento;
  final double total;
  final String descripcion;
  final String observaciones;
  final String estadoDocumentoCodigo;
  final String estadoDocumentoNombre;
  final String? estadoDocumentoColor;
  final String tipoOperacionNombre;
  final String usuarioNombre;
  final List<LineaMovimiento> lineas;

  MovimientoDetalle({
    required this.id,
    required this.numero,
    required this.fecha,
    required this.createdAt,
    required this.subtotal,
    required this.descuento,
    required this.total,
    required this.descripcion,
    required this.observaciones,
    required this.estadoDocumentoCodigo,
    required this.estadoDocumentoNombre,
    required this.estadoDocumentoColor,
    required this.tipoOperacionNombre,
    required this.usuarioNombre,
    required this.lineas,
  });

  bool get anulado => estadoDocumentoCodigo == 'ANULADO';

  factory MovimientoDetalle.fromJson(Map<String, dynamic> json) {
    final estadoDoc = json['estado_documento'];
    final tipo = json['tipo_operacion'];
    final detalles = json['detalles'];
    return MovimientoDetalle(
      id: (json['id'] as num?)?.toInt() ?? 0,
      numero: _textoDet(json['numero']),
      fecha: _textoDet(json['fecha']),
      createdAt: json['created_at']?.toString(),
      subtotal: _numDet(json['subtotal']),
      descuento: _numDet(json['descuento']),
      total: _numDet(json['total']),
      descripcion: _textoDet(json['descripcion']),
      observaciones: _textoDet(json['observaciones']),
      estadoDocumentoCodigo: estadoDoc is Map
          ? _textoDet(estadoDoc['codigo']).toUpperCase()
          : '',
      estadoDocumentoNombre: estadoDoc is Map
          ? _textoDet(estadoDoc['nombre'])
          : '',
      estadoDocumentoColor: estadoDoc is Map && estadoDoc['color'] != null
          ? _textoDet(estadoDoc['color'])
          : null,
      tipoOperacionNombre: tipo is Map ? _textoDet(tipo['nombre']) : '',
      usuarioNombre: _textoDet(json['usuario']),
      lineas: detalles is List
          ? detalles
                .whereType<Map>()
                .map(
                  (d) => LineaMovimiento.fromJson(Map<String, dynamic>.from(d)),
                )
                .toList()
          : const [],
    );
  }
}
