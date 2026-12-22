import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../comun/api_errors.dart';
import '../ventas/ventas_service.dart';

/// Impresora térmica de red elegida en este teléfono.
class ConfigImpresora {
  final String ip;
  final int puerto;

  /// Imprimir el ticket solo al registrar una venta
  final bool automatica;

  const ConfigImpresora({
    required this.ip,
    this.puerto = 9100,
    this.automatica = true,
  });

  bool get configurada => ip.isNotEmpty;
}

/// Envía tickets directo a la impresora de la tienda por Wi-Fi (puerto 9100).
/// El ticket lo arma el servidor (ESC/POS); el teléfono solo lo entrega. Por eso
/// el teléfono debe estar en la misma red que la impresora.
class ImpresoraService {
  static const _claveIp = 'impresora_ip';
  static const _clavePuerto = 'impresora_puerto';
  static const _claveAutomatica = 'impresora_automatica';

  static const _esperaConexion = Duration(seconds: 4);
  static const _esperaEnvio = Duration(seconds: 15);

  /// Sin configuración guardada usa IMPRESORA_IP del .env (si existe).
  Future<ConfigImpresora> leerConfig() async {
    final prefs = await SharedPreferences.getInstance();
    return ConfigImpresora(
      ip:
          prefs.getString(_claveIp) ??
          (dotenv.isInitialized ? dotenv.env['IMPRESORA_IP'] ?? '' : ''),
      puerto: prefs.getInt(_clavePuerto) ?? 9100,
      automatica: prefs.getBool(_claveAutomatica) ?? true,
    );
  }

  Future<void> guardarConfig(ConfigImpresora c) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_claveIp, c.ip);
    await prefs.setInt(_clavePuerto, c.puerto);
    await prefs.setBool(_claveAutomatica, c.automatica);
  }

  /// Pide el ticket de la venta al servidor y lo manda a la impresora.
  Future<void> imprimirVenta(int ventaId) async {
    final config = await leerConfig();
    if (!config.configurada) {
      throw ApiException('Falta configurar la impresora en el menú Impresora');
    }
    await enviar(config, await ventasService.getTicketEscpos(ventaId));
  }

  /// Ticket corto para comprobar la conexión y el corte, sin pasar por el servidor.
  Future<void> imprimirPrueba(ConfigImpresora config) {
    return enviar(config, [
      0x1B, 0x40, // reiniciar
      0x1B, 0x61, 0x01, // centrar
      ...ascii.encode(
        'PRUEBA DE IMPRESION\n'
        'La impresora esta lista\n'
        '${config.ip}:${config.puerto}\n',
      ),
      0x1D, 0x56, 0x41, 0x03, // avanzar y cortar
    ]);
  }

  /// Entrega los bytes a la impresora. Solo reintenta la conexión: una vez que
  /// empezó el envío no se repite, para no imprimir dos veces el mismo ticket.
  Future<void> enviar(ConfigImpresora config, List<int> bytes) async {
    final socket = await _conectar(config);
    try {
      // La impresora puede responder su estado: se descarta
      socket.listen((_) {}, onError: (_) {}, cancelOnError: false);
      socket.add(bytes);
      await socket.flush().timeout(_esperaEnvio);
      // Cerrar avisa a la impresora que terminó, sin perder lo que falta entregar
      await socket.close().timeout(_esperaEnvio);
    } on TimeoutException {
      throw ApiException(
        'La impresora no terminó de recibir el ticket. Revisa el papel y la tapa.',
      );
    } on SocketException {
      throw ApiException(
        'Se cortó la conexión con la impresora. Revisa si salió el ticket antes de reintentar.',
      );
    } finally {
      socket.destroy();
    }
  }

  /// La impresora atiende una conexión a la vez: si otro teléfono está
  /// imprimiendo puede rechazar esta, así que se intenta de nuevo.
  Future<Socket> _conectar(ConfigImpresora config) async {
    for (var intento = 1; ; intento++) {
      try {
        return await Socket.connect(
          config.ip,
          config.puerto,
          timeout: _esperaConexion,
        );
      } on SocketException {
        if (intento >= 3) {
          throw ApiException(
            'No se pudo conectar con la impresora (${config.ip}). '
            'Revisa que esté encendida y que el teléfono use el Wi-Fi de la tienda.',
          );
        }
        await Future<void>.delayed(const Duration(milliseconds: 700));
      }
    }
  }
}

final impresoraService = ImpresoraService();
