// ==================================================
// 📌 DOCYA PRO – BACKGROUND SERVICE COMPLETO Y CORREGIDO
// ==================================================

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../utils/local_notifications.dart';

dynamic getBackgroundServiceInstance() {
  if (Platform.isAndroid) {
    return FlutterBackgroundServiceAndroid();
  }
  return FlutterBackgroundService();
}

Future<void> initializeService() async {
  final service = getBackgroundServiceInstance();

  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: onStart,
      autoStart: false,
      isForegroundMode: true,
      notificationChannelId: 'docya_background',
      initialNotificationTitle: 'DocYa Pro activo',
      initialNotificationContent: 'Escuchando consultas y enviando ubicacion',
      foregroundServiceNotificationId: 88,
    ),
    iosConfiguration: IosConfiguration(
      autoStart: false,
      onForeground: onStart,
      onBackground: onIosBackground,
    ),
  );
}

Future<bool> isBackgroundServiceRunning() async {
  final service = getBackgroundServiceInstance();
  return await service.isServiceRunning();
}

Future<void> startBackgroundService() async {
  final service = getBackgroundServiceInstance();
  if (Platform.isAndroid) {
    await service.start();
    return;
  }
  await service.startService();
}

Future<void> sendBackgroundCommand(String method,
    [Map<String, dynamic>? args]) async {
  final service = getBackgroundServiceInstance();
  service.invoke(method, args);
}

@pragma('vm:entry-point')
Future<bool> onIosBackground(ServiceInstance service) async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final medicoId = prefs.getString("medico_id");
  final disponible = prefs.getBool("disponible") ?? false;

  if (disponible && medicoId != null && medicoId.isNotEmpty) {
    try {
      await http.post(
        Uri.parse(
          "https://docya-railway-production.up.railway.app/medico/$medicoId/ping",
        ),
      );
      print("[iOS BG] Ping fetch enviado");
    } catch (e) {
      print("[iOS BG] Error ping fetch: $e");
    }
  }

  return true;
}

// ==================================================
// 🚀 BACKGROUND ENTRY POINT
// ==================================================
@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  WidgetsFlutterBinding.ensureInitialized();

  String? medicoId;
  WebSocketChannel? channel;

  bool wsConectado = false;
  bool wsConectando = false;
  String? wsMedicoActual;
  bool iosLocationStarted = false;
  DateTime? lastIosLocationSent;
  StreamSubscription<Position>? iosLocationSub;

  Future<bool> sigueDisponible() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool("disponible") ?? false;
  }

  Future<void> enviarPing(String id, String origen) async {
    if (!await sigueDisponible()) return;

    try {
      await http.post(
        Uri.parse(
          "https://docya-railway-production.up.railway.app/medico/$id/ping",
        ),
      );
      print("[$origen] Ping enviado");
    } catch (e) {
      print("[$origen] Error enviando ping: $e");
    }
  }

  Future<void> enviarUbicacionCoords(
    String id,
    double lat,
    double lng,
    String origen,
  ) async {
    if (!await sigueDisponible()) return;

    try {
      await http.post(
        Uri.parse(
          "https://docya-railway-production.up.railway.app/medico/$id/ubicacion",
        ),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"lat": lat, "lng": lng}),
      );
      print("[$origen] Ubicacion enviada");
    } catch (e) {
      print("[$origen] Error ubicacion: $e");
    }
  }

  Future<void> iniciarUbicacionIosSiHaceFalta(String id) async {
    if (!Platform.isIOS || iosLocationStarted) return;
    if (!await sigueDisponible()) return;

    iosLocationStarted = true;

    try {
      iosLocationSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 25,
        ),
      ).listen((position) async {
        if (!await sigueDisponible()) return;

        final lat = position.latitude;
        final lng = position.longitude;
        if (lat == 0 || lng == 0) return;

        final now = DateTime.now();
        if (lastIosLocationSent != null &&
            now.difference(lastIosLocationSent!).inSeconds < 20) {
          return;
        }

        lastIosLocationSent = now;
        await enviarUbicacionCoords(id, lat, lng, "iOS location");
      });
      print("[iOS] Background location iniciado");
    } catch (e) {
      iosLocationStarted = false;
      print("[iOS] No se pudo iniciar background location: $e");
    }
  }

  void conectarSiHaceFalta(String? candidateId) {
    final id = candidateId?.toString().trim();
    if (id == null || id.isEmpty) return;
    if (wsConectando) return;
    if (wsConectado && wsMedicoActual == id) return;

    wsConectando = true;
    wsMedicoActual = id;
    channel?.sink.close();

    _conectarWebSocket(
      service,
      id,
      onConnected: (ch) {
        channel = ch;
        wsConectado = true;
        wsConectando = false;
        wsMedicoActual = id;
        enviarPing(id, "WS conectado");
        iniciarUbicacionIosSiHaceFalta(id);
      },
      onDisconnected: () {
        wsConectado = false;
        wsConectando = false;
      },
    );
  }

  final prefs = await SharedPreferences.getInstance();
  final medicoIdPersistido = prefs.getString("medico_id");
  final disponiblePersistido = prefs.getBool("disponible") ?? false;
  if (disponiblePersistido &&
      medicoIdPersistido != null &&
      medicoIdPersistido.isNotEmpty) {
    medicoId = medicoIdPersistido;
    conectarSiHaceFalta(medicoIdPersistido);
    iniciarUbicacionIosSiHaceFalta(medicoIdPersistido);
  }

  //---------------------------------------------------------
  // RECIBE EL USER ID DESDE InicioScreen
  //---------------------------------------------------------
  service.on("setUserId").listen((data) {
    medicoId = data?["userId"];
    print("👤 [BG] Médico asignado → $medicoId");

    if (medicoId != null) {
      conectarSiHaceFalta(medicoId);
      iniciarUbicacionIosSiHaceFalta(medicoId!);
    }
  });

  //---------------------------------------------------------
  // ❤️ PING REAL AL BACKEND (CADA 30s)
  //---------------------------------------------------------
  Timer.periodic(const Duration(seconds: 30), (timer) async {
    if (medicoId == null) return;
    await enviarPing(medicoId!, "BG timer");

    final prefs = await SharedPreferences.getInstance();
    final disponible = prefs.getBool("disponible") ?? false;

    if (!disponible) return;

    try {
      await http.post(
        Uri.parse(
          "https://docya-railway-production.up.railway.app/medico/$medicoId/ping",
        ),
      );
      print("❤️ [BG] Ping enviado");
    } catch (e) {
      print("⚠️ [BG] Error enviando ping: $e");
    }
  });

  //---------------------------------------------------------
  // 📍 UBICACIÓN CADA 20 SEGUNDOS
  //---------------------------------------------------------
  Timer.periodic(const Duration(seconds: 20), (timer) async {
    if (medicoId == null) return;

    final prefs = await SharedPreferences.getInstance();
    final disponible = prefs.getBool("disponible") ?? false;

    if (!disponible || !wsConectado) return;

    try {
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      await enviarUbicacionCoords(
        medicoId!,
        pos.latitude,
        pos.longitude,
        "BG timer",
      );

      await http.post(
        Uri.parse(
          "https://docya-railway-production.up.railway.app/medico/$medicoId/ubicacion",
        ),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"lat": pos.latitude, "lng": pos.longitude}),
      );

      print("📡 [BG] Ubicación enviada");
    } catch (e) {
      print("❌ [BG] Error ubicación: $e");
    }
  });

  //---------------------------------------------------------
  // 🛑 STOP SERVICE
  //---------------------------------------------------------
  service.on("stopService").listen((event) {
    print("🛑 [BG] Servicio detenido manualmente");
    wsConectado = false;
    iosLocationStarted = false;
    if (Platform.isIOS) {
      iosLocationSub?.cancel();
      iosLocationSub = null;
    }
    channel?.sink.close();
    service.stopSelf();
  });
}

// ==================================================
// 🔌 CONEXIÓN WEBSOCKET (RECONEXIÓN AUTOMÁTICA)
// ==================================================
void _conectarWebSocket(
  ServiceInstance service,
  String medicoId, {
  required Function(WebSocketChannel) onConnected,
  required Function() onDisconnected,
}) {
  final url =
      "wss://docya-railway-production.up.railway.app/ws/medico/$medicoId";

  print("🔌 [BG] Conectando WebSocket → $url");

  try {
    final channel = IOWebSocketChannel.connect(
      Uri.parse(url),
      pingInterval: const Duration(seconds: 20), // ← NO LO TOCAMOS
    );

    onConnected(channel);

    channel.stream.listen(
      (event) async {
        if (event == "pong") return;

        print("📩 [BG] Evento WS → $event");

        try {
          final data = jsonDecode(event);

          if (data["tipo"] == "consulta_nueva") {
            final prefs = await SharedPreferences.getInstance();
            final consultaActivaId = prefs.getString("consulta_activa_id");
            final incomingConsultaId = data["consulta_id"]?.toString();

            if (consultaActivaId != null &&
                consultaActivaId == incomingConsultaId &&
                consultaActivaId.isNotEmpty &&
                incomingConsultaId != null &&
                incomingConsultaId.isNotEmpty) {
              print(
                "🔕 [BG] consulta_nueva ignorada. activa=$consultaActivaId incoming=$incomingConsultaId",
              );
              return;
            }

            print("🔥 [BG] CONSULTA NUEVA");

            service.invoke("consulta_nueva", data);

            LocalNotification.show(
              title: "📢 Nueva consulta",
              body: "Tenés una consulta entrante",
              payload: jsonEncode(data),
              useConsultaSound: true,
            );
          }
        } catch (_) {}
      },
      onError: (_) {
        onDisconnected();
        Future.delayed(
          const Duration(seconds: 3),
          () => _conectarWebSocket(
            service,
            medicoId,
            onConnected: onConnected,
            onDisconnected: onDisconnected,
          ),
        );
      },
      onDone: () {
        onDisconnected();
        Future.delayed(
          const Duration(seconds: 3),
          () => _conectarWebSocket(
            service,
            medicoId,
            onConnected: onConnected,
            onDisconnected: onDisconnected,
          ),
        );
      },
    );
  } catch (_) {
    onDisconnected();
    Future.delayed(
      const Duration(seconds: 3),
      () => _conectarWebSocket(
        service,
        medicoId,
        onConnected: onConnected,
        onDisconnected: onDisconnected,
      ),
    );
  }
}
