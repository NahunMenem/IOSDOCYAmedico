# Firebase OAuth Setup - DocYa Pro

Este proyecto ya tiene el flujo Google listo en código, pero hoy los archivos Firebase de `docya-pro` están incompletos para Google Sign-In.

## Qué falta hoy

- [android/app/google-services.json](/c:/Users/turko/Downloads/docya-monitoreo-main2/docya-monitoreo-main/DOCYA-PRO-MAC-IOS-master/android/app/google-services.json) tiene `oauth_client: []`
- [ios/Runner/GoogleService-Info.plist](/c:/Users/turko/Downloads/docya-monitoreo-main2/docya-monitoreo-main/DOCYA-PRO-MAC-IOS-master/ios/Runner/GoogleService-Info.plist) no tiene `CLIENT_ID`
- [ios/Runner/GoogleService-Info.plist](/c:/Users/turko/Downloads/docya-monitoreo-main2/docya-monitoreo-main/DOCYA-PRO-MAC-IOS-master/ios/Runner/GoogleService-Info.plist) no tiene `REVERSED_CLIENT_ID`

Sin eso, Google Sign-In en DocYa Pro no va a quedar estable en iOS y puede fallar también en Android.

## Proyecto correcto

- Firebase project: `docya-pro`
- Android package: `com.docya.pro`
- iOS bundle id: `com.docya.pro`

## Pasos en Firebase Console

1. Abrí Firebase Console y elegí el proyecto `docya-pro`.
2. Entrá a `Authentication > Sign-in method`.
3. Activá el proveedor `Google`.
4. En `Project settings > General`, revisá que existan estas apps:
   - Android `com.docya.pro`
   - iOS `com.docya.pro`
5. En Android agregá los fingerprints `SHA-1` y `SHA-256` del keystore que usás para debug/release.
6. Descargá de nuevo:
   - `google-services.json`
   - `GoogleService-Info.plist`
7. Reemplazá estos archivos:
   - [google-services.json](/c:/Users/turko/Downloads/docya-monitoreo-main2/docya-monitoreo-main/DOCYA-PRO-MAC-IOS-master/android/app/google-services.json)
   - [GoogleService-Info.plist](/c:/Users/turko/Downloads/docya-monitoreo-main2/docya-monitoreo-main/DOCYA-PRO-MAC-IOS-master/ios/Runner/GoogleService-Info.plist)

## Qué valores necesitás copiar

Del `GoogleService-Info.plist` nuevo:

- `CLIENT_ID`
- `REVERSED_CLIENT_ID`

Del `google-services.json` nuevo:

- web client id (`client_type: 3`)

## Dart defines para la app

La app Pro ahora toma los client IDs desde `dart-define`.

Usá este archivo como base:
- [google_oauth.example.json](/c:/Users/turko/Downloads/docya-monitoreo-main2/docya-monitoreo-main/DOCYA-PRO-MAC-IOS-master/google_oauth.example.json)

Ejemplo:

```json
{
  "DOCYA_PRO_GOOGLE_SERVER_CLIENT_ID": "tu-web-client-id.apps.googleusercontent.com",
  "DOCYA_PRO_GOOGLE_IOS_CLIENT_ID": "tu-ios-client-id.apps.googleusercontent.com"
}
```

Ejecutá:

```bash
flutter run --dart-define-from-file=google_oauth.json
```

## Railway

En Railway configurá:

```text
GOOGLE_CLIENT_IDS=tu-web-client-id.apps.googleusercontent.com
```

Si querés aceptar más de uno:

```text
GOOGLE_CLIENT_IDS=id1.apps.googleusercontent.com,id2.apps.googleusercontent.com
```

## Verificación rápida

Después de reemplazar archivos y cargar los IDs:

1. `flutter clean`
2. `flutter pub get`
3. `flutter run --dart-define-from-file=google_oauth.json`
4. Probar login Google en Android
5. Probar login Google en iPhone

## Dónde quedó el código

- [auth_service.dart](/c:/Users/turko/Downloads/docya-monitoreo-main2/docya-monitoreo-main/DOCYA-PRO-MAC-IOS-master/lib/services/auth_service.dart)
- [login_screen_pro.dart](/c:/Users/turko/Downloads/docya-monitoreo-main2/docya-monitoreo-main/DOCYA-PRO-MAC-IOS-master/lib/screens/login_screen_pro.dart)
- [auth_router.py](/c:/Users/turko/Downloads/docya-monitoreo-main2/docya-monitoreo-main/DOCYA-RAILWAY-main/auth_router.py)
