// ==========================================================
// DOCYA PRO – MAIN DEFINITIVO iOS + ANDROID (ESTABLE)
// ==========================================================

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:permission_handler/permission_handler.dart';

import 'services/background_service.dart';
import 'utils/local_notifications.dart';

import 'package:docya_pro/theme/docya_theme.dart';
import 'screens/splash_pro.dart';
import 'screens/chat_medico_screen.dart';
import 'widgets/consulta_entrante_modal.dart';

// Navegación global
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

// ==========================================================
// 🔔 FCM BACKGROUND HANDLER (NO UI)
// ==========================================================
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();

  if (message.data["tipo"] == "consulta_nueva") {
    await LocalNotification.show(
      title: "Nueva consulta entrante",
      body: "Tenés una consulta para aceptar",
    );
  }

  if (message.data["tipo"] == "nuevo_mensaje") {
    await LocalNotification.show(
      title: "Nuevo mensaje",
      body: message.data["mensaje"] ?? "Tenés un mensaje nuevo",
    );
  }
}

// ==========================================================
// 🚀 MAIN
// ==========================================================
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 🔔 Notificaciones locales (UNA SOLA VEZ)
  await LocalNotification.init();

  // 🔥 Background service (NO rompe iOS)
  await initializeService();

  // 🔥 Firebase
  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(
    _firebaseMessagingBackgroundHandler,
  );

  runApp(const DocYaApp());

  // 🔔 FCM foreground / tap
  NotificationService.init();
}

// ==========================================================
// APP
// ==========================================================
class DocYaApp extends StatelessWidget {
  const DocYaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DocYa Pro',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: DocYaTheme.light,
      darkTheme: DocYaTheme.dark,
      themeMode: ThemeMode.dark,
      home: const SplashPro(),
    );
  }
}

// ==========================================================
// 🔔 NOTIFICATION SERVICE (iOS + ANDROID)
// ==========================================================
class NotificationService {
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  static Future<void> init() async {
    // iOS permissions
    await Permission.notification.request();

    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    debugPrint("🔔 Permisos: ${settings.authorizationStatus}");

    // Token
    final token = await _messaging.getToken();
    debugPrint("🔑 FCM Token: $token");

    // APP CERRADA
    final initial = await _messaging.getInitialMessage();
    if (initial != null) {
      _handlePush(initial);
    }

    // FOREGROUND
    FirebaseMessaging.onMessage.listen(_handlePush);

    // TAP NOTIFICACIÓN
    FirebaseMessaging.onMessageOpenedApp.listen(_handlePush);

    // iOS APNS fix
    await _fixAPNS();
  }

  static void _handlePush(RemoteMessage message) {
    final data = message.data;

    // CONSULTA
    if (data["tipo"] == "consulta_nueva") {
      final profesionalId =
          data["medico_id"] ?? data["enfermero_id"];

      // Solo mostrar modal si la app está viva
      if (navigatorKey.currentContext != null && profesionalId != null) {
        mostrarConsultaEntrante(
          navigatorKey.currentContext!,
          profesionalId.toString(),
        );
      }

      LocalNotification.show(
        title: "Nueva consulta entrante",
        body: "Tenés una consulta para aceptar",
      );
    }

    // CHAT
    if (data["tipo"] == "nuevo_mensaje") {
      LocalNotification.show(
        title: "Nuevo mensaje",
        body: data["mensaje"] ?? "Tenés un mensaje nuevo",
      );
    }
  }

  static Future<void> _fixAPNS() async {
    debugPrint("🍏 Esperando APNS…");

    String? apns = await FirebaseMessaging.instance.getAPNSToken();
    int retry = 0;

    while (apns == null && retry < 8) {
      await Future.delayed(const Duration(milliseconds: 500));
      apns = await FirebaseMessaging.instance.getAPNSToken();
      retry++;
    }

    debugPrint("🍏 APNS Token: $apns");
    debugPrint(
      "🔥 FCM Token final: ${await FirebaseMessaging.instance.getToken()}",
    );
  }
}
