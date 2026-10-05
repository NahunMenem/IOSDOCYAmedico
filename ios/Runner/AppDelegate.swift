import UIKit
import Flutter
import FirebaseCore
import FirebaseMessaging
import UserNotifications
import flutter_background_service_ios
import GoogleMaps   // 👈

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // 🌍 Inicializa Google Maps
    GMSServices.provideAPIKey("AIzaSyCFIcKWsafHQ_6yyWsnMmjPpuC23I8Bt2c")

    // 🔑 Inicializa Firebase
    FirebaseApp.configure()

    // 🔔 Notificaciones push
    if #available(iOS 10.0, *) {
      UNUserNotificationCenter.current().delegate = self
      let authOptions: UNAuthorizationOptions = [.alert, .badge, .sound]
      UNUserNotificationCenter.current().requestAuthorization(
        options: authOptions,
        completionHandler: { granted, error in
          if let error = error {
            print("Error al pedir permisos de notificación: \(error)")
          }
        }
      )
    } else {
      let settings = UIUserNotificationSettings(types: [.alert, .badge, .sound], categories: nil)
      application.registerUserNotificationSettings(settings)
    }

    application.registerForRemoteNotifications()

    // Remove callbacks persisted by older builds: the unused background service
    // must not spawn another engine and replace WebRTC's singleton during calls.
    UserDefaults.standard.removeObject(forKey: "background_callback_handle")
    UserDefaults.standard.removeObject(forKey: "foreground_callback_handle")

    // 🔗 Plugins Flutter
    GeneratedPluginRegistrant.register(with: self)
    if #available(iOS 16.1, *),
       let controller = window?.rootViewController as? FlutterViewController {
      DocYaLiveActivityManager.shared.configure(with: controller)
    }
    application.setMinimumBackgroundFetchInterval(UIApplication.backgroundFetchIntervalNever)

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func application(_ application: UIApplication,
    didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
  ) {
    Messaging.messaging().apnsToken = deviceToken
    super.application(application, didRegisterForRemoteNotificationsWithDeviceToken: deviceToken)
  }
}


    
