import 'dart:io';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../globals.dart';

class LiveActivityService {
  LiveActivityService._();

  static const MethodChannel _channel =
      MethodChannel('com.docya.pro/live_activity');

  static Future<String?> startConsultation({
    required String consultationId,
    required String patientName,
    required int patientAge,
    required String consultationType,
    required String address,
    String city = 'CABA',
    String brandName = 'DocYa Pro',
    bool isPro = true,
    String status = 'Consulta aceptada',
    int etaMinutes = 8,
    double distanceKilometers = 1.2,
    double progress = 0.35,
  }) async {
    if (!Platform.isIOS) return null;

    return _channel.invokeMethod<String>('start', {
      'consultationId': consultationId,
      'patientName': patientName,
      'patientAge': patientAge,
      'consultationType': consultationType,
      'address': address,
      'city': city,
      'brandName': brandName,
      'isPro': isPro,
      'status': status,
      'etaMinutes': etaMinutes,
      'distanceKilometers': distanceKilometers,
      'progress': progress,
    });
  }

  static Future<int?> updateConsultation({
    required String consultationId,
    String status = 'En camino',
    int etaMinutes = 8,
    double distanceKilometers = 1.2,
    double progress = 0.35,
  }) async {
    if (!Platform.isIOS) return null;

    return _channel.invokeMethod<int>('update', {
      'consultationId': consultationId,
      'status': status,
      'etaMinutes': etaMinutes,
      'distanceKilometers': distanceKilometers,
      'progress': progress,
    });
  }

  static Future<int?> endConsultation({
    required String consultationId,
    String status = 'Consulta finalizada',
  }) async {
    if (!Platform.isIOS) return null;

    return _channel.invokeMethod<int>('end', {
      'consultationId': consultationId,
      'status': status,
      'etaMinutes': 0,
      'distanceKilometers': 0,
      'progress': 1,
    });
  }

  static Future<void> endAll() async {
    if (!Platform.isIOS) return;

    await _channel.invokeMethod<void>('endAll');
  }

  static Future<int> reconcileForPhysician(String physicianId) async {
    if (!Platform.isIOS || physicianId.isEmpty) return 0;

    final activities = await _channel.invokeListMethod<Object?>('list') ?? [];
    final keepActivityIds = <String>[];
    const activeStates = {
      'aceptada',
      'en_camino',
      'en_domicilio',
      'atendiendo',
    };

    for (final item in activities) {
      if (item is! Map) continue;
      final activityId = item['activityId']?.toString() ?? '';
      final consultationId = item['consultationId']?.toString() ?? '';
      if (activityId.isEmpty || consultationId.isEmpty) continue;

      try {
        final response = await http
            .get(Uri.parse('$API_URL/consultas/$consultationId'))
            .timeout(const Duration(seconds: 6));
        if (response.statusCode != 200) {
          if (response.statusCode != 404) keepActivityIds.add(activityId);
          continue;
        }
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final active = activeStates
                .contains((data['estado'] ?? '').toString().toLowerCase()) &&
            data['medico_id']?.toString() == physicianId;
        if (active) keepActivityIds.add(activityId);
      } catch (_) {
        keepActivityIds.add(activityId);
      }
    }

    return await _channel.invokeMethod<int>('endExcept', keepActivityIds) ?? 0;
  }
}
