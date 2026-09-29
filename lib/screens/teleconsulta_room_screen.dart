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
import '../services/active_consultation_service.dart';
import 'certificado_screen.dart';
import 'historia_clinica_screen.dart';
import 'medicacion_plan_screen.dart';
import 'receta_screen.dart';
import 'recetario_orden_screen.dart';
import '../services/recetario_service.dart';
import 'teleconsulta_finalizada_medico_screen.dart';

class TeleconsultaRoomScreen extends StatefulWidget {
  final int consultaId;
  final int medicoId;
  final String roomUrl;
  final String pacienteUuid;
  final String pacienteNombre;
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
  bool _finalizando = false;
  bool _cerrada = false;

  bool get _esPediatrica =>
      widget.categoriaConsulta == 'pediatria' &&
      widget.pacienteMenorNombre.trim().isNotEmpty;

  String get _pacienteAtendido =>
      _esPediatrica ? widget.pacienteMenorNombre : widget.pacienteNombre;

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

  Future<bool> _fetchStatus() async {
    if (_cerrada) return true;
    _ping();
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token_medico') ?? '';
      final res = await http.get(
        Uri.parse('$API_URL/teleconsultas/${widget.consultaId}'),
        headers: {if (token.isNotEmpty) 'Authorization': 'Bearer $token'},
      );
      if (res.statusCode != 200 || !mounted) return false;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (data['estado'] == 'finalizada') {
        await _goToFinished();
        return true;
      }
    } catch (_) {
      // No cerramos la sala por una falla transitoria al consultar estado.
    }
    return false;
  }

  /// Heartbeat de presencia: mientras esta pantalla siga montada, el
  /// backend sabe que el medico sigue conectado (ver /{id}/ping). Si deja
  /// de llegar por ambas partes, la consulta se auto-finaliza por abandono
  /// en vez de quedar colgada para siempre.
  Future<void> _ping() async {
    if (_cerrada) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token_medico') ?? '';
      await http.post(
        Uri.parse('$API_URL/teleconsultas/${widget.consultaId}/ping'),
        headers: {
          'Content-Type': 'application/json',
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'rol': 'medico', 'medico_id': widget.medicoId}),
      );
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
    ActiveConsultationService.instance.limpiar();
    if (!mounted) return;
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
        await _goToFinished();
      } else {
        final finalizada = await _fetchStatus();
        if (!finalizada && mounted) _showFinalizarError();
      }
    } catch (_) {
      if (mounted) _showFinalizarError();
    } finally {
      if (mounted) setState(() => _finalizando = false);
    }
  }

  void _showFinalizarError() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF102730),
        content: const Text(
          'No pudimos confirmar el cierre. La teleconsulta puede seguir activa.',
        ),
        action: SnackBarAction(
          label: 'Salir al inicio',
          textColor: _primary,
          onPressed: () => Navigator.of(context).popUntil(
            (route) => route.isFirst,
          ),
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
                    icon: const Icon(
                      PhosphorIconsRegular.checkCircle,
                      size: 19,
                    ),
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
