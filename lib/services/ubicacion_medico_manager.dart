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
  DateTime? _lastSentAt;
  bool _sending = false;

  static const _minimumSendInterval = Duration(seconds: 5);

  UbicacionMedicoManager({
    required this.medicoId,
    required this.consultaId,
    required this.baseUrl,
  });

  void start() {
    if (_sub != null) return;

    _sub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
      ),
    ).listen((pos) async {
      final now = DateTime.now();
      if (_sending ||
          (_lastSentAt != null &&
              now.difference(_lastSentAt!) < _minimumSendInterval)) {
        return;
      }

      _sending = true;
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
        ).timeout(const Duration(seconds: 10));
        _lastSentAt = DateTime.now();
      } catch (e) {
        debugPrint("Error enviando ubicacion del medico: $e");
      } finally {
        _sending = false;
      }
    });
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
    _sending = false;
  }
}
