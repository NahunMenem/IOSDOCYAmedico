import 'dart:convert';

import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

class ConsultationRouteService {
  static const _baseUrl = String.fromEnvironment(
    'DOCYA_ROUTE_BASE_URL',
    defaultValue: 'https://router.project-osrm.org',
  );

  static Future<List<LatLng>> fetch(LatLng from, LatLng to,
      {http.Client? client}) async {
    final ownedClient = client == null;
    final transport = client ?? http.Client();
    try {
      final coordinates =
          '${from.longitude},${from.latitude};${to.longitude},${to.latitude}';
      final uri = Uri.parse('$_baseUrl/route/v1/driving/$coordinates').replace(
        queryParameters: {
          'overview': 'simplified',
          'geometries': 'geojson',
          'steps': 'false'
        },
      );
      final response =
          await transport.get(uri).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return [];
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (data['code'] != 'Ok') return [];
      final routes = data['routes'] as List<dynamic>;
      if (routes.isEmpty) return [];
      final geometry = routes.first['geometry'] as Map<String, dynamic>;
      if (geometry['type'] != 'LineString') return [];
      final points = (geometry['coordinates'] as List<dynamic>).map((point) {
        final values = point as List<dynamic>;
        final lat = (values[1] as num).toDouble();
        final lng = (values[0] as num).toDouble();
        if (!lat.isFinite ||
            !lng.isFinite ||
            lat.abs() > 90 ||
            lng.abs() > 180) {
          throw const FormatException('Invalid route coordinate');
        }
        return LatLng(lat, lng);
      }).toList();
      return points.length >= 2 ? points : [];
    } catch (_) {
      return [];
    } finally {
      if (ownedClient) transport.close();
    }
  }
}
