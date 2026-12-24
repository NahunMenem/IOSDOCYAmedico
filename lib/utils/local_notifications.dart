import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class LocalNotification {
  static const String whatsappChannelId = 'docya_whatsapp_institucional_v1';
  static const String consultaChannelId = 'docya_consultas_v2';
  static const String consultaAndroidSound = 'docya_alert';
  static const String consultaIosSound = 'alert.caf';

  static final _plugin = FlutterLocalNotificationsPlugin();
  static Future<void> Function(String? payload)? _onTap;

  static Future<void> init(
      {Future<void> Function(String? payload)? onTap}) async {
    _onTap = onTap;
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();

    const settings = InitializationSettings(android: android, iOS: ios);

    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (response) async {
        if (_onTap != null) {
          await _onTap!(response.payload);
        }
      },
    );
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            whatsappChannelId,
            'WhatsApp de DocYa',
            importance: Importance.high,
            playSound: true,
          ),
        );
  }

  static Future<void> show({
    required String title,
    required String body,
    String? payload,
    bool useConsultaSound = false,
    bool whatsapp = false,
  }) async {
    final android = AndroidNotificationDetails(
      whatsapp
          ? whatsappChannelId
          : useConsultaSound
              ? consultaChannelId
              : 'docya_channel',
      whatsapp
          ? 'WhatsApp de DocYa'
          : useConsultaSound
              ? 'DocYa Consultas'
              : 'DocYa Notificaciones',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      sound: useConsultaSound
          ? const RawResourceAndroidNotificationSound(consultaAndroidSound)
          : null,
    );

    final ios = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      sound: useConsultaSound ? consultaIosSound : null,
    );

    final notificationDetails = NotificationDetails(android: android, iOS: ios);

    await _plugin.show(
      // Número propio: no tapa el aviso de una consulta para aceptar.
      whatsapp ? 2 : 1,
      title,
      body,
      notificationDetails,
      payload: payload,
    );
  }
}
