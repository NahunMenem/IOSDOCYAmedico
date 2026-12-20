import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../globals.dart';
import '../services/active_consultation_service.dart';
import '../widgets/livekit_native_room.dart';
import 'certificado_screen.dart';
import 'historia_clinica_screen.dart';
import 'login_screen_pro.dart';
import 'medicacion_plan_screen.dart';
import 'receta_screen.dart';
import 'recetario_orden_screen.dart';
import '../services/recetario_service.dart';
import 'teleconsulta_finalizada_medico_screen.dart';
import 'whatsapp_institucional_screen.dart';

class TeleconsultaRoomScreen extends StatefulWidget {
  final int consultaId;
  final int medicoId;
  final String roomUrl;
  final String pacienteUuid;
  final String pacienteNombre;
  final String pacienteTelefono;
  final String pacienteMenorNombre;
  final String pacienteMenorDni;
  final String pacienteMenorFechaNacimiento;
  final String pacienteMenorSexo;
  final String responsableVinculo;
  final String categoriaConsulta;

  const TeleconsultaRoomScreen({
    super.key,
    required this.consultaId,
    required this.medicoId,
    required this.roomUrl,
    required this.pacienteUuid,
    required this.pacienteNombre,
    this.pacienteTelefono = '',
    this.pacienteMenorNombre = '',
    this.pacienteMenorDni = '',
    this.pacienteMenorFechaNacimiento = '',
    this.pacienteMenorSexo = '',
    this.responsableVinculo = '',
    this.categoriaConsulta = '',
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
  bool _permissionsBlocked = false;
  bool _finalizando = false;
  String? _closeToken;
  bool _cerrada = false;
  bool _statusInFlight = false;
  int _skipStatusPolls = 0;
  DateTime? _lastPingAt;
  late String _effectiveRoomUrl;
  Map<String, dynamic>? _mediaState;

  bool get _useNativeLiveKit => LiveKitNativeRoom.supports(_effectiveRoomUrl);

  bool get _esPediatrica =>
      widget.categoriaConsulta == 'pediatria' &&
      widget.pacienteMenorNombre.trim().isNotEmpty;

  String get _pacienteAtendido =>
      _esPediatrica ? widget.pacienteMenorNombre : widget.pacienteNombre;

  String get _telefonoPaciente {
    final raw = widget.pacienteTelefono.trim();
    if (raw.toLowerCase() == 'sin numero' ||
        raw.toLowerCase() == 'sin número') {
      return '';
    }
    return raw;
  }

  bool get _tieneTelefono =>
      _telefonoPaciente.replaceAll(RegExp(r'\D'), '').length >= 7;

  String get _detallePacienteAtendido {
    if (!_esPediatrica) return '';
    final partes = [
      if (widget.pacienteMenorDni.trim().isNotEmpty)
        'DNI ${widget.pacienteMenorDni}',
      if (widget.pacienteMenorFechaNacimiento.trim().isNotEmpty)
        'Nac. ${widget.pacienteMenorFechaNacimiento}',
      if (widget.pacienteMenorSexo.trim().isNotEmpty)
        'Sexo ${widget.pacienteMenorSexo}',
    ];
    return partes.join(' - ');
  }

  @override
  void initState() {
    super.initState();
    _effectiveRoomUrl = widget.roomUrl;
    ActiveConsultationService.instance.entrarEnPantallaConsulta();
    _guardarConsultaActiva();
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
    _statusPoller = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _fetchStatus(),
    );
    _fetchStatus();
  }

  Future<void> _guardarConsultaActiva() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('consulta_activa_id', widget.consultaId.toString());
  }

  @override
  void dispose() {
    _statusPoller?.cancel();
    ActiveConsultationService.instance.salirDePantallaConsulta();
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
    if (mounted) {
      setState(() {
        _loading = true;
        _permissionsBlocked = false;
      });
    }

    try {
      final statuses =
          await [Permission.camera, Permission.microphone].request();
      final micGranted = statuses[Permission.microphone]?.isGranted ?? false;
      if (!micGranted) {
        if (mounted) {
          setState(() {
            _loading = false;
            _permissionsBlocked = true;
          });
        }
        return;
      }
      if (Platform.isAndroid) {
        await Permission.bluetoothConnect.request();
      }
      if (mounted && _useNativeLiveKit) {
        setState(() => _loading = false);
      } else if (mounted) {
        await _controller.loadRequest(Uri.parse(_effectiveRoomUrl));
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _permissionsBlocked = true;
        });
      }
    }
  }

  Widget _permissionRequired() {
    return Container(
      color: _bgBase,
      padding: const EdgeInsets.all(28),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              PhosphorIconsFill.videoCamera,
              color: _primary,
              size: 52,
            ),
            const SizedBox(height: 18),
            Text(
              'Necesitamos acceso al micrófono',
              textAlign: TextAlign.center,
              style: GoogleFonts.manrope(
                color: _textMain,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Permití el micrófono para ingresar. Podés continuar con audio si la cámara no está disponible. La consulta seguirá activa.',
              textAlign: TextAlign.center,
              style: GoogleFonts.manrope(
                color: const Color(0xFF9FB6BD),
                fontSize: 14,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: _requestPermissionsAndLoad,
              icon: const Icon(PhosphorIconsBold.checkCircle),
              label: const Text('Permitir y volver a intentar'),
              style: FilledButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: _textDark,
                minimumSize: const Size(double.infinity, 52),
              ),
            ),
            const SizedBox(height: 10),
            const TextButton(
              onPressed: openAppSettings,
              child: Text('Abrir ajustes de la aplicación'),
            ),
          ],
        ),
      ),
    );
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

  Future<bool> _fetchStatus() async {
    if (_cerrada) return true;
    if (_statusInFlight) return false;
    if (_skipStatusPolls > 0) {
      _skipStatusPolls--;
      return false;
    }
    _statusInFlight = true;
    try {
      final now = DateTime.now();
      if (_lastPingAt == null || now.difference(_lastPingAt!).inSeconds >= 16) {
        _lastPingAt = now;
        await _ping();
      }
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token_medico') ?? '';
      final res = await http.get(
        Uri.parse(
            '$API_URL/teleconsultas/${widget.consultaId}?medico_id=${widget.medicoId}'),
        headers: {if (token.isNotEmpty) 'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 8));
      if (res.statusCode == 503) {
        _skipStatusPolls = 2;
        return false;
      }
      if (res.statusCode != 200 || !mounted) return false;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (data['close_token'] case final String token when token.isNotEmpty) {
        _closeToken = token;
      }
      await _applyRoom(data);
      if (data['estado'] == 'finalizada') {
        await _goToFinished();
        return true;
      }
    } catch (_) {
      // No cerramos la sala por una falla transitoria al consultar estado.
    } finally {
      _statusInFlight = false;
    }
    return false;
  }

  Future<void> _applyRoom(Map<String, dynamic> data) async {
    final next = (data['video_url'] ?? data['daily_room_url'] ?? '').toString();
    if (next.isEmpty || !mounted || next == _effectiveRoomUrl) return;
    // Fresh tickets may change on each poll; this is not a room transition.
    if (LiveKitNativeRoom.supports(next) &&
        LiveKitNativeRoom.supports(_effectiveRoomUrl) &&
        Uri.parse(next).replace(fragment: '').toString() ==
            Uri.parse(_effectiveRoomUrl).replace(fragment: '').toString())
      return;
    if (!next.startsWith('https://')) return;
    _mediaState = null;
    setState(() {
      _effectiveRoomUrl = next;
      _loading = true;
    });
    if (!_useNativeLiveKit) await _controller.loadRequest(Uri.parse(next));
  }

  Future<void> _recoverVideo() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token_medico') ?? '';
    final response = await http
        .post(
          Uri.parse(
              '$API_URL/teleconsultas/${widget.consultaId}/video/recover'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token'
          },
          body: jsonEncode({'rol': 'medico', 'medico_id': widget.medicoId}),
        )
        .timeout(const Duration(seconds: 25));
    if (response.statusCode != 200)
      throw Exception('No se pudo recuperar la sala');
    await _applyRoom(jsonDecode(response.body) as Map<String, dynamic>);
  }

  /// Presence only proves this screen is open. Optional SDK media fields
  /// report publication/subscription; they do not prove audible sound.
  /// Missing pings never end the consultation automatically.
  Future<void> _ping() async {
    if (_cerrada) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token_medico') ?? '';
      await http
          .post(
            Uri.parse('$API_URL/teleconsultas/${widget.consultaId}/ping'),
            headers: {
              'Content-Type': 'application/json',
              if (token.isNotEmpty) 'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'rol': 'medico',
              'medico_id': widget.medicoId,
              if (_mediaState != null) 'media': _mediaState
            }),
          )
          .timeout(const Duration(seconds: 8));
    } catch (_) {
      // Un ping perdido no es grave; el proximo poll lo reintenta.
    }
  }

  Future<void> _goToFinished() async {
    if (_cerrada || !mounted) return;
    _cerrada = true;
    _statusPoller?.cancel();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('consulta_activa_id');
    ActiveConsultationService.instance.limpiar(consultaId: widget.consultaId);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => TeleconsultaFinalizadaMedicoScreen(
          medicoId: widget.medicoId,
        ),
      ),
    );
  }

  Future<void> _finalizar() async {
    if (_finalizando || _cerrada) return;
    setState(() => _finalizando = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = (prefs.getString('auth_token_medico') ?? '').trim();
      final res = await http.post(
        Uri.parse('$API_URL/teleconsultas/${widget.consultaId}/finalizar'),
        headers: {
          'Content-Type': 'application/json',
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'medico_id': widget.medicoId,
          if (_closeToken != null) 'close_token': _closeToken,
        }),
      ).timeout(const Duration(seconds: 15));
      if (!mounted || _cerrada) return;
      if (res.statusCode == 200) {
        await _goToFinished();
      } else if (res.statusCode == 401 || res.statusCode == 403) {
        _showFinalizarError(needsLogin: true);
      } else if (!await _fetchStatus() && mounted && !_cerrada) {
        _showFinalizarError();
      }
    } catch (_) {
      // La API pudo haber confirmado el cierre antes de perderse la respuesta.
      if (mounted && !_cerrada && !await _fetchStatus() && mounted && !_cerrada) {
        _showFinalizarError();
      }
    } finally {
      if (mounted) setState(() => _finalizando = false);
    }
  }

  Future<void> _llamarPaciente() async {
    if (!_tieneTelefono) return;
    final uri = Uri(scheme: 'tel', path: _telefonoPaciente);
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) _mostrarErrorContacto();
  }

  Future<void> _escribirWhatsApp() async {
    if (!_tieneTelefono) return;
    final telefono = _telefonoPaciente.replaceAll(RegExp(r'\D'), '');
    final mensaje = Uri.encodeComponent(
      'Hola ${_pacienteAtendido}, soy tu médico de DocYa. '
      'Tuvimos un inconveniente de conexión durante la teleconsulta.',
    );
    final opened = await launchUrl(
      Uri.parse('https://wa.me/$telefono?text=$mensaje'),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) _mostrarErrorContacto();
  }

  void _mostrarErrorContacto() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('No se pudo abrir la aplicación de contacto.')),
    );
  }

  Future<void> _abrirContactoPaciente() async {
    final institucional = whatsappInstitucionalDisponible(widget.consultaId);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF102730),
      barrierColor: Colors.black.withOpacity(0.42),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFF789099).withOpacity(0.7),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Contactar al paciente',
                      style: GoogleFonts.manrope(
                        color: _textMain,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    icon: const Icon(Icons.close_rounded),
                    color: _textMain,
                  ),
                ],
              ),
              Text(
                _tieneTelefono
                    ? 'Si tenés problemas con la videollamada, podés seguir en contacto con $_pacienteAtendido por otro medio. La teleconsulta continúa activa.'
                    : 'El paciente no tiene un teléfono disponible para contacto.',
                style: GoogleFonts.manrope(
                  color: const Color(0xFF9FB6BD),
                  fontSize: 13,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _tieneTelefono
                          ? () async {
                              Navigator.of(sheetContext).pop();
                              await _llamarPaciente();
                            }
                          : null,
                      icon: const Icon(PhosphorIconsRegular.phoneCall),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Llamar por teléfono'),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF14865A),
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(52),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _tieneTelefono
                          ? () async {
                              Navigator.of(sheetContext).pop();
                              await _escribirWhatsApp();
                            }
                          : null,
                      icon: const Icon(PhosphorIconsRegular.whatsappLogo),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Abrir WhatsApp'),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF20C96B),
                        foregroundColor: const Color(0xFF04232A),
                        minimumSize: const Size.fromHeight(52),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                    ),
                  ),
                ],
              ),
              FutureBuilder<bool>(
                future: institucional,
                builder: (_, snapshot) {
                  if (snapshot.data != true) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          Navigator.of(context).push(MaterialPageRoute<void>(
                            builder: (_) => WhatsappInstitucionalScreen(
                              consultaId: widget.consultaId,
                            ),
                          ));
                        },
                        icon: const Icon(PhosphorIconsRegular.whatsappLogo),
                        label: const Text('Contactar por WhatsApp de DocYa'),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showFinalizarError({bool needsLogin = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF102730),
        content: Text(needsLogin
            ? 'Volvé a iniciar sesión para retomar y cerrar la teleconsulta.'
            : 'El cierre todavía no está confirmado. Podés reintentar desde esta sala.'),
        action: SnackBarAction(
          label: needsLogin ? 'Iniciar sesión' : 'Reintentar cierre',
          textColor: _primary,
          onPressed: needsLogin
              ? () => Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const LoginScreenPro()),
                    (_) => false,
                  )
              : () => unawaited(_finalizar()),
        ),
      ),
    );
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
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Herramientas de la consulta',
                  style: GoogleFonts.manrope(
                    color: _textMain,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _pacienteAtendido,
                  style: GoogleFonts.manrope(
                    color: _textMain.withOpacity(0.72),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (_esPediatrica) ...[
                  const SizedBox(height: 4),
                  Text(
                    [
                      if (_detallePacienteAtendido.isNotEmpty)
                        _detallePacienteAtendido,
                      'Responsable: ${widget.pacienteNombre}',
                      if (widget.responsableVinculo.trim().isNotEmpty)
                        widget.responsableVinculo,
                    ].join(' - '),
                    style: GoogleFonts.manrope(
                      color: _primary.withOpacity(0.9),
                      fontSize: 12.3,
                      height: 1.35,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  'Carga la historia clinica y genera certificados, recetas, ordenes o medicacion sin salir de la teleconsulta.',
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
                  icon: PhosphorIconsRegular.book,
                  title: 'Historia clinica',
                  subtitle: 'Carga motivo, diagnostico, signos y examen.',
                  page: HistoriaClinicaScreen(
                    consultaId: widget.consultaId,
                    medicoId: widget.medicoId,
                    pacienteUuid: widget.pacienteUuid,
                    pacienteNombreAtendido: _pacienteAtendido,
                    pacienteDetalleAtendido: _detallePacienteAtendido,
                    responsableNombre: widget.pacienteNombre,
                    responsableVinculo: widget.responsableVinculo,
                    esPediatrica: _esPediatrica,
                  ),
                ),
                _toolTile(
                  sheetContext,
                  icon: PhosphorIconsRegular.fileText,
                  title: 'Crear certificado',
                  subtitle: 'Se guarda en el perfil del paciente al emitirlo.',
                  page: CertificadoScreen(
                    consultaId: widget.consultaId,
                    medicoId: widget.medicoId,
                    pacienteUuid: widget.pacienteUuid,
                    pacienteNombre: _pacienteAtendido,
                    pacienteDetalle: _detallePacienteAtendido,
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
                    pacienteNombre: _pacienteAtendido,
                    pacienteDetalle: _detallePacienteAtendido,
                  ),
                ),
                _toolTile(
                  sheetContext,
                  icon: PhosphorIconsRegular.clipboardText,
                  title: 'Crear orden medica',
                  subtitle: 'Genera una orden desde el recetario digital.',
                  page: _OrdenDesdeTeleconsultaScreen(
                    pacienteUuid: widget.pacienteUuid,
                    consultaId: widget.consultaId,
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
                    pacienteNombre: _pacienteAtendido,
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
          onTap: () async {
            Navigator.of(sheetContext).pop();
            // Mantiene el WebView de Daily montado y visible por detrás de la
            // herramienta. Al navegar a otra ruta el WebView podía pausar su
            // render de video y el paciente veía la cámara del médico negra.
            await Future<void>.delayed(const Duration(milliseconds: 120));
            if (!mounted) return;
            await showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              useSafeArea: true,
              backgroundColor: Colors.transparent,
              barrierColor: Colors.black.withOpacity(0.16),
              builder: (toolContext) => FractionallySizedBox(
                heightFactor: 0.90,
                alignment: Alignment.bottomCenter,
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                  child: page,
                ),
              ),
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
              Positioned.fill(
                child: _useNativeLiveKit
                    ? LiveKitNativeRoom(
                        key: ValueKey(_effectiveRoomUrl),
                        roomUrl: _effectiveRoomUrl,
                        onRecover: _recoverVideo,
                        onMediaState: (state) => _mediaState = state,
                        apiBaseUrl: API_URL,
                        controlsBottom: 82,
                      )
                    : WebViewWidget(controller: _controller),
              ),
              if (_permissionsBlocked)
                Positioned.fill(child: _permissionRequired()),
              if (!_loading && !_permissionsBlocked && !_finalizando)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 18,
                  child: Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _abrirHerramientasClinicas,
                          icon: const Icon(
                            PhosphorIconsRegular.plusCircle,
                            size: 18,
                          ),
                          label: Text(
                            'Herramientas',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.manrope(
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _primary,
                            foregroundColor: _textDark,
                            elevation: 0,
                            minimumSize: const Size(0, 50),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 102,
                        height: 50,
                        child: Material(
                          color: const Color(0xFF102730).withOpacity(0.96),
                          shape: const StadiumBorder(),
                          child: InkWell(
                            onTap: _abrirContactoPaciente,
                            customBorder: const StadiumBorder(),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  PhosphorIconsRegular.phoneCall,
                                  color: _tieneTelefono
                                      ? _primary
                                      : const Color(0xFF9FB6BD),
                                  size: 17,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'Contactar',
                                  style: GoogleFonts.manrope(
                                    color: _textMain,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _finalizar,
                          icon: const Icon(
                            PhosphorIconsRegular.checkCircle,
                            size: 18,
                          ),
                          label: Text(
                            'Finalizar',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.manrope(
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFf87171),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            minimumSize: const Size(0, 50),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                    ],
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

class _OrdenDesdeTeleconsultaScreen extends StatefulWidget {
  final String pacienteUuid;
  final int consultaId;

  const _OrdenDesdeTeleconsultaScreen({
    required this.pacienteUuid,
    required this.consultaId,
  });

  @override
  State<_OrdenDesdeTeleconsultaScreen> createState() =>
      _OrdenDesdeTeleconsultaScreenState();
}

class _OrdenDesdeTeleconsultaScreenState
    extends State<_OrdenDesdeTeleconsultaScreen> {
  late final Future<RecetarioPaciente> _pacienteFuture;

  static const Color _primary = Color(0xFF25D7C8);
  static const Color _bgBase = Color(0xFF06161D);
  static const Color _textMain = Color(0xFFE5F6F8);

  @override
  void initState() {
    super.initState();
    _pacienteFuture = _cargarPaciente();
  }

  Future<RecetarioPaciente> _cargarPaciente() async {
    final service = RecetarioService.instance;
    final perfil = await service.getPacienteDesdeConsulta(widget.pacienteUuid);
    final pacienteId =
        await service.ensurePacienteDesdeConsulta(widget.pacienteUuid);

    return RecetarioPaciente(
      id: pacienteId,
      nombre: perfil.nombre,
      apellido: perfil.apellido,
      tipoDocumento: perfil.tipoDocumento,
      nroDocumento: perfil.nroDocumento,
      sexo: perfil.sexo,
      fechaNacimiento: perfil.fechaNacimiento,
      telefono: perfil.telefono,
      email: perfil.email,
      obraSocial: perfil.obraSocial,
      plan: perfil.plan,
      nroCredencial: perfil.nroCredencial,
      pacienteUuid: perfil.pacienteUuid,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<RecetarioPaciente>(
      future: _pacienteFuture,
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return RecetarioOrdenScreen(
            paciente: snapshot.data!,
            consultaId: widget.consultaId,
          );
        }

        final error = snapshot.error;
        return Scaffold(
          backgroundColor: _bgBase,
          appBar: AppBar(
            title: Text(
              'Orden medica',
              style: GoogleFonts.manrope(fontWeight: FontWeight.w800),
            ),
            centerTitle: true,
            backgroundColor: Colors.transparent,
            elevation: 0,
            foregroundColor: _textMain,
          ),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: error == null
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(color: _primary),
                        const SizedBox(height: 16),
                        Text(
                          'Cargando datos del paciente...',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.manrope(
                            color: _textMain,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          PhosphorIconsRegular.warningCircle,
                          color: Color(0xFFf87171),
                          size: 36,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'No se pudo preparar la orden medica',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.manrope(
                            color: _textMain,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          error.toString().replaceFirst('Exception: ', ''),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.manrope(
                            color: _textMain.withValues(alpha: 0.68),
                            fontSize: 13,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }
}
