import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

class UbicacionMedicoManager {
  final int medicoId;
  final int consultaId;
  final String baseUrl;

  StreamSubscription<Position>? _sub;

  UbicacionMedicoManager({
    required this.medicoId,
    required this.consultaId,
    required this.baseUrl,
  });

  void start() {
    _sub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
      ),
    ).listen((pos) async {
      try {
        final body = jsonEncode({
          "lat": pos.latitude,
          "lng": pos.longitude,
          "disponible": false,
        });

        await http.post(
          Uri.parse("$baseUrl/consultas/$consultaId/ubicacion_medico"),
          headers: {"Content-Type": "application/json"},
          body: body,
        );
      } catch (e) {
        debugPrint("Error enviando ubicacion del medico: $e");
      }
    });
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
  }
}
