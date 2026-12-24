// ==========================================================
// DOCYA PRO – MAIN DEFINITIVO iOS + ANDROID (ESTABLE)
// Fix: modal de consulta no se abría al tocar notificación
// ==========================================================

import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:google_maps_flutter_android/google_maps_flutter_android.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'services/active_consultation_service.dart';
import 'services/background_service.dart';
import 'services/consulta_navigation.dart';
import 'services/live_activity_service.dart';
import 'utils/local_notifications.dart';

import 'package:docya_pro/theme/docya_theme.dart';
import 'screens/splash_pro.dart';
import 'screens/chat_medico_screen.dart';
import 'screens/whatsapp_institucional_screen.dart';
import 'screens/teleconsultas_pendientes_screen.dart';
import 'screens/livekit_poc_screen.dart';
import 'widgets/active_consultation_bar.dart';
import 'widgets/consulta_entrante_modal.dart';

// Navegación global
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

// ==========================================================
// 🔔 FCM BACKGROUND HANDLER (NO UI — corre en isolate separado)
// ==========================================================
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();

  if (message.data["tipo"] == "consulta_nueva") {
    await LocalNotification.show(
      title: "Nueva consulta entrante",
      body: "Tenés una consulta para aceptar",
      payload: jsonEncode(message.data),
      useConsultaSound: true,
    );
  }

  if (message.data["tipo"] == "teleconsulta_disponible") {
    await LocalNotification.show(
      title: "Teleconsulta disponible",
      body:
          "Un paciente solicitó atención online. Entrá a DocYa Pro y aceptala.",
      payload: jsonEncode(message.data),
      useConsultaSound: true,
    );
  }

  if (message.data["tipo"] == "consulta_domicilio_disponible") {
    await LocalNotification.show(
      title: "Consulta a domicilio disponible",
      body:
          "Hay una consulta cercana para tomar. Entrá a DocYa Pro y aceptala.",
      payload: jsonEncode(message.data),
      useConsultaSound: true,
    );
  }

  if (message.data["tipo"] == "nuevo_mensaje") {
    await LocalNotification.show(
      title: "Nuevo mensaje",
      body: message.data["mensaje"] ?? "Tenés un mensaje nuevo",
      payload: jsonEncode(message.data),
    );
  }
}

// ==========================================================
// 🚀 MAIN
// ==========================================================
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const liveKitPocUrl = String.fromEnvironment('LIVEKIT_POC_URL');
  if (liveKitPocUrl.isNotEmpty) {
    runApp(const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: LiveKitPocScreen(url: liveKitPocUrl),
    ));
    return;
  }
  if (Platform.isAndroid) {
    final mapsImplementation = GoogleMapsFlutterPlatform.instance;
    if (mapsImplementation is GoogleMapsFlutterAndroid) {
      mapsImplementation.useAndroidViewSurface = true;
    }
  }

  // 🔔 Notificaciones locales (UNA SOLA VEZ)
  await LocalNotification.init(
      onTap: NotificationService.handleLocalNotificationTap);

  // 🔥 Background service (NO rompe iOS)
  await initializeService();

  // 🔥 Firebase
  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(
    _firebaseMessagingBackgroundHandler,
  );

  runApp(const DocYaApp());

  // 🔔 FCM foreground / tap
  // IMPORTANTE: se llama DESPUÉS de runApp() para que el navigatorKey
  // tenga tiempo de registrarse, pero los handlers que necesitan
  // mostrar UI usan addPostFrameCallback para esperar el primer frame.
  NotificationService.init();
}

// ==========================================================
// RECUPERACIÓN GLOBAL DE CONSULTA ACTIVA (DOMICILIO + TELECONSULTA)
// ==========================================================
// Punto único que consulta ActiveConsultationService.instance. Se llama
// desde el arranque de la app, al volver de background y al abrir el Home
// — así el profesional detecta solo una consulta ya asignada/en curso sin
// esperar un push nuevo y sin volver a aceptarla.
Future<void> recuperarConsultaActivaGlobalPro() async {
  final prefs = await SharedPreferences.getInstance();
  final medicoId = prefs.getString('medico_id') ?? '';
  if (medicoId.isEmpty) return;
  await ActiveConsultationService.instance.refrescar(medicoId);
  await LiveActivityService.reconcileForPhysician(medicoId);
}

Future<void> reingresarConsultaActivaPro(ActiveConsultationInfo info) async {
  final navigator = navigatorKey.currentState;
  if (navigator == null) return;
  final prefs = await SharedPreferences.getInstance();
  final medicoId = prefs.getString('medico_id') ?? '';
  if (medicoId.isEmpty) return;
  navigator.push(buildActiveConsultationRoute(info, medicoId: medicoId));
}

// ==========================================================
// APP
// ==========================================================
class DocYaApp extends StatefulWidget {
  const DocYaApp({super.key});

  @override
  State<DocYaApp> createState() => _DocYaAppState();
}

class _DocYaAppState extends State<DocYaApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    recuperarConsultaActivaGlobalPro();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      recuperarConsultaActivaGlobalPro();
    }
  }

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
      // Barra global "consulta activa": reserva su propio espacio debajo de
      // la pantalla actual. De esta forma nunca se superpone a botones,
      // chats ni acciones de la consulta.
      builder: (context, child) {
        return Column(
          children: [
            if (child != null) Expanded(child: child),
            const ActiveConsultationBar(onTap: reingresarConsultaActivaPro),
          ],
        );
      },
    );
  }
}

// ==========================================================
// 🔔 NOTIFICATION SERVICE (iOS + ANDROID)
// ==========================================================
class NotificationService {
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static String? _lastOpenedChatKey;
  static bool _backgroundConsultaListenerBound = false;

  static Future<bool> _debeIgnorarConsultaNueva(
    Map<String, dynamic> data,
  ) async {
    final consultaId = data["consulta_id"]?.toString();
    if (consultaId == null || consultaId.isEmpty) return false;

    final prefs = await SharedPreferences.getInstance();
    final activaId = prefs.getString("consulta_activa_id");

    if (activaId == null || activaId.isEmpty) return false;

    if (activaId == consultaId) {
      debugPrint(
        "🔕 Ignorando consulta_nueva repetida para consulta activa=$consultaId",
      );
      return true;
    }

    debugPrint(
      "🔕 Ignorando consulta_nueva id=$consultaId porque ya hay una consulta activa=$activaId",
    );
    return true;
  }

  static Future<void> init() async {
    try {
      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      debugPrint("🔔 Permisos FCM: ${settings.authorizationStatus}");
    } catch (e) {
      debugPrint("⚠️ No se pudieron pedir permisos FCM: $e");
    }

    try {
      final token = await _messaging.getToken();
      debugPrint("🔑 FCM Token: $token");
    } catch (e) {
      debugPrint("⚠️ No se pudo obtener FCM token: $e");
    }

    final initial = await _messaging.getInitialMessage();
    if (initial != null) {
      debugPrint("📩 Push inicial recibido: ${initial.data}");
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Future.delayed(const Duration(milliseconds: 800), () {
          _handlePush(initial, openedFromNotification: true);
        });
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    }

    FirebaseMessaging.onMessage.listen((msg) {
      debugPrint("📩 Push foreground recibido: ${msg.data}");
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _handlePush(msg);
      });
    });

    FirebaseMessaging.onMessageOpenedApp.listen((msg) {
      if (msg.data['tipo'] == 'whatsapp_institucional_mensaje') {
        _handlePush(msg, openedFromNotification: true);
        return;
      }
      debugPrint("📩 Push abierto desde background: ${msg.data}");
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _handlePush(msg, openedFromNotification: true);
      });
    });

    _bindBackgroundConsultaListener();
    await _fixAPNS();
  }

  static void _bindBackgroundConsultaListener() {
    if (_backgroundConsultaListenerBound) return;
    _backgroundConsultaListenerBound = true;

    final service = getBackgroundServiceInstance();
    service.on("consulta_nueva").listen((data) {
      debugPrint("📩 Evento consulta_nueva desde background service: $data");

      // Registrar el callback ANTES de cualquier await para no perder
      // el frame en el que se renderiza la pantalla al volver de background.
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (await _debeIgnorarConsultaNueva(Map<String, dynamic>.from(data))) {
          return;
        }
        final prefs = await SharedPreferences.getInstance();
        final profesionalId = prefs.getString("medico_id");
        if (profesionalId == null || profesionalId.isEmpty) {
          debugPrint("⚠️ No se pudo abrir modal WS: medico_id no disponible");
          return;
        }
        _mostrarModalConReintentos(
          profesionalId,
          consultaData: Map<String, dynamic>.from(data),
        );
      });
    });
  }

  static Future<void> handleLocalNotificationTap(String? payload) async {
    if (payload == null || payload.isEmpty) return;

    try {
      final data = jsonDecode(payload) as Map<String, dynamic>;
      _handlePushData(data, openedFromNotification: true);
    } catch (e) {
      debugPrint("⚠️ Payload local inválido: $e");
    }
  }

  static Future<void> _openMedicoChat(
    Map<String, dynamic> data, {
    int intentos = 0,
  }) async {
    final consultaId = int.tryParse(data["consulta_id"]?.toString() ?? "");
    if (consultaId == null) return;

    final prefs = await SharedPreferences.getInstance();
    final medicoIdRaw = prefs.getString("medico_id");
    if (medicoIdRaw == null || medicoIdRaw.isEmpty) return;

    final medicoId = int.tryParse(medicoIdRaw);
    if (medicoId == null) return;

    final nombre = prefs.getString("medico_nombre") ?? "Paciente";
    final chatKey = "$consultaId:$medicoId";

    if (_lastOpenedChatKey == chatKey) return;
    final navigator = navigatorKey.currentState;
    if (navigator == null) {
      if (intentos >= 10) {
        debugPrint("❌ No se pudo abrir el chat: navigator no disponible");
        return;
      }

      Future.delayed(const Duration(milliseconds: 300), () {
        _openMedicoChat(data, intentos: intentos + 1);
      });
      return;
    }

    _lastOpenedChatKey = chatKey;

    navigator.push(
      MaterialPageRoute(
        builder: (_) => ChatMedicoScreen(
          consultaId: consultaId,
          medicoId: medicoId,
          nombreMedico: nombre,
        ),
      ),
    );

    Future.delayed(const Duration(seconds: 2), () {
      if (_lastOpenedChatKey == chatKey) {
        _lastOpenedChatKey = null;
      }
    });
  }

  static Future<void> _openTeleconsultasPendientes({
    int intentos = 0,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final medicoIdRaw = prefs.getString("medico_id");
    final medicoId = int.tryParse(medicoIdRaw ?? "");
    if (medicoId == null) {
      debugPrint("⚠️ Push teleconsulta sin medico_id local");
      return;
    }

    final navigator = navigatorKey.currentState;
    if (navigator == null) {
      if (intentos >= 10) {
        debugPrint("❌ No se pudo abrir teleconsultas: navigator no disponible");
        return;
      }

      Future.delayed(const Duration(milliseconds: 300), () {
        _openTeleconsultasPendientes(intentos: intentos + 1);
      });
      return;
    }

    navigator.push(
      MaterialPageRoute(
        builder: (_) => TeleconsultasPendientesScreen(medicoId: medicoId),
      ),
    );
  }

  // ----------------------------------------------------------
  // HANDLER UNIFICADO
  // Todos los casos (app cerrada, background, foreground) pasan
  // por acá. Cuando llega, el widget tree ya está montado porque
  // siempre lo llamamos desde addPostFrameCallback.
  // ----------------------------------------------------------
  static void _handlePush(
    RemoteMessage message, {
    bool openedFromNotification = false,
  }) {
    final data = message.data;
    _handlePushData(data, openedFromNotification: openedFromNotification);
  }

  static final _openingInstitutionalChats = <int>{};

  /// ¿Es la pantalla que está arriba de todo? No cierra nada.
  static bool _isRouteOpen(String name) {
    var isOpen = false;
    navigatorKey.currentState?.popUntil((route) {
      isOpen = route.settings.name == name;
      return true;
    });
    return isOpen;
  }

  static Future<void> _handlePushData(
    Map<String, dynamic> data, {
    bool openedFromNotification = false,
  }) async {
    debugPrint("🧭 _handlePush: $data");

    if (data['tipo'] == 'whatsapp_institucional_mensaje') {
      final consultaId = int.tryParse(data['consulta_id']?.toString() ?? '');
      if (consultaId == null) return;
      final chatRoute = '/whatsapp-institucional/$consultaId';
      if (!openedFromNotification) {
        // Con la app abierta el sistema no muestra el push: lo mostramos acá,
        // salvo que el médico ya esté leyendo ese chat.
        if (_isRouteOpen(chatRoute)) return;
        await LocalNotification.show(
          title: "Mensaje de tu paciente",
          body: "Tenés un mensaje nuevo de WhatsApp. Tocá para responder.",
          payload: jsonEncode(data),
          whatsapp: true,
        );
        return;
      }
      if (!_openingInstitutionalChats.add(consultaId)) return;
      try {
        if (!await whatsappInstitucionalDisponible(consultaId)) {
          return;
        }
        final navigator = navigatorKey.currentState;
        if (navigator == null || !navigator.mounted) return;
        if (_isRouteOpen(chatRoute)) return;
        await navigator.push(MaterialPageRoute<void>(
          settings: RouteSettings(name: chatRoute),
          builder: (_) => WhatsappInstitucionalScreen(consultaId: consultaId),
        ));
      } finally {
        _openingInstitutionalChats.remove(consultaId);
      }
      return;
    }

    if (data["tipo"] == "confirmar_llegada") {
      if (openedFromNotification) {
        await recuperarConsultaActivaGlobalPro();
        final activa = ActiveConsultationService.instance.current;
        if (activa != null) await reingresarConsultaActivaPro(activa);
      }
      return;
    }

    // CONSULTA NUEVA
    if (data["tipo"] == "consulta_nueva") {
      if (await _debeIgnorarConsultaNueva(data)) {
        return;
      }

      final prefs = await SharedPreferences.getInstance();
      final profesionalId = data["medico_id"] ??
          data["enfermero_id"] ??
          prefs.getString("medico_id");

      if (profesionalId == null) {
        debugPrint("⚠️ Push consulta_nueva sin profesionalId");
        return;
      }

      // Solo mostrar banner si el usuario NO viene de tapear la notificación.
      // Si viene de tap, ya vio el banner; mostrarlo otra vez agrega un delay
      // innecesario (await) antes de intentar abrir el modal y genera
      // un segundo banner confuso.
      if (!openedFromNotification) {
        await LocalNotification.show(
          title: "Nueva consulta entrante",
          body: "Tenés una consulta para aceptar",
          payload: jsonEncode(data),
          useConsultaSound: true,
        );
      }

      // Mostrar modal usando el context global del navigator.
      // _mostrarModalConReintentos() maneja el caso en que
      // el context todavía no esté disponible.
      _mostrarModalConReintentos(
        profesionalId.toString(),
        consultaData: Map<String, dynamic>.from(data),
      );
    }

    if (data["tipo"] == "teleconsulta_disponible") {
      if (openedFromNotification) {
        _openTeleconsultasPendientes();
        return;
      }

      await LocalNotification.show(
        title: "Teleconsulta disponible",
        body: data["mensaje"] ??
            "Un paciente solicitó atención online. Entrá a DocYa Pro y aceptala.",
        payload: jsonEncode(data),
        useConsultaSound: true,
      );
    }

    if (data["tipo"] == "consulta_domicilio_disponible") {
      if (openedFromNotification) {
        _openTeleconsultasPendientes();
        return;
      }

      await LocalNotification.show(
        title: "Consulta a domicilio disponible",
        body: data["mensaje"] ??
            "Hay una consulta cercana para tomar. Entrá a DocYa Pro y aceptala.",
        payload: jsonEncode(data),
        useConsultaSound: true,
      );
    }

    // NUEVO MENSAJE DE CHAT
    if (data["tipo"] == "nuevo_mensaje") {
      if (openedFromNotification) {
        _openMedicoChat(data);
        return;
      }

      await LocalNotification.show(
        title: "Nuevo mensaje",
        body: data["mensaje"] ?? "Tenés un mensaje nuevo",
        payload: jsonEncode(data),
      );
    }
  }

  // ----------------------------------------------------------
  // MOSTRAR MODAL CON REINTENTOS
  // Si el context no está disponible todavía (puede pasar con
  // app cerrada en iOS con splash animado), reintenta hasta
  // 10 veces con 300ms de intervalo antes de rendirse.
  // ----------------------------------------------------------
  static void _mostrarModalConReintentos(
    String profesionalId, {
    int intentos = 0,
    Map<String, dynamic>? consultaData,
  }) {
    final ctx = navigatorKey.currentState?.overlay?.context ??
        navigatorKey.currentContext;

    if (ctx != null) {
      debugPrint(
        "🪟 Intentando abrir modal consulta para profesional $profesionalId",
      );
      mostrarConsultaEntrante(ctx, profesionalId, consultaData).then((result) {
        debugPrint("🪟 Resultado mostrarConsultaEntrante: $result");
      });
      return;
    }

    if (intentos >= 10) {
      debugPrint(
        "❌ No se pudo mostrar el modal: navigator no disponible tras 10 intentos",
      );
      return;
    }

    debugPrint(
      "⏳ Navigator aún no disponible, reintento ${intentos + 1}/10...",
    );

    Future.delayed(const Duration(milliseconds: 300), () {
      _mostrarModalConReintentos(
        profesionalId,
        intentos: intentos + 1,
        consultaData: consultaData,
      );
    });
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
