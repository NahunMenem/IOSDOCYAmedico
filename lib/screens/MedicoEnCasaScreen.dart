import 'dart:convert';
import 'dart:ui';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../widgets/docya_snackbar.dart';
import '../globals.dart';
import 'chat_medico_screen.dart';
import 'certificado_screen.dart';
import 'receta_screen.dart';
import 'historia_clinica_screen.dart';
import 'medicacion_plan_screen.dart';
import 'orden_desde_consulta_screen.dart';
import 'home_menu.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/live_activity_service.dart';

class UbicacionMedicoManager {
  final int medicoId;
  final int consultaId;
  final String baseUrl;

  StreamSubscription<Position>? _sub;
  DateTime? _lastSentAt;
  bool _sending = false;

  static const _minimumSendInterval = Duration(seconds: 5);

  UbicacionMedicoManager({
    required this.medicoId,
    required this.consultaId,
    required this.baseUrl,
  });

  void start() {
    if (_sub != null) return;

    _sub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
      ),
    ).listen((pos) async {
      final now = DateTime.now();
      if (_sending ||
          (_lastSentAt != null &&
              now.difference(_lastSentAt!) < _minimumSendInterval)) {
        return;
      }

      _sending = true;
      try {
        final body = jsonEncode({
          "lat": pos.latitude,
          "lng": pos.longitude,
          "disponible": false,
        });

        await http
            .post(
              Uri.parse("$baseUrl/consultas/$consultaId/ubicacion_medico"),
              headers: {"Content-Type": "application/json"},
              body: body,
            )
            .timeout(const Duration(seconds: 10));
        _lastSentAt = DateTime.now();
      } catch (e) {
        debugPrint("❌ Error enviando ubicación: $e");
      } finally {
        _sending = false;
      }
    });
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
    _sending = false;
  }
}

StreamSubscription<Position>? _posSub;

class MedicoEnCasaScreen extends StatefulWidget {
  final FutureOr<void> Function()? onFinalizar;
  final int consultaId;
  final int medicoId;
  final String pacienteUuid;
  final String pacienteNombre;
  final String solicitanteNombre;
  final String direccion;
  final String motivo;
  final String telefono;
  final String? pacienteFotoPerfil;
  final String categoriaConsulta;
  final String pacienteMenorNombre;
  final String pacienteMenorDni;
  final String pacienteMenorFechaNacimiento;
  final String pacienteMenorSexo;
  final String responsableVinculo;
  final double lat;
  final double lng;
  final UbicacionMedicoManager? ubicacionManager;
  final String tipo; // medico / enfermero
  final bool consultaIniciadaInicial;

  const MedicoEnCasaScreen({
    super.key,
    required this.tipo,
    required this.consultaId,
    required this.medicoId,
    required this.pacienteUuid,
    required this.pacienteNombre,
    this.solicitanteNombre = '',
    required this.direccion,
    required this.motivo,
    required this.telefono,
    this.pacienteFotoPerfil,
    this.categoriaConsulta = '',
    this.pacienteMenorNombre = '',
    this.pacienteMenorDni = '',
    this.pacienteMenorFechaNacimiento = '',
    this.pacienteMenorSexo = '',
    this.responsableVinculo = '',
    required this.lat,
    required this.lng,
    this.ubicacionManager,
    this.onFinalizar,
    this.consultaIniciadaInicial = false,
  });

  @override
  State<MedicoEnCasaScreen> createState() => _MedicoEnCasaScreenState();
}

class _MedicoEnCasaScreenState extends State<MedicoEnCasaScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;
  bool _consultaIniciada = false;
  bool _puedeIniciar = false;
  double? _distancia;
  UbicacionMedicoManager? _ubicacionManager;
  bool _pagoConfirmado = false;
  String _metodoPago = "";
  int? _montoACobrar;
  int? _honorarioProfesional;
  int? _cargoGestion;
  int _mensajesNoLeidos = 0;
  late List<Tab> _tabs;
  late List<Widget> _tabPages;
  Timer? _asignacionTimer;
  bool _consultaReasignada = false;

  bool get _esMedico {
    final tipo = widget.tipo.toLowerCase().trim();
    return tipo.contains("med") || tipo.contains("doctor") || tipo == "dr";
  }

  bool get _esPediatrica =>
      widget.categoriaConsulta == 'pediatria' &&
      widget.pacienteMenorNombre.trim().isNotEmpty;

  bool get _esOtraPersona =>
      widget.pacienteMenorNombre.trim().isNotEmpty ||
      (widget.solicitanteNombre.trim().isNotEmpty &&
          widget.solicitanteNombre.trim() != widget.pacienteNombre.trim());

  String get _pacienteAtendido => widget.pacienteMenorNombre.trim().isNotEmpty
      ? widget.pacienteMenorNombre
      : widget.pacienteNombre;

  String get _detallePacienteAtendido {
    if (widget.pacienteMenorNombre.trim().isEmpty) return '';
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

  // Paleta de Colores Clinical Etherealism
  final Color bgBase = const Color(0xFF04151C);
  final Color bgSurface = const Color(0xFF0D1E25);
  final Color primaryColor = const Color(0xFF4FDBC8);
  final Color secondaryColor = const Color(0xFF14B8A6);
  final Color accentColor = const Color(0xFF71F8E4);
  final Color textMain = const Color(0xFFD3E5EF);
  final Color textMuted = const Color(0xFFBBCAC6);
  final Color textDark = const Color(0xFF00201C);

  final Color glassBg = const Color(0xFF27373F).withOpacity(0.6);
  final Color glassBorder = const Color(0xFF3C4947).withOpacity(0.15);
  final Color glassHighlight = const Color(0xFF859490).withOpacity(0.3);

  @override
  void initState() {
    super.initState();

    debugPrint("👉 MedicoEnCasaScreen iniciado. TIPO = '${widget.tipo}'");
    _consultaIniciada = widget.consultaIniciadaInicial;

    _tabs = [];
    _tabPages = [];

    if (_esMedico) {
      _tabs.add(const Tab(
        icon: Icon(PhosphorIconsRegular.fileText),
        text: "Certificado",
      ));
      _tabPages.add(
        _tabBtn(
          context,
          "Generar Certificado",
          PhosphorIconsRegular.fileText,
          CertificadoScreen(
            consultaId: widget.consultaId,
            medicoId: widget.medicoId,
            pacienteUuid: widget.pacienteUuid,
            pacienteNombre: _pacienteAtendido,
          ),
        ),
      );

      _tabs.add(const Tab(
        icon: Icon(PhosphorIconsRegular.pill),
        text: "Receta",
      ));
      _tabPages.add(
        _tabBtn(
          context,
          "Generar Receta",
          PhosphorIconsRegular.pill,
          RecetaScreen(
            consultaId: widget.consultaId,
            medicoId: widget.medicoId,
            pacienteUuid: widget.pacienteUuid,
            pacienteNombre: _pacienteAtendido,
          ),
        ),
      );

      _tabs.add(const Tab(
        icon: Icon(PhosphorIconsRegular.clipboardText),
        text: "Orden",
      ));
      _tabPages.add(
        _tabBtn(
          context,
          "Generar orden médica",
          PhosphorIconsRegular.clipboardText,
          OrdenDesdeConsultaScreen(
            pacienteUuid: widget.pacienteUuid,
            consultaId: widget.consultaId,
            pacienteNombre: _esOtraPersona ? _pacienteAtendido : null,
            pacienteDni: _esOtraPersona ? widget.pacienteMenorDni : null,
            pacienteFechaNacimiento:
                _esOtraPersona ? widget.pacienteMenorFechaNacimiento : null,
            pacienteSexo: _esOtraPersona ? widget.pacienteMenorSexo : null,
          ),
        ),
      );

      _tabs.add(const Tab(
        icon: Icon(PhosphorIconsRegular.firstAidKit),
        text: "Medicación",
      ));
      _tabPages.add(
        _tabBtn(
          context,
          "Cargar medicación",
          PhosphorIconsRegular.firstAidKit,
          MedicacionPlanScreen(
            consultaId: widget.consultaId,
            medicoId: widget.medicoId,
            pacienteUuid: widget.pacienteUuid,
            pacienteNombre: _pacienteAtendido,
          ),
        ),
      );
    }

    _tabs.add(const Tab(
      icon: Icon(PhosphorIconsRegular.book),
      text: "Historia",
    ));
    _tabPages.add(
      _tabBtn(
        context,
        "Historia Clínica",
        PhosphorIconsRegular.book,
        HistoriaClinicaScreen(
          consultaId: widget.consultaId,
          medicoId: widget.medicoId,
          pacienteUuid: widget.pacienteUuid,
          pacienteNombreAtendido: _pacienteAtendido,
          pacienteDetalleAtendido: _detallePacienteAtendido,
          responsableNombre: widget.solicitanteNombre,
          responsableVinculo: widget.responsableVinculo,
          esPediatrica: _esPediatrica,
        ),
      ),
    );

    _tabController = TabController(length: _tabs.length, vsync: this);

    _posSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
      ),
    ).listen((pos) {
      if (!mounted) return;

      final distancia = Geolocator.distanceBetween(
        pos.latitude,
        pos.longitude,
        widget.lat,
        widget.lng,
      );

      setState(() {
        _distancia = distancia;
        _puedeIniciar = distancia <= 200;
      });
    });

    _ubicacionManager = UbicacionMedicoManager(
      medicoId: widget.medicoId,
      consultaId: widget.consultaId,
      baseUrl: "https://docya-railway-production.up.railway.app",
    );
    _ubicacionManager!.start();
    _verificarPago();
    _verificarMensajes();
    _verificarQueSigueAsignada();
    _asignacionTimer = Timer.periodic(
      const Duration(seconds: 12),
      (_) => _verificarQueSigueAsignada(),
    );
  }

  Future<void> _verificarQueSigueAsignada() async {
    if (_consultaReasignada || !mounted) return;
    try {
      final response = await http
          .get(Uri.parse('$API_URL/consultas/${widget.consultaId}'))
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200 || !mounted) return;
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final medicoActual = int.tryParse(data['medico_id']?.toString() ?? '');
      final estado = (data['estado'] ?? '').toString().toLowerCase();
      const estadosActivos = {
        'aceptada',
        'en_camino',
        'en_domicilio',
        'atendiendo'
      };
      if (medicoActual == widget.medicoId && estadosActivos.contains(estado)) {
        return;
      }

      _consultaReasignada = true;
      _asignacionTimer?.cancel();
      _ubicacionManager?.stop();
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('consulta_activa_id');
      if (!mounted) return;
      DocYaSnackbar.show(
        context,
        title: 'Consulta reasignada',
        message: 'Esta consulta fue reasignada a otro profesional.',
        type: SnackType.info,
      );
      await Future<void>.delayed(const Duration(milliseconds: 700));
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (_) {
      // Sin conexión no cerramos una consulta que podría continuar vigente.
    }
  }

  Future<void> _verificarPago() async {
    try {
      final url = Uri.parse(
          "https://docya-railway-production.up.railway.app/consultas/${widget.consultaId}/estado_pago");
      final res = await http.get(url);
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        setState(() {
          _pagoConfirmado = data["pagado"] ?? false;
          _metodoPago = data["metodo"] ?? "";
          _montoACobrar = (data["monto_a_cobrar"] as num?)?.round();
          _honorarioProfesional = (data["monto_profesional"] as num?)?.round();
          _cargoGestion = (data["cargo_gestion"] as num?)?.round();
        });
      }
    } catch (e) {
      debugPrint("⚠️ Error al verificar pago: $e");
    }
  }

  Future<void> _verificarMensajes() async {
    try {
      final url = Uri.parse(
          "https://docya-railway-production.up.railway.app/chat/${widget.consultaId}/mensajes_no_leidos?medico_id=${widget.medicoId}");
      final res = await http.get(url);
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        setState(() => _mensajesNoLeidos = data["no_leidos"] ?? 0);
      }
    } catch (e) {
      debugPrint("⚠️ Error mensajes no leídos: $e");
    }
  }

  Future<void> iniciarConsulta() async {
    try {
      final url = Uri.parse("$API_URL/consultas/${widget.consultaId}/iniciar");
      final resp = await http.post(url,
          headers: {"Content-Type": "application/json"},
          body: jsonEncode({"medico_id": widget.medicoId}));
      if (resp.statusCode == 200 && mounted) {
        setState(() => _consultaIniciada = true);
        // Flujo nuevo: el modal informa el cierre y vuelve al home.
        DocYaSnackbar.show(
          context,
          title: "✅ Consulta iniciada",
          message: "Podés comenzar con la atención",
          type: SnackType.success,
        );
      } else {
        DocYaSnackbar.show(
          context,
          title: "⚠️ Error",
          message: "No se pudo iniciar: ${resp.body}",
          type: SnackType.error,
        );
      }
    } catch (e) {
      debugPrint("Error iniciarConsulta: $e");
      if (!mounted) return;
      DocYaSnackbar.show(
        context,
        title: "Error de conexion",
        message:
            "No se pudo iniciar la consulta. Revisa internet e intenta nuevamente.",
        type: SnackType.error,
      );
    }
  }

  Future<void> marcarEnCamino() async {
    try {
      await http.post(
        Uri.parse("$API_URL/consultas/${widget.consultaId}/encamino"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"medico_id": widget.medicoId}),
      );
    } catch (e) {
      debugPrint("Error marcarEnCamino: $e");
    }
  }

  Future<void> _mostrarFinalizacionYVolverAlInicio(String nombreUsuario) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: bgSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Text(
          "Consulta finalizada",
          style: GoogleFonts.manrope(
            color: textMain,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          "Tu consulta fue finalizada correctamente. Vas a volver al inicio.",
          style: GoogleFonts.manrope(
            color: textMuted,
            fontSize: 15,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(
              "Continuar",
              style: GoogleFonts.manrope(
                color: primaryColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (!mounted) return;
    await widget.onFinalizar?.call();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => HomeMenu(
          userId: widget.medicoId.toString(),
          nombreUsuario: nombreUsuario,
        ),
      ),
      (route) => false,
    );
  }

  Future<void> finalizarConsulta() async {
    try {
      final platformName = Theme.of(context).platform.name;
      final url =
          Uri.parse("$API_URL/consultas/${widget.consultaId}/finalizar");
      final resp = await http.post(url,
          headers: {"Content-Type": "application/json"},
          body: jsonEncode({"medico_id": widget.medicoId}));

      if (resp.statusCode == 200 && mounted) {
        _ubicacionManager?.stop();
        await LiveActivityService.endConsultation(
          consultationId: widget.consultaId.toString(),
          status: 'Consulta finalizada',
        );

        final prefs = await SharedPreferences.getInstance();
        await prefs.remove("consulta_activa_id");
        await prefs.setBool("disponible", true);

        try {
          await http.post(
            Uri.parse("$API_URL/medico/${widget.medicoId}/status"),
            headers: {"Content-Type": "application/json"},
            body: jsonEncode({
              "disponible": true,
              "platform": platformName,
            }),
          );
        } catch (e) {
          debugPrint("No se pudo reactivar disponibilidad tras finalizar: $e");
        }

        final nombreUsuario = prefs.getString("medico_nombre") ?? "Profesional";
        await _mostrarFinalizacionYVolverAlInicio(nombreUsuario);
        return;

        DocYaSnackbar.show(
          context,
          title: "✅ Consulta finalizada",
          message: "Se registró correctamente la finalización",
          type: SnackType.success,
        );
      } else {
        DocYaSnackbar.show(
          context,
          title: "⚠️ Error",
          message: "No se pudo finalizar: ${resp.body}",
          type: SnackType.error,
        );
      }
    } catch (e) {
      debugPrint("Error finalizarConsulta: $e");
      if (!mounted) return;
      DocYaSnackbar.show(
        context,
        title: "Error de conexion",
        message:
            "No se pudo finalizar la consulta. Revisa internet e intenta nuevamente.",
        type: SnackType.error,
      );
    }
  }

  Future<void> _abrirEnGoogleMaps(String direccion) async {
    final query = Uri.encodeComponent(direccion);
    final googleMapsApp = Uri.parse("comgooglemaps://?q=$query");
    final geoUri = Uri.parse("geo:${widget.lat},${widget.lng}?q=$query");
    final googleMapsWeb =
        Uri.parse("https://www.google.com/maps/search/?api=1&query=$query");

    if (await canLaunchUrl(googleMapsApp)) {
      await launchUrl(googleMapsApp, mode: LaunchMode.externalApplication);
      return;
    }

    if (await canLaunchUrl(geoUri)) {
      await launchUrl(geoUri, mode: LaunchMode.externalApplication);
      return;
    }

    if (await canLaunchUrl(googleMapsWeb)) {
      await launchUrl(googleMapsWeb, mode: LaunchMode.externalApplication);
      return;
    }

    if (!mounted) return;
    DocYaSnackbar.show(
      context,
      title: "No se pudo abrir el mapa",
      message: "Verificá que tengas una app de mapas instalada.",
      type: SnackType.error,
    );
  }

  String? get _telefonoMarcable {
    final digits = widget.telefono.replaceAll(RegExp(r'[^0-9+]'), '');
    return digits.isEmpty || digits == 'Sinnumero' ? null : digits;
  }

  Future<void> _llamarPaciente() async {
    final telefono = _telefonoMarcable;
    if (telefono == null) return _mostrarContactoNoDisponible();
    final uri = Uri(scheme: 'tel', path: telefono);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      return;
    }
    if (mounted) _mostrarContactoNoDisponible();
  }

  Future<void> _hablarPorWhatsApp() async {
    final telefono = _telefonoMarcable;
    if (telefono == null) return _mostrarContactoNoDisponible();
    final soloDigitos = telefono.replaceAll(RegExp(r'[^0-9]'), '');
    final uri = Uri.parse('https://wa.me/$soloDigitos');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      return;
    }
    if (mounted) _mostrarContactoNoDisponible();
  }

  void _mostrarContactoNoDisponible() {
    DocYaSnackbar.show(
      context,
      title: 'Teléfono no disponible',
      message: 'El paciente no tiene un número válido para contactar.',
      type: SnackType.error,
    );
  }

  Widget _avatarPaciente() {
    final foto = widget.pacienteFotoPerfil?.trim();
    return Container(
      width: 56,
      height: 56,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: primaryColor.withOpacity(0.15),
      ),
      child: foto == null || foto.isEmpty
          ? Icon(PhosphorIconsRegular.user, color: primaryColor, size: 28)
          : Image.network(
              foto,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Icon(
                PhosphorIconsRegular.user,
                color: primaryColor,
                size: 28,
              ),
            ),
    );
  }

  // ===================================================
  // 🎨 INTERFAZ - CLINICAL ETHEREALISM
  // ===================================================
  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        DocYaSnackbar.show(
          context,
          title: "⛔ Acción no permitida",
          message: "No podés salir hasta finalizar la consulta.",
          type: SnackType.warning,
        );
        return false;
      },
      child: Scaffold(
        extendBodyBehindAppBar: true,
        backgroundColor: bgBase,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Image.asset("assets/docyapro_definitivo.png", height: 38),
          centerTitle: true,
          backgroundColor: bgBase.withOpacity(0.85),
          flexibleSpace: ClipRRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Container(color: Colors.transparent),
            ),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1.0),
            child: Container(color: glassBorder, height: 1.0),
          ),
          elevation: 0,
          actions: [
            Stack(
              children: [
                IconButton(
                  icon: Icon(
                    PhosphorIconsRegular.chatCircleText,
                    color: textMain,
                  ),
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChatMedicoScreen(
                          consultaId: widget.consultaId,
                          medicoId: widget.medicoId,
                          nombreMedico: "Dr. ${widget.medicoId}",
                        ),
                      ),
                    );
                    _verificarMensajes();
                  },
                ),
                if (_mensajesNoLeidos > 0)
                  Positioned(
                    right: 10,
                    top: 10,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: secondaryColor,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: secondaryColor.withOpacity(0.5),
                            blurRadius: 4,
                          )
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        body: Stack(
          children: [
            // Etherealism Background Glows
            Positioned(
              top: -100,
              right: -50,
              child: Container(
                width: 400,
                height: 400,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      secondaryColor.withOpacity(0.12),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 100,
              left: -100,
              child: Container(
                width: 400,
                height: 400,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      primaryColor.withOpacity(0.1),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            // Main Content
            SafeArea(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  children: [
                    const SizedBox(height: 20),
                    // Main Glass Card
                    ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                        child: Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: glassBg,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: glassBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Icono Medico
                                  _avatarPaciente(),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color:
                                                secondaryColor.withOpacity(0.1),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            border: Border.all(
                                                color: secondaryColor
                                                    .withOpacity(0.2)),
                                          ),
                                          child: Text(
                                            _consultaIniciada
                                                ? "Consulta en curso"
                                                : "En domicilio",
                                            style: GoogleFonts.manrope(
                                              color: primaryColor,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          _pacienteAtendido,
                                          style: GoogleFonts.manrope(
                                            color: textMain,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 24,
                                            letterSpacing: -0.5,
                                          ),
                                        ),
                                        if (_esOtraPersona) ...[
                                          const SizedBox(height: 5),
                                          Text(
                                            [
                                              if (_detallePacienteAtendido
                                                  .isNotEmpty)
                                                _detallePacienteAtendido,
                                              if (widget.solicitanteNombre
                                                  .trim()
                                                  .isNotEmpty)
                                                'Solicitado por: ${widget.solicitanteNombre}',
                                              if (widget.responsableVinculo
                                                  .trim()
                                                  .isNotEmpty)
                                                widget.responsableVinculo,
                                            ].join(' - '),
                                            style: GoogleFonts.manrope(
                                              color:
                                                  primaryColor.withOpacity(0.9),
                                              fontSize: 12.5,
                                              height: 1.35,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                        const SizedBox(height: 6),
                                        Text(
                                          !_esMedico
                                              ? "Atención de enfermería a domicilio"
                                              : "Consulta médica a domicilio",
                                          style: GoogleFonts.manrope(
                                            color: textMuted,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 20),
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: glassBorder),
                                ),
                                child: Column(
                                  children: [
                                    _infoTile(PhosphorIconsRegular.phone,
                                        widget.telefono),
                                    _infoTile(PhosphorIconsRegular.mapPin,
                                        widget.direccion),
                                    _infoTile(PhosphorIconsRegular.heart,
                                        widget.motivo),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: _gradientButton(
                                      text: 'WhatsApp',
                                      icon: PhosphorIconsRegular.whatsappLogo,
                                      onTap: _hablarPorWhatsApp,
                                      colors: const [
                                        Color(0xFF25D366),
                                        Color(0xFF128C7E)
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _gradientButton(
                                      text: 'Llamar',
                                      icon: PhosphorIconsRegular.phone,
                                      onTap: _llamarPaciente,
                                      colors: [primaryColor, secondaryColor],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              _pagarBadgeInteligente(),
                              const SizedBox(height: 20),
                              Row(
                                children: [
                                  Expanded(
                                    child: _gradientButton(
                                      text: "Maps",
                                      icon:
                                          PhosphorIconsRegular.navigationArrow,
                                      onTap: () =>
                                          _abrirEnGoogleMaps(widget.direccion),
                                      colors: [
                                        Colors.transparent,
                                        Colors.transparent,
                                      ],
                                      isOutline: true,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _gradientButton(
                                      text: _puedeIniciar
                                          ? "Iniciar"
                                          : "Acérquese",
                                      icon: PhosphorIconsRegular.playCircle,
                                      onTap: _puedeIniciar
                                          ? iniciarConsulta
                                          : null,
                                      colors: _puedeIniciar
                                          ? [primaryColor, secondaryColor]
                                          : [
                                              Colors.white.withOpacity(0.1),
                                              Colors.white.withOpacity(0.05),
                                            ],
                                    ),
                                  ),
                                ],
                              ),
                              if (_distancia != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 16),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        PhosphorIconsRegular.ruler,
                                        color: textMuted,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        "Distancia actual: ${_distancia!.toStringAsFixed(0)} m",
                                        style: GoogleFonts.manrope(
                                          color: textMuted,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ).animate().fadeIn(duration: 500.ms).slideY(begin: 0.2),

                    const SizedBox(height: 32),

                    // === Tabs ===
                    Theme(
                      data: Theme.of(context).copyWith(
                        splashColor: Colors.transparent,
                        highlightColor: Colors.transparent,
                      ),
                      child: TabBar(
                        controller: _tabController,
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
                        labelPadding:
                            const EdgeInsets.symmetric(horizontal: 14),
                        labelColor: primaryColor,
                        unselectedLabelColor: textMuted,
                        indicatorColor: primaryColor,
                        indicatorWeight: 3,
                        indicatorPadding:
                            const EdgeInsets.symmetric(horizontal: 16),
                        labelStyle: GoogleFonts.manrope(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                        unselectedLabelStyle: GoogleFonts.manrope(
                          fontWeight: FontWeight.w500,
                          fontSize: 14,
                        ),
                        tabs: _tabs,
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 240,
                      child: !_consultaIniciada
                          ? Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 24, vertical: 16),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                      color: primaryColor.withOpacity(0.3),
                                      style: BorderStyle.solid),
                                  color: primaryColor.withOpacity(0.05),
                                ),
                                child: Text(
                                  "⚠️ Debe iniciar la consulta\nal llegar al domicilio",
                                  style: GoogleFonts.manrope(
                                    color: textMuted,
                                    fontSize: 15,
                                    height: 1.5,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            )
                          : TabBarView(
                              controller: _tabController,
                              children: _tabPages,
                            ),
                    ),
                    const SizedBox(height: 60), // Space for bottom bar
                  ],
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: ClipRRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              decoration: BoxDecoration(
                color: bgBase.withOpacity(0.85),
                border: Border(top: BorderSide(color: glassBorder)),
              ),
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!_consultaIniciada)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          "Iniciá la consulta para habilitar el cierre.",
                          style: GoogleFonts.manrope(
                            color: textMuted,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ElevatedButton.icon(
                      onPressed: _consultaIniciada ? finalizarConsulta : null,
                      icon: Icon(
                        PhosphorIconsRegular.checkCircle,
                        color: _consultaIniciada ? textDark : Colors.white54,
                      ),
                      label: Text(
                        "Finalizar Consulta",
                        style: GoogleFonts.manrope(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: _consultaIniciada ? textDark : Colors.white54,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            _consultaIniciada ? accentColor : glassBg,
                        disabledBackgroundColor: Colors.white.withOpacity(0.05),
                        minimumSize: const Size(double.infinity, 56),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                          side: BorderSide(
                              color: _consultaIniciada
                                  ? Colors.transparent
                                  : glassBorder),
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
    );
  }

  Widget _pagoBadge({
    required String text,
    required Color color,
    String? detail,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: GoogleFonts.manrope(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
          if (detail != null) ...[
            const SizedBox(height: 4),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: GoogleFonts.manrope(
                color: textMain,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _pagarBadgeInteligente() {
    if (_pagoConfirmado && _metodoPago == "tarjeta") {
      return _pagoBadge(
        text: "💳 Pagado por la app",
        color: primaryColor,
      );
    }

    if (_pagoConfirmado && _metodoPago == "transferencia") {
      return _pagoBadge(
        text: "🏦 Pagado por transferencia · No cobrar al paciente",
        color: primaryColor,
      );
    }

    if (_pagoConfirmado && _metodoPago == "saldo_mp") {
      return _pagoBadge(
        text: "💳 Pagado con saldo de Mercado Pago",
        color: primaryColor,
      );
    }

    if (_metodoPago == "efectivo") {
      final monto = _montoACobrar;
      return _pagoBadge(
        text: monto == null
            ? "💵 Cobro pendiente (efectivo)"
            : "💵 Cobrar al paciente: \$${_formatearMonto(monto)} en efectivo",
        color: const Color(0xFFFBBF24), // Ambar
        detail: _honorarioProfesional == null
            ? null
            : [
                if ((_cargoGestion ?? 0) > 0)
                  "Incluye \$${_formatearMonto(_cargoGestion!)} de IVA y gestión DocYa",
                "Tu honorario neto: \$${_formatearMonto(_honorarioProfesional!)}",
              ].join('\n'),
      );
    }

    if (_metodoPago == "transferencia") {
      return _pagoBadge(
        text: "⏳ Transferencia en verificación · No cobrar todavía",
        color: const Color(0xFFFBBF24),
      );
    }

    return _pagoBadge(
      text: "⏳ Procesando pago...",
      color: textMuted,
    );
  }

  String _formatearMonto(int monto) {
    return monto.toString().replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
          (match) => '${match[1]}.',
        );
  }

  Widget _infoTile(IconData icon, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(icon, color: primaryColor, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(value,
                  style: GoogleFonts.manrope(
                    color: textMain,
                    fontSize: 15,
                  )),
            ),
          ],
        ),
      );

  Widget _tabBtn(
      BuildContext context, String text, IconData icon, Widget page) {
    return Center(
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.transparent,
          border: Border.all(color: glassBorder),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            hoverColor: glassHighlight,
            splashColor: primaryColor.withOpacity(0.1),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => page),
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 24,
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    primaryColor.withOpacity(0.1),
                    Colors.transparent,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: primaryColor.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(icon, color: primaryColor, size: 32),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    text,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.manrope(
                      color: textMain,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ).animate().fadeIn(duration: 500.ms),
    );
  }

  Widget _gradientButton({
    required String text,
    required IconData icon,
    required List<Color> colors,
    VoidCallback? onTap,
    bool isOutline = false,
  }) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: enabled ? 1 : 0.6,
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            gradient: isOutline ? null : LinearGradient(colors: colors),
            color: isOutline ? Colors.transparent : null,
            borderRadius: BorderRadius.circular(999), // pill shape as CSS
            border: isOutline
                ? Border.all(color: primaryColor)
                : (enabled ? null : Border.all(color: glassBorder)),
            boxShadow: isOutline || !enabled
                ? []
                : [
                    BoxShadow(
                      color: primaryColor.withOpacity(0.3),
                      blurRadius: 15,
                      offset: const Offset(0, 4),
                    )
                  ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color:
                    isOutline ? primaryColor : (enabled ? textDark : textMuted),
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                text,
                style: GoogleFonts.manrope(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: isOutline
                      ? primaryColor
                      : (enabled ? textDark : textMuted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _asignacionTimer?.cancel();
    _posSub?.cancel();
    _ubicacionManager?.stop();
    _tabController.dispose();
    super.dispose();
  }
}
