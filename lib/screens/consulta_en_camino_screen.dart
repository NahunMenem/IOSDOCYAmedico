import 'dart:convert';
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../globals.dart';
import '../services/ubicacion_medico_manager.dart';
import '../services/active_consultation_service.dart';
import '../services/live_activity_service.dart';
import '../widgets/docya_snackbar.dart';
import 'MedicoEnCasaScreen.dart' hide UbicacionMedicoManager;
import 'chat_medico_screen.dart';

class ConsultaEnCaminoScreen extends StatefulWidget {
  final int consultaId;
  final int medicoId;
  final String pacienteUuid;
  final String pacienteNombre;
  final String? pacienteFotoPerfil;
  final String solicitanteNombre;
  final int? pacienteEdad;
  final String direccion;
  final String indicacionesDomicilio;
  final String motivo;
  final String telefono;
  final String categoriaConsulta;
  final String pacienteMenorNombre;
  final String pacienteMenorDni;
  final String pacienteMenorFechaNacimiento;
  final String pacienteMenorSexo;
  final String responsableVinculo;
  final double lat;
  final double lng;
  final String tipo;
  final String estado;
  final int? tiempoEstimadoMin;

  const ConsultaEnCaminoScreen({
    super.key,
    required this.consultaId,
    required this.medicoId,
    required this.pacienteUuid,
    required this.pacienteNombre,
    this.pacienteFotoPerfil,
    this.solicitanteNombre = '',
    this.pacienteEdad,
    required this.direccion,
    this.indicacionesDomicilio = '',
    required this.motivo,
    required this.telefono,
    this.categoriaConsulta = '',
    this.pacienteMenorNombre = '',
    this.pacienteMenorDni = '',
    this.pacienteMenorFechaNacimiento = '',
    this.pacienteMenorSexo = '',
    this.responsableVinculo = '',
    required this.lat,
    required this.lng,
    required this.tipo,
    required this.estado,
    this.tiempoEstimadoMin,
  });

  @override
  State<ConsultaEnCaminoScreen> createState() => _ConsultaEnCaminoScreenState();
}

class _ConsultaEnCaminoScreenState extends State<ConsultaEnCaminoScreen> {
  static const String _whatsAppSoporte = '5491168700607';
  // Una posición GPS urbana puede variar varias decenas de metros. Antes el
  // botón quedaba bloqueado con una lectura vieja aunque el médico ya estaba
  // en la puerta. Al tocarlo siempre pedimos una posición fresca y validamos
  // un radio prudente alrededor del domicilio.
  static const double _distanciaMinimaLlegadaMetros = 200;
  final Color bgBase = const Color(0xFF071820);
  final Color bgSurface = const Color(0xFF102730);
  final Color primaryColor = const Color(0xFF25D7C8);
  final Color secondaryColor = const Color(0xFF14B8A6);
  final Color patientColor = const Color(0xFF25D7C8);
  final Color doctorColor = const Color(0xFF60A5FA);
  final Color warningColor = const Color(0xFFFBBF24);
  final Color textMain = const Color(0xFFD9ECF2);
  final Color textMuted = const Color(0xFF9FB6BD);
  final Color textDark = const Color(0xFF04232A);
  final Color glassBorder = const Color(0xFF31515B);
  final String _mapStyle = '''
  [
    {"elementType": "geometry","stylers":[{"color":"#122932"}]},
    {"elementType": "labels.text.fill","stylers":[{"color":"#E0F2F1"}]},
    {"elementType": "labels.text.stroke","stylers":[{"color":"#0B1A22"}]},
    {"featureType":"road","elementType":"geometry","stylers":[{"color":"#155E63"}]},
    {"featureType":"road.highway","elementType":"geometry","stylers":[{"color":"#18A999"}]},
    {"featureType":"water","stylers":[{"color":"#0C2F3A"}]},
    {"featureType":"poi","stylers":[{"visibility":"off"}]}
  ]
  ''';

  GoogleMapController? _mapController;
  UbicacionMedicoManager? _ubicacionManager;
  BitmapDescriptor? _pacienteMarkerIcon;
  BitmapDescriptor? _medicoMarkerIcon;

  LatLng? _medicoLatLng;
  bool _cargandoLlegada = false;
  bool _mapLoaded = false;
  bool _motivoExpandido = false;
  bool _avisoLlegadaMostrado = false;
  bool _pagado = false;
  String _metodoPago = "";
  int? _montoACobrar;
  int? _honorarioProfesional;
  int? _cargoGestion;
  int? _etaMin;
  Timer? _asignacionTimer;
  bool _consultaReasignada = false;
  bool _liveActivityStarted = false;

  @override
  void initState() {
    super.initState();
    _etaMin = widget.tiempoEstimadoMin;
    _iniciarLiveActivity();
    _prepararMarkers();

    _ubicacionManager = ActiveConsultationService.instance
            .tomarUbicacionDomicilio(widget.consultaId) ??
        UbicacionMedicoManager(
          medicoId: widget.medicoId,
          consultaId: widget.consultaId,
          baseUrl: API_URL,
        );
    _ubicacionManager!
      ..onPosition = _actualizarPosicionEnMapa
      ..start();

    _verificarPago();
    _marcarEnCaminoSiCorresponde();
    _verificarQueSigueAsignada();
    // La consulta puede ser reasignada desde Monitoreo mientras el profesional
    // está viendo esta pantalla. No dejamos una ruta local abierta como si aún
    // le perteneciera.
    _asignacionTimer = Timer.periodic(
      const Duration(seconds: 12),
      (_) => _verificarQueSigueAsignada(),
    );
  }

  @override
  void dispose() {
    _asignacionTimer?.cancel();
    final ubicacion = _ubicacionManager;
    if (ubicacion != null &&
        !ActiveConsultationService.instance
            .retenerUbicacionDomicilio(ubicacion)) {
      ubicacion.stop();
    }
    _mapController?.dispose();
    super.dispose();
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
      await LiveActivityService.endConsultation(
        consultationId: widget.consultaId.toString(),
        status: 'Consulta reasignada',
      );
      ActiveConsultationService.instance.limpiar();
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
      // Si no hay red conservamos la pantalla: nunca descartamos una consulta
      // válida por un error transitorio de conexión.
    }
  }

  Future<void> _prepararMarkers() async {
    final paciente = await _buildDotMarker(
      fillColor: patientColor,
      borderColor: Colors.white.withOpacity(0.92),
      centerColor: const Color(0xFF08343A),
      markerSize: 88,
      haloRadius: 0,
    );
    final medico = await _buildDotMarker(
      fillColor: doctorColor,
      borderColor: Colors.white.withOpacity(0.96),
      centerColor: const Color(0xFF0B2340),
      markerSize: 116,
      haloRadius: 36,
    );

    if (!mounted) return;
    setState(() {
      _pacienteMarkerIcon = paciente;
      _medicoMarkerIcon = medico;
    });
  }

  Future<BitmapDescriptor> _buildDotMarker({
    required Color fillColor,
    required Color borderColor,
    required Color centerColor,
    required double markerSize,
    required double haloRadius,
  }) async {
    final center = markerSize / 2;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    final shadowPaint = Paint()
      ..color = Colors.black.withOpacity(0.22)
      ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 6);
    final fillPaint = Paint()..color = fillColor;
    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;
    final centerPaint = Paint()..color = centerColor;
    final haloPaint = Paint()
      ..color = fillColor.withOpacity(0.18)
      ..style = PaintingStyle.fill;

    if (haloRadius > 0) {
      canvas.drawCircle(Offset(center, center), haloRadius, haloPaint);
    }
    canvas.drawCircle(
      Offset(center + 1, center + 4),
      markerSize * 0.24,
      shadowPaint,
    );
    canvas.drawCircle(Offset(center, center), markerSize * 0.22, fillPaint);
    canvas.drawCircle(Offset(center, center), markerSize * 0.22, borderPaint);
    canvas.drawCircle(
      Offset(center, center),
      markerSize * 0.075,
      centerPaint,
    );

    final picture = recorder.endRecording();
    final image = await picture.toImage(markerSize.toInt(), markerSize.toInt());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);

    return BitmapDescriptor.bytes(
      byteData!.buffer.asUint8List(),
      imagePixelRatio: math.max(
        ui.PlatformDispatcher.instance.views.first.devicePixelRatio,
        2,
      ),
    );
  }

  Future<void> _marcarEnCaminoSiCorresponde() async {
    if (widget.estado != "aceptada") return;

    try {
      await http.post(
        Uri.parse("$API_URL/consultas/${widget.consultaId}/encamino"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"medico_id": widget.medicoId}),
      );
    } catch (e) {
      debugPrint("Error marcando consulta en camino: $e");
    }
  }

  Future<void> _verificarPago() async {
    try {
      final res = await http.get(
        Uri.parse("$API_URL/consultas/${widget.consultaId}/estado_pago"),
      );

      if (res.statusCode != 200) return;
      final data = jsonDecode(res.body);
      if (!mounted) return;
      setState(() {
        _pagado = data["pagado"] ?? false;
        _metodoPago = data["metodo"] ?? "";
        _montoACobrar = (data["monto_a_cobrar"] as num?)?.round();
        _honorarioProfesional = (data["monto_profesional"] as num?)?.round();
        _cargoGestion = (data["cargo_gestion"] as num?)?.round();
      });
    } catch (e) {
      debugPrint("Error verificando pago en camino: $e");
    }
  }

  void _actualizarPosicionEnMapa(Position pos) {
    if (!mounted) return;
    setState(() {
      _medicoLatLng = LatLng(pos.latitude, pos.longitude);
    });
    _fitBounds();
    final distancia = Geolocator.distanceBetween(
      pos.latitude,
      pos.longitude,
      widget.lat,
      widget.lng,
    );
    _actualizarLiveActivity(distancia);
    if (!_avisoLlegadaMostrado &&
        pos.accuracy <= 100 &&
        distancia <= _distanciaMinimaLlegadaMetros) {
      _avisoLlegadaMostrado = true;
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _mostrarAvisoLlegada());
    }
  }

  Future<void> _iniciarLiveActivity() async {
    try {
      final activityId = await LiveActivityService.startConsultation(
        consultationId: widget.consultaId.toString(),
        patientName: widget.pacienteNombre,
        patientAge: widget.pacienteEdad ?? 0,
        consultationType: widget.categoriaConsulta.isNotEmpty
            ? widget.categoriaConsulta
            : 'Consulta a domicilio',
        address: widget.direccion,
        status: widget.estado == 'aceptada' ? 'Consulta aceptada' : 'En camino',
        etaMinutes: _etaMin ?? 8,
      );
      _liveActivityStarted = activityId != null;
      if (!_liveActivityStarted) {
        debugPrint(
            'Live Activity no iniciada: revisá Ajustes > Face ID y código > Actividades en vivo.');
      }
    } catch (error) {
      debugPrint('Error iniciando Live Activity de consulta: $error');
    }
  }

  Future<void> _actualizarLiveActivity(double distanceMeters) async {
    if (!_liveActivityStarted) return;
    try {
      await LiveActivityService.updateConsultation(
        consultationId: widget.consultaId.toString(),
        status: distanceMeters <= _distanciaMinimaLlegadaMetros
            ? 'El médico está llegando'
            : 'En camino',
        etaMinutes: _etaMin ?? 8,
        distanceKilometers: distanceMeters / 1000,
        progress: (1 - distanceMeters / 10000).clamp(0.0, 1.0),
      );
    } catch (error) {
      debugPrint('Error actualizando Live Activity de consulta: $error');
    }
  }

  Future<void> _mostrarAvisoLlegada() async {
    if (!mounted) return;
    final confirmar = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        actionsOverflowDirection: VerticalDirection.down,
        title: const Text('Parece que llegaste'),
        content: const Text(
          'Estás a menos de 100 metros del domicilio. Confirmá solamente cuando hayas llegado; mientras tanto podés llamar o escribirle al paciente desde esta pantalla.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Todavía estoy llegando'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Confirmar llegada'),
          ),
        ],
      ),
    );
    if (confirmar == true) await _llegueAlDomicilio();
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
    _mapController?.setMapStyle(_mapStyle);
    Future.delayed(const Duration(milliseconds: 450), () {
      if (mounted) {
        setState(() => _mapLoaded = true);
      }
    });
    _fitBounds();
  }

  Future<void> _fitBounds() async {
    final controller = _mapController;
    final medicoLatLng = _medicoLatLng;
    if (controller == null || medicoLatLng == null) return;

    final patient = LatLng(widget.lat, widget.lng);
    final sw = LatLng(
      _min(medicoLatLng.latitude, patient.latitude),
      _min(medicoLatLng.longitude, patient.longitude),
    );
    final ne = LatLng(
      _max(medicoLatLng.latitude, patient.latitude),
      _max(medicoLatLng.longitude, patient.longitude),
    );

    try {
      await controller.animateCamera(
        CameraUpdate.newLatLngBounds(
          LatLngBounds(southwest: sw, northeast: ne),
          170,
        ),
      );
    } catch (_) {
      await controller.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: patient, zoom: 12.2),
        ),
      );
    }
  }

  double _min(double a, double b) => a < b ? a : b;
  double _max(double a, double b) => a > b ? a : b;

  double? _distanciaAlPacienteMetros() {
    final medicoLatLng = _medicoLatLng;
    if (medicoLatLng == null) return null;

    return Geolocator.distanceBetween(
      medicoLatLng.latitude,
      medicoLatLng.longitude,
      widget.lat,
      widget.lng,
    );
  }

  bool _puedeConfirmarLlegada() {
    final distancia = _distanciaAlPacienteMetros();
    return distancia != null && distancia <= _distanciaMinimaLlegadaMetros;
  }

  Future<void> _confirmarLlegadaConUbicacionActual() async {
    if (_cargandoLlegada) return;

    try {
      final posicion = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      ).timeout(const Duration(seconds: 12));
      _actualizarPosicionEnMapa(posicion);

      final distancia = Geolocator.distanceBetween(
        posicion.latitude,
        posicion.longitude,
        widget.lat,
        widget.lng,
      );
      if (distancia > _distanciaMinimaLlegadaMetros) {
        if (!mounted) return;
        DocYaSnackbar.show(
          context,
          title: 'Todavía no llegaste al domicilio',
          message:
              'Estás a ${distancia.ceil()} m. Acercate un poco más y volvé a intentar.',
          type: SnackType.warning,
        );
        return;
      }
    } catch (_) {
      if (!mounted) return;
      DocYaSnackbar.show(
        context,
        title: 'No pudimos validar tu ubicación',
        message:
            'Revisá que el GPS y el permiso de ubicación estén activos e intentá nuevamente.',
        type: SnackType.warning,
      );
      return;
    }

    await _llegueAlDomicilio();
  }

  String _mensajeLlegada() {
    final distancia = _distanciaAlPacienteMetros();
    if (distancia == null) {
      return "Vamos a actualizar tu ubicación al confirmar la llegada.";
    }
    if (distancia <= _distanciaMinimaLlegadaMetros) {
      return "Ya estás dentro del rango para iniciar la consulta.";
    }

    return "Estás a ${distancia.ceil()} m del domicilio.";
  }

  Set<Marker> _buildMarkers() {
    final markers = <Marker>{
      Marker(
        markerId: const MarkerId("paciente"),
        position: LatLng(widget.lat, widget.lng),
        icon: _pacienteMarkerIcon ??
            BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueCyan),
        infoWindow:
            InfoWindow(title: widget.pacienteNombre, snippet: "Paciente"),
      ),
    };

    if (_medicoLatLng != null) {
      markers.add(
        Marker(
          markerId: const MarkerId("medico"),
          position: _medicoLatLng!,
          icon: _medicoMarkerIcon ??
              BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
          infoWindow: const InfoWindow(title: "Tu ubicación"),
        ),
      );
    }

    return markers;
  }

  Future<void> _abrirEnGoogleMaps() async {
    final query = Uri.encodeComponent(widget.direccion);
    final geoUri = Uri.parse("geo:${widget.lat},${widget.lng}?q=$query");
    final googleMapsApp = Uri.parse("comgooglemaps://?q=$query");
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

  Future<void> _abrirChatPaciente() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatMedicoScreen(
          consultaId: widget.consultaId,
          medicoId: widget.medicoId,
          nombreMedico: widget.pacienteNombre,
        ),
      ),
    );
  }

  String get _telefonoPaciente {
    final telefono = widget.telefono.trim();
    return telefono.isEmpty ? "Sin numero cargado" : telefono;
  }

  Future<void> _llamarPaciente() async {
    final telefono = widget.telefono.trim();
    if (telefono.isEmpty) {
      DocYaSnackbar.show(
        context,
        title: "Telefono no disponible",
        message: "El paciente no tiene un numero cargado.",
        type: SnackType.error,
      );
      return;
    }

    final phoneUri = Uri(scheme: "tel", path: telefono);
    if (await canLaunchUrl(phoneUri)) {
      await launchUrl(phoneUri, mode: LaunchMode.externalApplication);
      return;
    }

    if (!mounted) return;
    DocYaSnackbar.show(
      context,
      title: "No se pudo llamar",
      message: "Verifica que el dispositivo pueda realizar llamadas.",
      type: SnackType.error,
    );
  }

  Future<void> _contactarSoporte() async {
    final mensaje = Uri.encodeComponent(
      'Hola, soy un profesional de DocYa. Necesito ayuda con la consulta '
      '#${widget.consultaId} para ${widget.pacienteNombre}.',
    );
    final uri = Uri.parse('https://wa.me/$_whatsAppSoporte?text=$mensaje');
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      DocYaSnackbar.show(
        context,
        title: 'No se pudo abrir WhatsApp',
        message: 'Intentá nuevamente o verificá que WhatsApp esté instalado.',
        type: SnackType.warning,
      );
    }
  }

  Future<void> _llegueAlDomicilio() async {
    if (_cargandoLlegada) return;

    setState(() => _cargandoLlegada = true);
    try {
      final resp = await http.post(
        Uri.parse("$API_URL/consultas/${widget.consultaId}/llego"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"medico_id": widget.medicoId}),
      );

      if (resp.statusCode != 200) {
        throw Exception(resp.body);
      }

      _ubicacionManager?.stop();
      await LiveActivityService.updateConsultation(
        consultationId: widget.consultaId.toString(),
        status: 'En atención',
        etaMinutes: 0,
        distanceKilometers: 0,
        progress: 1,
      );

      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => MedicoEnCasaScreen(
            tipo: widget.tipo,
            consultaId: widget.consultaId,
            medicoId: widget.medicoId,
            pacienteUuid: widget.pacienteUuid,
            pacienteNombre: widget.pacienteNombre,
            pacienteFotoPerfil: widget.pacienteFotoPerfil,
            solicitanteNombre: widget.solicitanteNombre,
            direccion: widget.direccion,
            telefono: widget.telefono,
            motivo: widget.motivo,
            categoriaConsulta: widget.categoriaConsulta,
            pacienteMenorNombre: widget.pacienteMenorNombre,
            pacienteMenorDni: widget.pacienteMenorDni,
            pacienteMenorFechaNacimiento: widget.pacienteMenorFechaNacimiento,
            pacienteMenorSexo: widget.pacienteMenorSexo,
            responsableVinculo: widget.responsableVinculo,
            lat: widget.lat,
            lng: widget.lng,
            consultaIniciadaInicial: true,
            onFinalizar: () async {
              await LiveActivityService.endConsultation(
                consultationId: widget.consultaId.toString(),
              );
              final prefs = await SharedPreferences.getInstance();
              await prefs.remove("consulta_activa_id");
              ActiveConsultationService.instance.limpiar();
            },
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      DocYaSnackbar.show(
        context,
        title: "No se pudo iniciar la consulta",
        message: "Intentá nuevamente en unos segundos.",
        type: SnackType.error,
      );
    } finally {
      if (mounted) setState(() => _cargandoLlegada = false);
    }
  }

  String _etaLabel() {
    if (_etaMin != null && _etaMin! > 0) return "${_etaMin} min";
    return "En ruta";
  }

  Widget _avatarPaciente() {
    final foto = widget.pacienteFotoPerfil?.trim() ?? '';
    return Container(
      width: 46,
      height: 46,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: primaryColor.withOpacity(0.18),
      ),
      child: foto.isEmpty
          ? Icon(PhosphorIconsRegular.user, color: primaryColor, size: 21)
          : Image.network(
              foto,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Icon(PhosphorIconsRegular.user,
                  color: primaryColor, size: 21),
            ),
    );
  }

  Widget _buildProgressStep(String label, bool active, bool current) {
    final color = active ? primaryColor : Colors.white.withOpacity(0.22);
    return Expanded(
      child: Column(
        children: [
          Container(
            width: current ? 14 : 12,
            height: current ? 14 : 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              boxShadow: active
                  ? [
                      BoxShadow(
                        color: color.withOpacity(0.45),
                        blurRadius: 10,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.center,
              style: GoogleFonts.manrope(
                color: active ? textMain : textMuted.withOpacity(0.72),
                fontSize: 9.5,
                fontWeight: current ? FontWeight.w800 : FontWeight.w600,
                letterSpacing: -0.1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressLine(bool active) {
    return Expanded(
      child: Container(
        height: 2,
        margin: const EdgeInsets.only(bottom: 18),
        color: active
            ? primaryColor.withOpacity(0.85)
            : Colors.white.withOpacity(0.12),
      ),
    );
  }

  Widget _pagoBadgeInteligente() {
    if (_pagado && _metodoPago == "tarjeta") {
      return _infoBanner(
        icon: PhosphorIconsRegular.creditCard,
        title: "Pagado con tarjeta",
        subtitle: "El paciente ya abonó online",
        borderColor: primaryColor.withOpacity(0.35),
        bgColor: primaryColor.withOpacity(0.08),
        iconColor: primaryColor,
      );
    }

    if (_pagado && _metodoPago == "transferencia") {
      return _infoBanner(
        icon: PhosphorIconsRegular.bank,
        title: "Pagado por transferencia",
        subtitle:
            "Transferencia verificada por DocYa. No tenés que cobrarle al paciente",
        borderColor: primaryColor.withOpacity(0.35),
        bgColor: primaryColor.withOpacity(0.08),
        iconColor: primaryColor,
      );
    }

    if (_pagado && _metodoPago == "saldo_mp") {
      return _infoBanner(
        icon: PhosphorIconsRegular.wallet,
        title: "Pagado con saldo de Mercado Pago",
        subtitle: "El pago ya fue acreditado en DocYa",
        borderColor: primaryColor.withOpacity(0.35),
        bgColor: primaryColor.withOpacity(0.08),
        iconColor: primaryColor,
      );
    }

    if (_metodoPago == "efectivo") {
      final monto = _montoACobrar;
      final honorario = _honorarioProfesional;
      return _infoBanner(
        icon: PhosphorIconsRegular.money,
        title: monto == null
            ? "Cobro en efectivo"
            : "Cobrar al paciente \$${_formatearMonto(monto)}",
        subtitle: monto == null
            ? "Estamos obteniendo la tarifa confirmada"
            : honorario == null
                ? "Tarifa fijada según la hora en que aceptaste la consulta"
                : [
                    if ((_cargoGestion ?? 0) > 0)
                      "Incluye \$${_formatearMonto(_cargoGestion!)} de IVA y gestión DocYa",
                    "Tu honorario neto: \$${_formatearMonto(honorario)}",
                  ].join('\n'),
        borderColor: warningColor.withOpacity(0.32),
        bgColor: warningColor.withOpacity(0.08),
        iconColor: warningColor,
      );
    }

    if (_metodoPago == "transferencia") {
      return _infoBanner(
        icon: PhosphorIconsRegular.hourglass,
        title: "Transferencia en verificación",
        subtitle: "No cobres hasta que DocYa confirme el pago",
        borderColor: warningColor.withOpacity(0.32),
        bgColor: warningColor.withOpacity(0.08),
        iconColor: warningColor,
      );
    }

    return _infoBanner(
      icon: PhosphorIconsRegular.hourglass,
      title: "Pago en revisión",
      subtitle: "Estamos validando el estado del pago",
      borderColor: Colors.white.withOpacity(0.10),
      bgColor: Colors.white.withOpacity(0.04),
      iconColor: textMuted,
    );
  }

  String _formatearMonto(int monto) {
    return monto.toString().replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
          (match) => '${match[1]}.',
        );
  }

  Widget _motivoDesplegable() {
    final motivo = widget.motivo.trim().isEmpty
        ? 'Sin motivo especificado'
        : widget.motivo.trim();
    final esLargo = motivo.length > 90;
    return Container(
      decoration: BoxDecoration(
        color: primaryColor.withOpacity(0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: primaryColor.withOpacity(0.24)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: esLargo
            ? () => setState(() => _motivoExpandido = !_motivoExpandido)
            : null,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(PhosphorIconsRegular.heartbeat,
                  color: primaryColor, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Motivo de la consulta',
                        style: GoogleFonts.manrope(
                            color: textMain,
                            fontSize: 14,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(motivo,
                        maxLines: _motivoExpandido || !esLargo ? null : 2,
                        overflow: _motivoExpandido || !esLargo
                            ? TextOverflow.visible
                            : TextOverflow.ellipsis,
                        style: GoogleFonts.manrope(
                            color: textMuted, fontSize: 12.5, height: 1.4)),
                    if (esLargo) ...[
                      const SizedBox(height: 6),
                      Text(
                          _motivoExpandido
                              ? 'Ver menos'
                              : 'Ver motivo completo',
                          style: GoogleFonts.manrope(
                              color: primaryColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w800)),
                    ],
                  ],
                ),
              ),
              if (esLargo)
                Icon(
                    _motivoExpandido
                        ? PhosphorIconsRegular.caretUp
                        : PhosphorIconsRegular.caretDown,
                    color: primaryColor,
                    size: 18),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoBanner({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color borderColor,
    required Color bgColor,
    required Color iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.manrope(
                    color: textMain,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: GoogleFonts.manrope(
                    color: textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async => false,
      child: Scaffold(
        backgroundColor: bgBase,
        body: Stack(
          children: [
            Positioned.fill(
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 240),
                opacity: _mapLoaded ? 1 : 0,
                child: GoogleMap(
                  onMapCreated: _onMapCreated,
                  initialCameraPosition: CameraPosition(
                    target: LatLng(widget.lat, widget.lng),
                    zoom: 12.2,
                  ),
                  mapType: MapType.normal,
                  markers: _buildMarkers(),
                  myLocationEnabled: false,
                  myLocationButtonEnabled: false,
                  zoomControlsEnabled: false,
                  mapToolbarEnabled: false,
                  compassEnabled: false,
                  buildingsEnabled: false,
                  trafficEnabled: false,
                  indoorViewEnabled: false,
                ),
              ),
            ),
            if (!_mapLoaded)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF0A1E26),
                          Color(0xFF103745),
                          Color(0xFF0C2330),
                        ],
                      ),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 30,
                            height: 30,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.6,
                              color: primaryColor,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            "Cargando mapa...",
                            style: GoogleFonts.manrope(
                              color: textMain.withOpacity(0.86),
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        bgBase.withOpacity(0.62),
                        Colors.transparent,
                        bgBase.withOpacity(0.70),
                      ],
                      stops: const [0.0, 0.18, 1.0],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: Row(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.14),
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: Colors.white.withOpacity(0.08)),
                          ),
                          child: IconButton(
                            onPressed: () {},
                            icon: Icon(
                              PhosphorIconsRegular.arrowLeft,
                              color: textMain.withOpacity(0.45),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          "En camino",
                          style: GoogleFonts.manrope(
                            color: textMain,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.8,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: BackdropFilter(
                          filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                            decoration: BoxDecoration(
                              color: bgSurface.withOpacity(0.90),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                  color: glassBorder.withOpacity(0.35)),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    _avatarPaciente(),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            widget.pacienteNombre,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: GoogleFonts.manrope(
                                              color: textMain,
                                              fontSize: 19,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: -0.5,
                                            ),
                                          ),
                                          if (widget.solicitanteNombre
                                                  .trim()
                                                  .isNotEmpty &&
                                              widget.solicitanteNombre.trim() !=
                                                  widget.pacienteNombre
                                                      .trim()) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              'Solicitado por: ${widget.solicitanteNombre}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.manrope(
                                                color: textMuted,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                          if (widget.pacienteEdad != null) ...[
                                            const SizedBox(height: 2),
                                            Text(
                                              '${widget.pacienteEdad} ${widget.pacienteEdad == 1 ? "año" : "años"}',
                                              style: GoogleFonts.manrope(
                                                color: primaryColor,
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 2),
                                          Text(
                                            widget.direccion,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: GoogleFonts.manrope(
                                              color: textMuted,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          if (widget.indicacionesDomicilio
                                              .trim()
                                              .isNotEmpty) ...[
                                            const SizedBox(height: 5),
                                            Text(
                                              'Acceso: ${widget.indicacionesDomicilio}',
                                              maxLines: 3,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.manrope(
                                                color: warningColor,
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w800,
                                                height: 1.3,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Column(
                                      children: [
                                        Text(
                                          _etaLabel(),
                                          style: GoogleFonts.manrope(
                                            color: primaryColor,
                                            fontSize: 20,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        Text(
                                          "ETA",
                                          style: GoogleFonts.manrope(
                                            color: textMuted,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    _buildProgressStep("Aceptada", true, false),
                                    _buildProgressLine(true),
                                    _buildProgressStep("En camino", true, true),
                                    _buildProgressLine(false),
                                    _buildProgressStep(
                                        "En domicilio", false, false),
                                    _buildProgressLine(false),
                                    _buildProgressStep(
                                        "Finalizada", false, false),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                _pagoBadgeInteligente(),
                                const SizedBox(height: 10),
                                _motivoDesplegable(),
                                const SizedBox(height: 10),
                                _infoBanner(
                                  icon: PhosphorIconsRegular.phone,
                                  title: "Telefono del paciente",
                                  subtitle: _telefonoPaciente,
                                  borderColor: primaryColor.withOpacity(0.24),
                                  bgColor: primaryColor.withOpacity(0.06),
                                  iconColor: primaryColor,
                                ),
                                const SizedBox(height: 10),
                                _infoBanner(
                                  icon: PhosphorIconsRegular.warning,
                                  title: "Al llegar, iniciá la consulta",
                                  subtitle:
                                      "Presioná \"Llegué al domicilio\" recién cuando estés con el paciente.",
                                  borderColor: warningColor.withOpacity(0.28),
                                  bgColor: warningColor.withOpacity(0.08),
                                  iconColor: warningColor,
                                ),
                                const SizedBox(height: 10),
                                OutlinedButton.icon(
                                  onPressed: _abrirChatPaciente,
                                  icon: Icon(
                                    PhosphorIconsRegular.chatCircleText,
                                    color: textMain,
                                  ),
                                  label: Text(
                                    "Chat con el paciente",
                                    style: GoogleFonts.manrope(
                                      color: textMain,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    minimumSize:
                                        const Size(double.infinity, 48),
                                    side: BorderSide(
                                        color: Colors.white.withOpacity(0.14)),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    backgroundColor:
                                        Colors.white.withOpacity(0.02),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                OutlinedButton.icon(
                                  onPressed: widget.telefono.trim().isEmpty
                                      ? null
                                      : _llamarPaciente,
                                  icon: Icon(
                                    PhosphorIconsRegular.phoneCall,
                                    color: widget.telefono.trim().isEmpty
                                        ? textMuted.withOpacity(0.55)
                                        : textMain,
                                  ),
                                  label: Text(
                                    "Llamar al paciente",
                                    style: GoogleFonts.manrope(
                                      color: widget.telefono.trim().isEmpty
                                          ? textMuted.withOpacity(0.55)
                                          : textMain,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    minimumSize:
                                        const Size(double.infinity, 48),
                                    side: BorderSide(
                                        color: Colors.white.withOpacity(0.14)),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    backgroundColor:
                                        Colors.white.withOpacity(0.02),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                OutlinedButton.icon(
                                  onPressed: _contactarSoporte,
                                  icon: Icon(
                                    PhosphorIconsRegular.whatsappLogo,
                                    color: const Color(0xFF4ADE80),
                                  ),
                                  label: Text(
                                    'Contactar a soporte',
                                    style: GoogleFonts.manrope(
                                      color: textMain,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    minimumSize:
                                        const Size(double.infinity, 48),
                                    side: BorderSide(
                                      color: const Color(0xFF4ADE80)
                                          .withOpacity(0.38),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    backgroundColor: const Color(0xFF4ADE80)
                                        .withOpacity(0.06),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                OutlinedButton.icon(
                                  onPressed: _abrirEnGoogleMaps,
                                  icon: Icon(
                                    PhosphorIconsRegular.paperPlaneTilt,
                                    color: textMain,
                                  ),
                                  label: Text(
                                    "Abrir en Google Maps",
                                    style: GoogleFonts.manrope(
                                      color: textMain,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    minimumSize:
                                        const Size(double.infinity, 48),
                                    side: BorderSide(
                                        color: Colors.white.withOpacity(0.14)),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    backgroundColor:
                                        Colors.white.withOpacity(0.02),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                if (!_puedeConfirmarLlegada())
                                  Padding(
                                    padding: const EdgeInsets.only(
                                        bottom: 10, top: 2),
                                    child: Text(
                                      _mensajeLlegada(),
                                      style: GoogleFonts.manrope(
                                        color: textMuted,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton(
                                    onPressed: _cargandoLlegada
                                        ? null
                                        : _confirmarLlegadaConUbicacionActual,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: primaryColor,
                                      disabledBackgroundColor:
                                          primaryColor.withOpacity(0.45),
                                      foregroundColor: textDark,
                                      minimumSize:
                                          const Size(double.infinity, 50),
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                    ),
                                    child: _cargandoLlegada
                                        ? SizedBox(
                                            width: 22,
                                            height: 22,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.4,
                                              color: textDark,
                                            ),
                                          )
                                        : Text(
                                            "Llegué al domicilio",
                                            style: GoogleFonts.manrope(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ).animate().fadeIn(duration: 420.ms).slideY(begin: 0.14),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
