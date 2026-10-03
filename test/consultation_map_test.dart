import 'dart:convert';
import 'dart:ui' as ui;

import 'package:docya_pro/services/consultation_route_service.dart';
import 'package:docya_pro/widgets/consultation_map_marker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const from = LatLng(-34.60, -58.40);
  const to = LatLng(-34.61, -58.41);

  test('route uses longitude first and reads GeoJSON latitude correctly',
      () async {
    final client = MockClient((request) async {
      expect(request.url.path, contains('-58.4,-34.6;-58.41,-34.61'));
      expect(request.url.queryParameters['geometries'], 'geojson');
      return http.Response(
          jsonEncode({
            'code': 'Ok',
            'routes': [
              {
                'geometry': {
                  'type': 'LineString',
                  'coordinates': [
                    [-58.40, -34.60],
                    [-58.405, -34.605],
                    [-58.41, -34.61]
                  ]
                }
              }
            ]
          }),
          200);
    });
    final route =
        await ConsultationRouteService.fetch(from, to, client: client);
    expect(route, [from, const LatLng(-34.605, -58.405), to]);
    client.close();
  });

  test('unavailable or invalid routes allow an approximate connection',
      () async {
    for (final response in [
      http.Response('Unavailable', 503),
      http.Response('{"code":"NoRoute"}', 200),
      http.Response('{"code":"Ok","routes":[]}', 200),
      http.Response(
          '{"code":"Ok","routes":[{"geometry":{"type":"LineString","coordinates":[[0,100],[1,2]]}}]}',
          200),
    ]) {
      final client = MockClient((_) async => response);
      expect(await ConsultationRouteService.fetch(from, to, client: client),
          isEmpty);
      client.close();
    }
  });

  testWidgets('markers render nonblank avatars and labels without photos',
      (tester) async {
    await tester.runAsync(() async {
      for (final doctor in [false, true]) {
        final marker = await buildConsultationMapMarker(
          label: doctor ? 'Médico' : 'Paciente',
          doctor: doctor,
          photoUrl: 'invalid-photo',
        ) as BytesMapBitmap;
        final codec = await ui.instantiateImageCodec(marker.byteData);
        final image = (await codec.getNextFrame()).image;
        expect(image.width, 240);
        expect(image.height, 288);
        final pixels =
            await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        expect(pixels!.getUint8((110 * 240 + 120) * 4 + 3), 255);
        expect(pixels.getUint8((240 * 240 + 120) * 4 + 3), 255);
        expect(pixels.getUint8(3), 0);
        image.dispose();
        codec.dispose();
      }
    });
  });
}
