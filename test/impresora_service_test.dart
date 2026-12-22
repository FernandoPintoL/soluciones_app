import 'dart:io';

import 'package:app_inventario/services/comun/api_errors.dart';
import 'package:app_inventario/services/impresora/impresora_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('entrega el ticket completo a la impresora, una sola vez', () async {
    final servidor = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final recibidos = <List<int>>[];
    final terminado = servidor.first.then((cliente) async {
      final bytes = <int>[];
      await for (final parte in cliente) {
        bytes.addAll(parte);
      }
      recibidos.add(bytes);
      cliente.destroy();
    });

    // Más grande que un paquete de red, como un ticket con logo
    final ticket = List<int>.generate(60000, (i) => i % 256);
    await ImpresoraService().enviar(
      ConfigImpresora(ip: '127.0.0.1', puerto: servidor.port),
      ticket,
    );
    await terminado;
    await servidor.close();

    expect(recibidos, [ticket]);
  });

  test('avisa con un mensaje claro si la impresora no responde', () async {
    final servidor = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final puerto = servidor.port;
    await servidor.close(); // puerto libre: nadie atiende

    await expectLater(
      ImpresoraService().enviar(
        ConfigImpresora(ip: '127.0.0.1', puerto: puerto),
        [1],
      ),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          contains('No se pudo conectar con la impresora'),
        ),
      ),
    );
  });
}
