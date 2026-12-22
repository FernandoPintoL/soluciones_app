import 'package:flutter/material.dart';

import '../../config/colores_app.dart';

/// Etiquetas de estado de una venta (documento y pago), compartidas por el
/// listado y el detalle para que los colores y textos sean los mismos.

/// Color del estado de documento: el hex que manda el backend o, si no viene,
/// uno según el código (APROBADO, PENDIENTE, ANULADO...).
Color colorEstadoDocumento(BuildContext context, String codigo, String? hex) {
  final limpio = hex?.replaceFirst('#', '').trim();
  if (limpio != null && RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(limpio)) {
    return Color(int.parse('FF$limpio', radix: 16));
  }
  final estado = AppColores.estado(context);
  switch (codigo) {
    case 'APROBADO':
    case 'FACTURADO':
      return estado.verde;
    case 'PENDIENTE':
    case 'BORRADOR':
      return estado.naranja;
    case 'ANULADO':
    case 'CANCELADO':
      return estado.rojo;
    default:
      return estado.gris;
  }
}

/// Texto del estado de documento: el nombre o, si falta, el código.
String textoEstadoDocumento(String nombre, String codigo) {
  if (nombre.isNotEmpty) return nombre;
  return codigo.isEmpty ? 'SIN ESTADO' : codigo;
}

/// Color del estado de pago que devuelve el backend. Incluye PAGADA (comidas),
/// NO_PAGADO y CREDITO además de PAGADO, PARCIAL y PENDIENTE.
Color colorEstadoPago(BuildContext context, String estadoPago) {
  final estado = AppColores.estado(context);
  switch (estadoPago) {
    case 'PAGADO':
    case 'PAGADA':
      return estado.verde;
    case 'PARCIAL':
      return estado.naranja;
    case 'CREDITO':
      return estado.azul;
    case 'PENDIENTE':
    case 'NO_PAGADO':
      return estado.rojo;
    default:
      return estado.gris;
  }
}

/// Texto legible del estado de pago (ej. "NO_PAGADO" -> "No pagado").
String textoEstadoPago(String estadoPago) {
  if (estadoPago.isEmpty) return 'SIN PAGO';
  final limpio = estadoPago.replaceAll('_', ' ').toLowerCase();
  return '${limpio[0].toUpperCase()}${limpio.substring(1)}';
}

/// Texto oscuro sobre fondos claros (ej. ámbar), blanco sobre los oscuros.
Color colorTextoSobre(Color fondo) {
  return ThemeData.estimateBrightnessForColor(fondo) == Brightness.dark
      ? Colors.white
      : Colors.black87;
}

/// Etiqueta de color con texto corto y en negrita.
class EtiquetaEstado extends StatelessWidget {
  final String texto;
  final Color color;

  const EtiquetaEstado({super.key, required this.texto, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        texto,
        style: TextStyle(
          color: colorTextoSobre(color),
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
