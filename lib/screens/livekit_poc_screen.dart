import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

class LiveKitPocScreen extends StatefulWidget {
  final String url;

  const LiveKitPocScreen({super.key, required this.url});

  @override
  State<LiveKitPocScreen> createState() => _LiveKitPocScreenState();
}

class _LiveKitPocScreenState extends State<LiveKitPocScreen> {
  late final WebViewController _controller;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onPageFinished: (_) {
          if (mounted) setState(() => _loading = false);
        },
        onWebResourceError: (error) {
          if (mounted) setState(() => _error = error.description);
        },
      ));
    _controller.platform
        .setOnPlatformPermissionRequest((request) => request.grant());
    final platform = _controller.platform;
    if (platform is AndroidWebViewController) {
      platform.setMediaPlaybackRequiresUserGesture(false);
    }
    _requestAndLoad();
  }

  Future<void> _requestAndLoad() async {
    final statuses = await [Permission.camera, Permission.microphone].request();
    if (!(statuses[Permission.camera]?.isGranted ?? false) ||
        !(statuses[Permission.microphone]?.isGranted ?? false)) {
      if (mounted) setState(() => _error = 'Cámara o micrófono sin permiso');
      return;
    }
    await _controller.loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF06161D),
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(child: WebViewWidget(controller: _controller)),
            if (_loading)
              const Positioned.fill(
                child: ColoredBox(
                  color: Color(0xFF06161D),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
            if (_error != null)
              Positioned.fill(
                child: ColoredBox(
                  color: const Color(0xFF06161D),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'No se pudo abrir la PoC:\n$_error\n\n${widget.url}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
