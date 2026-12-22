import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../config/env_config.dart';
import '../../models/caja/movimiento_caja_app.dart';
import '../../models/caja/movimiento_detalle.dart';
import '../../models/caja/movimiento_listado.dart';
import '../comun/api_errors.dart';
import '../comun/service_locator.dart';

/// Egresos e ingresos de caja desde la app (misma lógica que la web).
class MovimientosService {
  Map<String, String> get _headers => apiService.getHeaders();

  Future<List<TipoOperacionCaja>> getTiposOperacion() async {
    final response = await http.get(
      Uri.parse('${EnvConfig.baseUrl}/tipos-operacion-caja'),
      headers: _headers,
    );
    if (response.statusCode != 200) {
      throw ApiException(mensajeDeErrorApi(response));
    }
    final json = jsonDecode(response.body);
    final data = json is Map ? json['data'] : null;
    if (data is! List) return [];
    return data
        .whereType<Map>()
        .map((t) => TipoOperacionCaja.fromJson(Map<String, dynamic>.from(t)))
        .toList();
  }

  /// Listado paginado de egresos (ingreso = false) o ingresos (ingreso = true).
  /// Filtros opcionales: fechas (yyyy-MM-dd) y texto (número o descripción).
  Future<({List<MovimientoListado> items, bool hasMore})> listarMovimientos({
    required bool ingreso,
    required int page,
    String search = '',
    String? fechaDesde,
    String? fechaHasta,
    int porPagina = 20,
  }) async {
    final ruta = ingreso ? 'app/ingresos' : 'app/egresos';
    final params = <String, String>{
      'page': '$page',
      'per_page': '$porPagina',
      if (search.trim().isNotEmpty) 'search': search.trim(),
      if (fechaDesde != null) 'fecha_desde': fechaDesde,
      if (fechaHasta != null) 'fecha_hasta': fechaHasta,
    };
    final uri = Uri.parse('${EnvConfig.baseUrl}/$ruta')
        .replace(queryParameters: params);
    final response = await http.get(uri, headers: _headers);
    if (response.statusCode != 200) {
      throw ApiException(mensajeDeErrorApi(response));
    }
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final data = json['data'];
    final lista = data is Map && data['data'] is List
        ? data['data'] as List
        : const [];
    final ultima = data is Map ? (data['last_page'] as num?)?.toInt() ?? 1 : 1;
    final actual = data is Map
        ? (data['current_page'] as num?)?.toInt() ?? page
        : page;
    final items = lista
        .whereType<Map>()
        .map((m) => MovimientoListado.fromJson(Map<String, dynamic>.from(m)))
        .toList();
    return (items: items, hasMore: actual < ultima);
  }

  /// Detalle de un egreso (ingreso = false) o ingreso (ingreso = true).
  Future<MovimientoDetalle> getMovimiento({
    required bool ingreso,
    required int id,
  }) async {
    final ruta = ingreso ? 'app/ingresos' : 'app/egresos';
    final response = await http.get(
      Uri.parse('${EnvConfig.baseUrl}/$ruta/$id'),
      headers: _headers,
    );
    if (response.statusCode != 200) {
      throw ApiException(mensajeDeErrorApi(response));
    }
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    return MovimientoDetalle.fromJson(
      Map<String, dynamic>.from(json['data'] as Map),
    );
  }

  /// Descarga el PDF de un egreso o ingreso en el formato indicado
  /// (A4, TICKET_80 o TICKET_58) y lo guarda. Devuelve la ruta del archivo.
  Future<String> descargarPdfMovimiento({
    required bool ingreso,
    required int id,
    String formato = 'TICKET_80',
  }) async {
    final ruta = ingreso ? 'app/ingresos' : 'app/egresos';
    final uri = Uri.parse('${EnvConfig.baseUrl}/$ruta/$id/imprimir')
        .replace(queryParameters: {'formato': formato, 'accion': 'download'});
    final response = await http.get(
      uri,
      headers: {..._headers, 'Accept': 'application/pdf'},
    );
    if (response.statusCode != 200) {
      throw ApiException(mensajeDeErrorApi(response));
    }
    final tipo = response.headers['content-type'] ?? 'sin content-type';
    if (!tipo.contains('pdf')) {
      throw ApiException(
        'El servidor respondió ${response.statusCode} ($tipo) en lugar de un PDF',
      );
    }
    final base = await getApplicationDocumentsDirectory();
    final carpeta = Directory('${base.path}/movimientos_pdf');
    await carpeta.create(recursive: true);
    final nombre = ingreso ? 'ingreso' : 'egreso';
    final archivo = File('${carpeta.path}/${nombre}_${id}_$formato.pdf');
    await archivo.writeAsBytes(response.bodyBytes, flush: true);
    return archivo.path;
  }

  /// Anula un egreso o ingreso. El servidor elimina sus movimientos de caja.
  Future<void> anularMovimiento({
    required bool ingreso,
    required int id,
  }) async {
    final ruta = ingreso ? 'app/ingresos' : 'app/egresos';
    final response = await http.post(
      Uri.parse('${EnvConfig.baseUrl}/$ruta/$id/anular'),
      headers: _headers,
    );
    if (response.statusCode != 200) {
      throw ApiException(mensajeDeErrorApi(response));
    }
  }

  /// Registra un egreso (ingreso = false) o un ingreso (ingreso = true).
  /// Devuelve la respuesta del servidor: numero y total.
  Future<Map<String, dynamic>> registrar({
    required bool ingreso,
    required Map<String, dynamic> payload,
  }) async {
    final ruta = ingreso ? 'app/ingresos' : 'app/egresos';
    final response = await http.post(
      Uri.parse('${EnvConfig.baseUrl}/$ruta'),
      headers: _headers,
      body: jsonEncode(payload),
    );
    if (response.statusCode == 200 || response.statusCode == 201) {
      return Map<String, dynamic>.from(jsonDecode(response.body) as Map);
    }
    throw ApiException(mensajeDeErrorApi(response));
  }
}

final movimientosService = MovimientosService();
