import 'dart:io';

import 'package:flutter/material.dart';

import '../../services/comun/api_errors.dart';
import '../../services/impresora/impresora_service.dart';
import '../../widgets/comun/app_drawer.dart';

/// Impresora de tickets de este teléfono: dirección en la red, impresión automática y prueba.
class ImpresoraScreen extends StatefulWidget {
  const ImpresoraScreen({super.key});

  @override
  State<ImpresoraScreen> createState() => _ImpresoraScreenState();
}

class _ImpresoraScreenState extends State<ImpresoraScreen> {
  final _formKey = GlobalKey<FormState>();
  final _ip = TextEditingController();
  final _puerto = TextEditingController();
  bool _automatica = true;
  bool _cargando = true;
  bool _probando = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _ip.dispose();
    _puerto.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    final c = await impresoraService.leerConfig();
    if (!mounted) return;
    setState(() {
      _ip.text = c.ip;
      _puerto.text = '${c.puerto}';
      _automatica = c.automatica;
      _cargando = false;
    });
  }

  ConfigImpresora get _config => ConfigImpresora(
    ip: _ip.text.trim(),
    puerto: int.parse(_puerto.text.trim()),
    automatica: _automatica,
  );

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    await impresoraService.guardarConfig(_config);
    _mensaje('Impresora guardada en este teléfono');
  }

  Future<void> _probar() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _probando = true);
    try {
      await impresoraService.imprimirPrueba(_config);
      _mensaje('Prueba enviada. Revisa que salga el papel.');
    } catch (e) {
      _mensaje(
        e is ApiException ? e.message : 'No se pudo imprimir la prueba',
        error: true,
      );
    } finally {
      if (mounted) setState(() => _probando = false);
    }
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

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Impresora')),
      drawer: const AppDrawer(currentRoute: 'impresora'),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'Impresora de tickets de 80 mm conectada a la red de la tienda. '
                    'El teléfono debe usar ese mismo Wi-Fi.',
                    style: tema.textTheme.bodyMedium?.copyWith(
                      color: tema.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: _ip,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Dirección IP',
                            hintText: '192.168.1.100',
                          ),
                          validator: (v) =>
                              InternetAddress.tryParse((v ?? '').trim()) == null
                              ? 'Escribe una IP válida'
                              : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _puerto,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Puerto',
                          ),
                          validator: (v) {
                            final n = int.tryParse((v ?? '').trim());
                            return n == null || n < 1 || n > 65535
                                ? 'No válido'
                                : null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Imprimir al registrar una venta'),
                    subtitle: const Text(
                      'Si lo apagas, podrás imprimir con un botón',
                    ),
                    value: _automatica,
                    onChanged: (v) => setState(() => _automatica = v),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _guardar,
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Guardar'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _probando ? null : _probar,
                    icon: _probando
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.print_outlined),
                    label: const Text('Imprimir prueba'),
                  ),
                ],
              ),
            ),
    );
  }
}
