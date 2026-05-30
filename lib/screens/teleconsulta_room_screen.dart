import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../globals.dart';
import 'certificado_screen.dart';
import 'medicacion_plan_screen.dart';
import 'receta_screen.dart';
import 'teleconsulta_finalizada_medico_screen.dart';

class TeleconsultaRoomScreen extends StatefulWidget {
  final int consultaId;
  final int medicoId;
  final String roomUrl;
  final String pacienteUuid;
  final String pacienteNombre;

  const TeleconsultaRoomScreen({
    super.key,
    required this.consultaId,
    required this.medicoId,
    required this.roomUrl,
    required this.pacienteUuid,
    required this.pacienteNombre,
  });

  @override
  State<TeleconsultaRoomScreen> createState() => _TeleconsultaRoomScreenState();
}

class _TeleconsultaRoomScreenState extends State<TeleconsultaRoomScreen> {
  static const Color _primary = Color(0xFF25D7C8);
  static const Color _bgBase = Color(0xFF06161D);
  static const Color _textMain = Color(0xFFE5F6F8);
  static const Color _textDark = Color(0xFF04232A);

  late final WebViewController _controller;
  Timer? _statusPoller;
  bool _loading = true;
  bool _finalizando = false;
  bool _cerrada = false;

  @override
  void initState() {
    super.initState();
    _marcarInicio();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
        ),
      );
    _configureWebViewPermissions();
    _requestPermissionsAndLoad();
    _statusPoller =
        Timer.periodic(const Duration(seconds: 4), (_) => _fetchStatus());
    _fetchStatus();
  }

  @override
  void dispose() {
    _statusPoller?.cancel();
    super.dispose();
  }

  void _configureWebViewPermissions() {
    _controller.platform.setOnPlatformPermissionRequest((request) {
      request.grant();
    });

    final platformController = _controller.platform;
    if (platformController is AndroidWebViewController) {
      platformController.setMediaPlaybackRequiresUserGesture(false);
    }
  }

  Future<void> _requestPermissionsAndLoad() async {
    final statuses = await [Permission.camera, Permission.microphone].request();
    final cameraGranted = statuses[Permission.camera]?.isGranted ?? false;
    final micGranted = statuses[Permission.microphone]?.isGranted ?? false;
    if (!cameraGranted || !micGranted) {
      await openAppSettings();
      return;
    }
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

  Future<void> _fetchStatus() async {
    if (_cerrada) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token_medico') ?? '';
      final res = await http.get(
        Uri.parse('$API_URL/teleconsultas/${widget.consultaId}'),
        headers: {if (token.isNotEmpty) 'Authorization': 'Bearer $token'},
      );
      if (res.statusCode != 200 || !mounted) return;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (data['estado'] == 'finalizada') {
        _goToFinished();
      }
    } catch (_) {
      // No cerramos la sala por una falla transitoria al consultar estado.
    }
  }

  void _goToFinished() {
    if (_cerrada || !mounted) return;
    _cerrada = true;
    _statusPoller?.cancel();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => const TeleconsultaFinalizadaMedicoScreen(),
      ),
    );
  }

  Future<void> _finalizar() async {
    if (_finalizando || _cerrada) return;
    setState(() => _finalizando = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token_medico') ?? '';
      final res = await http.post(
        Uri.parse('$API_URL/teleconsultas/${widget.consultaId}/finalizar'),
        headers: {
          'Content-Type': 'application/json',
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'medico_id': widget.medicoId}),
      );
      if (!mounted) return;
      if (res.statusCode == 200) {
        _goToFinished();
      } else {
        await _fetchStatus();
      }
    } finally {
      if (mounted) setState(() => _finalizando = false);
    }
  }

  Future<void> _abrirHerramientasClinicas() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0D1E25),
      barrierColor: Colors.black.withOpacity(0.38),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Documentos para esta consulta',
                style: GoogleFonts.manrope(
                  color: _textMain,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.pacienteNombre,
                style: GoogleFonts.manrope(
                  color: _textMain.withOpacity(0.72),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Todo lo que generes desde aca queda asociado a esta teleconsulta y el paciente lo ve en su perfil de DocYa.',
                style: GoogleFonts.manrope(
                  color: _textMain.withOpacity(0.66),
                  fontSize: 12.8,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              _toolTile(
                sheetContext,
                icon: PhosphorIconsRegular.fileText,
                title: 'Crear certificado',
                subtitle: 'Se guarda en el perfil del paciente al emitirlo.',
                page: CertificadoScreen(
                  consultaId: widget.consultaId,
                  medicoId: widget.medicoId,
                  pacienteUuid: widget.pacienteUuid,
                  pacienteNombre: widget.pacienteNombre,
                ),
              ),
              _toolTile(
                sheetContext,
                icon: PhosphorIconsRegular.pill,
                title: 'Crear receta',
                subtitle: 'El paciente la recibe en Recetas y certificados.',
                page: RecetaScreen(
                  consultaId: widget.consultaId,
                  medicoId: widget.medicoId,
                  pacienteUuid: widget.pacienteUuid,
                  pacienteNombre: widget.pacienteNombre,
                ),
              ),
              _toolTile(
                sheetContext,
                icon: PhosphorIconsRegular.firstAidKit,
                title: 'Cargar medicación',
                subtitle: 'Se agrega al pastillero del paciente.',
                page: MedicacionPlanScreen(
                  consultaId: widget.consultaId,
                  medicoId: widget.medicoId,
                  pacienteUuid: widget.pacienteUuid,
                  pacienteNombre: widget.pacienteNombre,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'No hace falta enviarlo por fuera: DocYa lo deja disponible automaticamente.',
                style: GoogleFonts.manrope(
                  color: _textMain.withOpacity(0.48),
                  fontSize: 12,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _toolTile(
    BuildContext sheetContext, {
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget page,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white.withOpacity(0.055),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            Navigator.of(sheetContext).pop();
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => page),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: _primary.withOpacity(0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: _primary, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.manrope(
                          color: _textMain,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: GoogleFonts.manrope(
                          color: _textMain.withOpacity(0.62),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<bool> _confirmarSalida() async {
    return await showDialog<bool>(
          context: context,
          barrierColor: Colors.black87,
          builder: (ctx) => AlertDialog(
            backgroundColor: const Color(0xFF102730),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            icon: const Icon(
              PhosphorIconsRegular.videoCamera,
              color: _primary,
              size: 32,
            ),
            title: Text(
              '¿Finalizar la teleconsulta?',
              textAlign: TextAlign.center,
              style: GoogleFonts.manrope(
                color: _textMain,
                fontWeight: FontWeight.w900,
                fontSize: 17,
              ),
            ),
            content: Text(
              'Si salís ahora se registrará el fin de la videollamada y el paciente será notificado.',
              textAlign: TextAlign.center,
              style: GoogleFonts.manrope(
                color: const Color(0xFF9FB6BD),
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
            actionsAlignment: MainAxisAlignment.center,
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                style: TextButton.styleFrom(
                  foregroundColor: _primary,
                  textStyle: GoogleFonts.manrope(fontWeight: FontWeight.w800),
                ),
                child: const Text('Continuar en llamada'),
              ),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFf87171),
                  textStyle: GoogleFonts.manrope(fontWeight: FontWeight.w700),
                ),
                child: const Text('Finalizar y salir'),
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final confirmar = await _confirmarSalida();
        if (confirmar && mounted) _finalizar();
      },
      child: Scaffold(
        backgroundColor: _bgBase,
        body: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(child: WebViewWidget(controller: _controller)),
              if (!_loading && !_finalizando)
                Positioned(
                  left: 16,
                  bottom: 18,
                  child: ElevatedButton.icon(
                    onPressed: _abrirHerramientasClinicas,
                    icon: const Icon(PhosphorIconsRegular.plusCircle, size: 19),
                    label: Text(
                      'Herramientas',
                      style: GoogleFonts.manrope(
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primary,
                      foregroundColor: _textDark,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ),
              if (!_loading && !_finalizando)
                Positioned(
                  right: 16,
                  bottom: 18,
                  child: ElevatedButton.icon(
                    onPressed: _finalizar,
                    icon:
                        const Icon(PhosphorIconsRegular.checkCircle, size: 19),
                    label: Text(
                      'Finalizar',
                      style: GoogleFonts.manrope(
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFf87171),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ),
              if (_loading || _finalizando)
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
                            _finalizando
                                ? 'Finalizando teleconsulta...'
                                : 'Abriendo sala segura...',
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
        ),
      ),
    );
  }
}
