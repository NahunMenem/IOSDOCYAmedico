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
import 'chat_medico_screen.dart';
import 'certificado_screen.dart';
import 'receta_screen.dart';
import 'historia_clinica_screen.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UbicacionMedicoManager {
  final int medicoId;
  final int consultaId;
  final String baseUrl;

  StreamSubscription<Position>? _sub;

  UbicacionMedicoManager({
    required this.medicoId,
    required this.consultaId,
    required this.baseUrl,
  });

  void start() {
    _sub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
      ),
    ).listen((pos) async {
      try {
        final body = jsonEncode({
          "lat": pos.latitude,
          "lng": pos.longitude,
          "disponible": false,
        });

        await http.post(
          Uri.parse("$baseUrl/consultas/$consultaId/ubicacion_medico"),
          headers: {"Content-Type": "application/json"},
          body: body,
        );
      } catch (e) {
        debugPrint("❌ Error enviando ubicación: $e");
      }
    });
  }

  void stop() {
    _sub?.cancel();
  }
}

StreamSubscription<Position>? _posSub;

class MedicoEnCasaScreen extends StatefulWidget {
  final VoidCallback? onFinalizar;
  final int consultaId;
  final int medicoId;
  final String pacienteUuid;
  final String pacienteNombre;
  final String direccion;
  final String motivo;
  final String telefono;
  final double lat;
  final double lng;
  final UbicacionMedicoManager? ubicacionManager;
  final String tipo; // medico / enfermero

  const MedicoEnCasaScreen({
    super.key,
    required this.tipo,
    required this.consultaId,
    required this.medicoId,
    required this.pacienteUuid,
    required this.pacienteNombre,
    required this.direccion,
    required this.motivo,
    required this.telefono,
    required this.lat,
    required this.lng,
    this.ubicacionManager,
    this.onFinalizar,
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
  int _mensajesNoLeidos = 0;
  late List<Tab> _tabs;
  late List<Widget> _tabPages;

  @override
  void initState() {
    super.initState();

    debugPrint("👉 MedicoEnCasaScreen iniciado. TIPO = '${widget.tipo}'");

    _tabs = [];
    _tabPages = [];

    if (widget.tipo == "medico") {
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
            pacienteNombre: widget.pacienteNombre,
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
            pacienteNombre: widget.pacienteNombre,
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
        ),
      ),
    );

    _tabController = TabController(length: _tabs.length, vsync: this);

    // 🔥 STREAM DE UBICACIÓN (CORRECTO EN iOS)
    _posSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5, // 🔥 solo emite si se mueve ≥ 5 metros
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
      consultaId: widget.consultaId, // 👈 ESTE DATO
      baseUrl: "https://docya-railway-production.up.railway.app",
    );
    _ubicacionManager!.start(); // 🔥 ESTA ES LA CLAVE
    _verificarPago();
    _verificarMensajes();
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
    final url = Uri.parse(
        "https://docya-railway-production.up.railway.app/consultas/${widget.consultaId}/iniciar");
    final resp = await http.post(url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"medico_id": widget.medicoId}));
    if (resp.statusCode == 200 && mounted) {
      setState(() => _consultaIniciada = true);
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
  }

  Future<void> marcarEnCamino() async {
    await http.post(
      Uri.parse(
          "https://docya-railway-production.up.railway.app/consultas/${widget.consultaId}/encamino"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"medico_id": widget.medicoId}),
    );
  }

  Future<void> finalizarConsulta() async {
    final url = Uri.parse(
        "https://docya-railway-production.up.railway.app/consultas/${widget.consultaId}/finalizar");
    final resp = await http.post(url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"medico_id": widget.medicoId}));

    if (resp.statusCode == 200 && mounted) {
      _ubicacionManager?.stop();

      // ✅ LIMPIAR CONSULTA ACTIVA
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove("consulta_activa_id");

      Navigator.pop(context);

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

  // ===================================================
  // 🎨 INTERFAZ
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
        return false; // ❌ BLOQUEA ATRÁS
      },
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          automaticallyImplyLeading: false, // ❌ Ocultamos botón atrás
          title: Image.asset("assets/docyapro_definitivo.png", height: 38),
          centerTitle: true,
          backgroundColor: Colors.transparent,
          elevation: 0,
          actions: [
            Stack(
              children: [
                IconButton(
                  icon: const Icon(
                    PhosphorIconsRegular.chatCircleText,
                    color: Colors.white,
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
                      decoration: const BoxDecoration(
                        color: Colors.redAccent,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.white.withOpacity(0.14),
                          Colors.white.withOpacity(0.05),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: Colors.white24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.22),
                          blurRadius: 24,
                          offset: const Offset(0, 14),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(18),
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF14B8A6),
                                    Color(0xFF0EA5E9),
                                  ],
                                ),
                              ),
                              child: const Icon(
                                PhosphorIconsRegular.user,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.08),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(color: Colors.white10),
                                    ),
                                    child: Text(
                                      _consultaIniciada
                                          ? "Consulta en curso"
                                          : "En domicilio",
                                      style: GoogleFonts.manrope(
                                        color: const Color(0xFF7DD3FC),
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    widget.pacienteNombre,
                                    style: GoogleFonts.manrope(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 22,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    widget.tipo == "enfermero"
                                        ? "Atención de enfermería a domicilio"
                                        : "Consulta médica a domicilio",
                                    style: GoogleFonts.manrope(
                                      color: Colors.white60,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: Colors.white10),
                          ),
                          child: Column(
                            children: [
                              _infoTile(
                                  PhosphorIconsRegular.phone, widget.telefono),
                              _infoTile(PhosphorIconsRegular.mapPin,
                                  widget.direccion),
                              _infoTile(
                                  PhosphorIconsRegular.heart, widget.motivo),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        _pagarBadgeInteligente(),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _gradientButton(
                                text: "Google Maps",
                                icon: PhosphorIconsRegular.navigationArrow,
                                onTap: () =>
                                    _abrirEnGoogleMaps(widget.direccion),
                                colors: const [
                                  Color(0xFF7DD3FC),
                                  Color(0xFF22D3EE),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _gradientButton(
                                text: _puedeIniciar ? "Iniciar" : "Acérquese",
                                icon: PhosphorIconsRegular.playCircle,
                                onTap: _puedeIniciar ? iniciarConsulta : null,
                                colors: _puedeIniciar
                                    ? const [
                                        Color(0xFF14B8A6),
                                        Color(0xFF0F766E)
                                      ]
                                    : [
                                        Colors.white.withOpacity(0.18),
                                        Colors.white.withOpacity(0.08),
                                      ],
                              ),
                            ),
                          ],
                        ),
                        if (_distancia != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  PhosphorIconsRegular.ruler,
                                  color: Colors.white60,
                                  size: 16,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  "Distancia actual: ${_distancia!.toStringAsFixed(0)} m",
                                  style: GoogleFonts.manrope(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ).animate().fadeIn(duration: 500.ms).slideY(begin: 0.3),
                  const SizedBox(height: 25),

                  // === Tabs ===
                  TabBar(
                    controller: _tabController,
                    labelColor: Colors.tealAccent,
                    unselectedLabelColor: Colors.white54,
                    indicatorColor: Colors.tealAccent,
                    tabs: _tabs,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 240,
                    child: !_consultaIniciada
                        ? Center(
                            child: Text(
                              "⚠️ Debe iniciar la consulta al llegar al domicilio",
                              style: GoogleFonts.manrope(
                                color: Colors.white70,
                                fontSize: 15,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          )
                        : TabBarView(
                            controller: _tabController,
                            children: _tabPages,
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.06),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!_consultaIniciada)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        "Iniciá la consulta para habilitar el cierre.",
                        style: GoogleFonts.manrope(
                          color: Colors.white60,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ElevatedButton.icon(
                    onPressed: _consultaIniciada ? finalizarConsulta : null,
                    icon: const Icon(
                      PhosphorIconsRegular.checkCircle,
                      color: Colors.white,
                    ),
                    label: Text(
                      "Finalizar Consulta",
                      style: GoogleFonts.manrope(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFEF4444),
                      disabledBackgroundColor: Colors.white24,
                      minimumSize: const Size(double.infinity, 58),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn(duration: 600.ms),
          ),
        ),
      ),
    );
  }

  Widget _pagoBadge({required String text, required Color color}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.6)),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: GoogleFonts.manrope(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 14,
        ),
      ),
    );
  }

  // ===================================================
  // 🧠 BADGE INTELIGENTE PARA MOSTRAR ESTADO DE PAGO
  // ===================================================
  Widget _pagarBadgeInteligente() {
    // Caso 1 → Pagado por Mercado Pago
    if (_pagoConfirmado && _metodoPago == "tarjeta") {
      return _pagoBadge(
        text: "💳 Pagado por la app",
        color: Colors.greenAccent,
      );
    }

    // Caso 2 → Seleccionó efectivo
    if (_metodoPago == "efectivo") {
      return _pagoBadge(
        text: "💵 Cobro pendiente (efectivo)",
        color: Colors.orangeAccent,
      );
    }

    // Caso 3 → Todavía no llega webhook (raro pero posible)
    return _pagoBadge(
      text: "⏳ Procesando pago...",
      color: Colors.yellowAccent,
    );
  }

  Widget _infoTile(IconData icon, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Icon(icon, color: Colors.white70, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(value,
                  style: GoogleFonts.manrope(color: Colors.white70)),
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
          gradient: const LinearGradient(
            colors: [
              Color(0xFF14B8A6),
              Color(0xFF0EA5E9),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.18),
              blurRadius: 12,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => page),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 18,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: Colors.white),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      text,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.manrope(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15.5,
                      ),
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
  }) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: enabled ? 1 : 0.72,
        child: Container(
          height: 54,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: colors),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white10),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 6,
                offset: const Offset(0, 3),
              )
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: enabled ? Colors.black : Colors.white70,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                text,
                style: GoogleFonts.manrope(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: enabled ? Colors.black : Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  } // ← cierre del método correctamente

  // ← AQUÍ VA dispose(), al mismo nivel que build() y initState()
  @override
  void dispose() {
    _posSub?.cancel();
    _ubicacionManager?.stop();
    _tabController.dispose();
    super.dispose();
  }

  // ← ESTE ES EL ÚNICO cierre de la clase
}
