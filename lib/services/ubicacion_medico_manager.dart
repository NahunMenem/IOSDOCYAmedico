import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

class UbicacionMedicoManager {
  final int medicoId;
  final int consultaId;
  final String baseUrl;
  final ValueChanged<Position>? onPosition;

  StreamSubscription<Position>? _sub;
  DateTime? _lastSentAt;
  Position? _lastSentPosition;
  bool _sending = false;

  static const _minimumSendInterval = Duration(seconds: 15);
  static const _minimumMovementMeters = 20.0;

  UbicacionMedicoManager({
    required this.medicoId,
    required this.consultaId,
    required this.baseUrl,
    this.onPosition,
  });

  void start() {
    if (_sub != null) return;

    _sub = Geolocator.getPositionStream(
      locationSettings: _locationSettings(),
    ).listen((pos) async {
      onPosition?.call(pos);

      final now = DateTime.now();
      final elapsed = _lastSentAt == null ? null : now.difference(_lastSentAt!);
      final movedMeters = _lastSentPosition == null
          ? double.infinity
          : Geolocator.distanceBetween(
              _lastSentPosition!.latitude,
              _lastSentPosition!.longitude,
              pos.latitude,
              pos.longitude,
            );

      final enoughTime = elapsed == null || elapsed >= _minimumSendInterval;
      final usefulMovement = movedMeters >= _minimumMovementMeters;
      if (_sending || !(enoughTime && usefulMovement)) {
        return;
      }

      _sending = true;
      try {
        final body = jsonEncode({
          "lat": pos.latitude,
          "lng": pos.longitude,
          "accuracy": pos.accuracy,
          "captured_at": pos.timestamp.toUtc().toIso8601String(),
          "disponible": false,
        });

        final response = await http
            .post(
              Uri.parse("$baseUrl/consultas/$consultaId/ubicacion_medico"),
              headers: {"Content-Type": "application/json"},
              body: body,
            )
            .timeout(const Duration(seconds: 10));
        if (response.statusCode >= 200 && response.statusCode < 300) {
          final responseData =
              jsonDecode(response.body) as Map<String, dynamic>;
          if (responseData['status'] == 'ignorada') {
            debugPrint(
              "Ubicacion ignorada por el backend: ${responseData['detail']}",
            );
          } else {
            _lastSentAt = DateTime.now();
            _lastSentPosition = pos;
          }
        } else {
          debugPrint(
            "Ubicacion rechazada (${response.statusCode}): ${response.body}",
          );
        }
      } catch (e) {
        debugPrint("Error enviando ubicacion del medico: $e");
      } finally {
        _sending = false;
      }
    });
  }

  LocationSettings _locationSettings() {
    if (Platform.isAndroid) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
        intervalDuration: Duration(seconds: 10),
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationTitle: 'DocYa Pro - viaje en curso',
          notificationText: 'Compartiendo tu ubicacion con el paciente',
          enableWakeLock: true,
        ),
      );
    }

    if (Platform.isIOS || Platform.isMacOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.high,
        activityType: ActivityType.automotiveNavigation,
        distanceFilter: 10,
        pauseLocationUpdatesAutomatically: false,
        showBackgroundLocationIndicator: true,
      );
    }

    return const LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 10,
    );
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
    _sending = false;
    _lastSentAt = null;
    _lastSentPosition = null;
  }
}
