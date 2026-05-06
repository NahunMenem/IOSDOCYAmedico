import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../globals.dart';

class TeleconsultaRoomScreen extends StatefulWidget {
  final int consultaId;
  final int medicoId;
  final String roomUrl;

  const TeleconsultaRoomScreen({
    super.key,
    required this.consultaId,
    required this.medicoId,
    required this.roomUrl,
  });

  @override
  State<TeleconsultaRoomScreen> createState() => _TeleconsultaRoomScreenState();
}

class _TeleconsultaRoomScreenState extends State<TeleconsultaRoomScreen> {
  static const Color _primary = Color(0xFF25D7C8);
  static const Color _bgBase = Color(0xFF06161D);
  static const Color _textMain = Color(0xFFE5F6F8);
  static const Color _textMuted = Color(0xFF9FB6BD);
  static const Color _danger = Color(0xFFF97373);

  late final WebViewController _controller;
  bool _loading = true;
  bool _finalizando = false;

  @override
  void initState() {
    super.initState();
    _marcarInicio();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setOnPlatformPermissionRequest((request) => request.grant())
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
        ),
      );
    _requestPermissionsAndLoad();
  }

  Future<void> _requestPermissionsAndLoad() async {
    await [Permission.camera, Permission.microphone].request();
    if (mounted) {
      _controller.loadRequest(Uri.parse(widget.roomUrl));
    }
  }

  Future<void> _marcarInicio() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token_medico') ?? '';
    await http.post(
      Uri.parse('$API_URL/teleconsultas/${widget.consultaId}/iniciar-video'),
      headers: {
        'Content-Type': 'application/json',
        if (token.isNotEmpty) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'medico_id': widget.medicoId}),
    );
  }

  Future<void> _finalizar() async {
    if (_finalizando) return;
    setState(() => _finalizando = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token_medico') ?? '';
      await http.post(
        Uri.parse('$API_URL/teleconsultas/${widget.consultaId}/finalizar'),
        headers: {
          'Content-Type': 'application/json',
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'medico_id': widget.medicoId}),
      );
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    } finally {
      if (mounted) setState(() => _finalizando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgBase,
      body: Stack(
        children: [
          Positioned.fill(child: WebViewWidget(controller: _controller)),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                    decoration: BoxDecoration(
                      color: _bgBase.withOpacity(0.78),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: Colors.white.withOpacity(0.10)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: _primary.withOpacity(0.16),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            PhosphorIconsFill.videoCamera,
                            color: _primary,
                            size: 21,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Teleconsulta activa',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.manrope(
                                  color: _textMain,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'Consulta #${widget.consultaId}',
                                style: GoogleFonts.manrope(
                                  color: _textMuted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        TextButton.icon(
                          onPressed: _finalizando ? null : _finalizar,
                          icon: _finalizando
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: _danger,
                                  ),
                                )
                              : const Icon(
                                  PhosphorIconsRegular.checkCircle,
                                  size: 18,
                                ),
                          label: const Text('Finalizar'),
                          style: TextButton.styleFrom(
                            foregroundColor: _danger,
                            disabledForegroundColor: _danger.withOpacity(0.65),
                            backgroundColor: _danger.withOpacity(0.12),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (_loading)
            Positioned.fill(
              child: Container(
                color: _bgBase,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(color: _primary),
                      const SizedBox(height: 16),
                      Text(
                        'Abriendo sala segura...',
                        style: GoogleFonts.manrope(
                          color: _textMain,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
