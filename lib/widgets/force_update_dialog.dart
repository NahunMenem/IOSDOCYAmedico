import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class ForceUpdateDialog extends StatelessWidget {
  static const String _androidPlayStoreUrl =
      'https://play.google.com/store/apps/details?id=com.docya.pro';
  final String mensaje;
  final String urlAndroid;
  final String urlIos;

  const ForceUpdateDialog({
    super.key,
    required this.mensaje,
    required this.urlAndroid,
    required this.urlIos,
  });

  String _resolveStoreUrl(TargetPlatform platform) {
    if (platform == TargetPlatform.android) {
      final normalizedAndroidUrl = urlAndroid.trim();
      return normalizedAndroidUrl.isEmpty
          ? _androidPlayStoreUrl
          : normalizedAndroidUrl;
    }
    return urlIos;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        backgroundColor: Colors.black87,
        title: const Text(
          "Actualización requerida",
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          mensaje,
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              final url = _resolveStoreUrl(Theme.of(context).platform);
              launchUrl(
                Uri.parse(url),
                mode: LaunchMode.externalApplication,
              );
            },
            child: const Text("Actualizar"),
          ),
        ],
      ),
    );
  }
}
