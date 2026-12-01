double _numMov(dynamic v) {
  if (v is num) return v.toDouble();
  return double.tryParse('${v ?? 0}') ?? 0;
}

String _textoMov(dynamic v) => v?.toString() ?? '';

/// Egreso o ingreso de caja en el listado (GET /api/app/egresos|ingresos).
/// Ambos tienen la misma forma; la pantalla decide cuál cargar.
class MovimientoListado {
  final int id;
  final String numero;
  final String fecha; // yyyy-MM-dd
  final String? createdAt;
  final double total;
  final String descripcion;
  final String estadoDocumentoCodigo;
  final String estadoDocumentoNombre;
  final String? estadoDocumentoColor;
  final String tipoOperacionNombre;
  final String usuarioNombre;

  MovimientoListado({
    required this.id,
    required this.numero,
    required this.fecha,
    required this.createdAt,
    required this.total,
    required this.descripcion,
    required this.estadoDocumentoCodigo,
    required this.estadoDocumentoNombre,
    required this.estadoDocumentoColor,
    required this.tipoOperacionNombre,
    required this.usuarioNombre,
  });

  bool get anulado => estadoDocumentoCodigo == 'ANULADO';

  factory MovimientoListado.fromJson(Map<String, dynamic> json) {
    final estadoDoc = json['estado_documento'];
    final tipo = json['tipo_operacion'];
    return MovimientoListado(
      id: (json['id'] as num?)?.toInt() ?? 0,
      numero: _textoMov(json['numero']),
      fecha: _textoMov(json['fecha']),
      createdAt: json['created_at']?.toString(),
      total: _numMov(json['total']),
      descripcion: _textoMov(json['descripcion']),
      estadoDocumentoCodigo: estadoDoc is Map
          ? _textoMov(estadoDoc['codigo']).toUpperCase()
          : '',
      estadoDocumentoNombre: estadoDoc is Map
          ? _textoMov(estadoDoc['nombre'])
          : '',
      estadoDocumentoColor: estadoDoc is Map && estadoDoc['color'] != null
          ? _textoMov(estadoDoc['color'])
          : null,
      tipoOperacionNombre: tipo is Map ? _textoMov(tipo['nombre']) : '',
      usuarioNombre: _textoMov(json['usuario']),
    );
  }
}
