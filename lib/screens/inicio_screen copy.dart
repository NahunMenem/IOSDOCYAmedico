// ==================================================
// 🧭 INICIOSCREEN (DocYa Pro) – VERSION FINAL SIN WEBSOCKET EN UI
// ==================================================

import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/background_service.dart';
import '../utils/local_notifications.dart';
import '../widgets/consulta_entrante_modal.dart';
import '../widgets/docya_snackbar.dart';
import '../widgets/recordatorio_elementos_medico.dart';

class InicioScreen extends StatefulWidget {
  final String userId;

  const InicioScreen({
    super.key,
    required this.userId,
  });

  @override
  State<InicioScreen> createState() => _InicioScreenState();
}

class _InicioScreenState extends State<InicioScreen>
    with SingleTickerProviderStateMixin {
  bool disponible = false;
  bool mostrarRecordatorio = false;
  bool _conectando = false;
  late GoogleMapController _mapController;
  int totalConsultas = 0;
  int totalGanancias = 0;
  Timer? _timerUbicacion;


  late AnimationController _pulseController;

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

  @override
  void initState() {
    super.initState();

    _pulseController =
        AnimationController(vsync: this, duration: const Duration(seconds: 2))
          ..repeat(reverse: false);

    _cargarDisponibilidad();
    _cargarStats();
    _escucharEventosBackground();
    _mostrarRecordatorioSiCorresponde();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _detenerServicioBackground();
    _timerUbicacion?.cancel();
    super.dispose();
    
  }

  // --------------------------------------------------------
  // 🔔 ESCUCHAR EVENTOS DEL BACKGROUND SERVICE
  // --------------------------------------------------------
  void _escucharEventosBackground() {
    final service = FlutterBackgroundService();

    service.on("consulta_nueva").listen((data) {
      mostrarConsultaEntrante(context, widget.userId);
      _cargarStats();
    });
  }

  Future<bool> _verificarUbicacionReal(BuildContext context) async {
    // 1) GPS del sistema
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      DocYaSnackbar.show(
        context,
        title: "Ubicación desactivada",
        message: "Activá el GPS del teléfono.",
        type: SnackType.error,
      );
      return false;
    }

    // 2) Permiso básico (WhenInUse es suficiente para iniciar)
    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      DocYaSnackbar.show(
        context,
        title: "Permiso requerido",
        message: "Debes otorgar acceso a tu ubicación.",
        type: SnackType.error,
      );
      return false;
    }

    // 3) 🔥 VALIDACIÓN REAL: ¿hay coordenadas?
    try {
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      if (pos.latitude == 0 || pos.longitude == 0) {
        throw Exception("Coordenadas inválidas");
      }

      return true;
    } catch (_) {
      DocYaSnackbar.show(
        context,
        title: "Ubicación no disponible",
        message: "No se pudo obtener tu ubicación actual.",
        type: SnackType.error,
      );
      return false;
    }
  }




  // --------------------------------------------------------
  // Cargar disponibilidad
  // --------------------------------------------------------
  Future<void> _cargarDisponibilidad() async {
    final prefs = await SharedPreferences.getInstance();
    disponible = prefs.getBool("disponible") ?? false;
    if (mounted) setState(() {});
  }

  Future<void> _guardarDisponibilidad(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool("disponible", value);
  }

  void _iniciarEnvioUbicacionPeriodico() {
    _timerUbicacion?.cancel();

    _timerUbicacion = Timer.periodic(
      const Duration(seconds: 20),
      (timer) async {
        if (!disponible) return;

        try {
          final pos = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.high,
          );

          await http.post(
            Uri.parse(
              "https://docya-railway-production.up.railway.app/medico/${widget.userId}/ubicacion",
            ),
            headers: {"Content-Type": "application/json"},
            body: jsonEncode({
              "lat": pos.latitude,
              "lng": pos.longitude,
            }),
          );

          debugPrint("📍 Ubicación enviada (foreground)");
        } catch (e) {
          debugPrint("❌ Error enviando ubicación: $e");
        }
      },
    );
  }


  // --------------------------------------------------------
  // Cargar estadísticas
  // --------------------------------------------------------
  Future<void> _cargarStats() async {
    try {
      final res = await http.get(
        Uri.parse(
            "https://docya-railway-production.up.railway.app/auth/medico/${widget.userId}/stats"),
      );

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        setState(() {
          totalConsultas = data["consultas"] ?? 0;
          totalGanancias = ((data["ganancias"] ?? 0) as num).round();
        });
      }
    } catch (_) {}
  }

  // --------------------------------------------------------
  // RECORDATORIO DIARIO
  // --------------------------------------------------------
  Future<void> _mostrarRecordatorioSiCorresponde() async {
    setState(() => mostrarRecordatorio = true);
  }

  // --------------------------------------------------------
  // 🚀 INICIAR SERVICIO BACKGROUND
  // --------------------------------------------------------
  Future<void> _iniciarServicioBackground() async {
    final service = FlutterBackgroundService();

    if (!(await service.isRunning())) {
      await service.configure(
        androidConfiguration: AndroidConfiguration(
          onStart: onStart,
          autoStart: false,
          isForegroundMode: true,
          notificationChannelId: 'docya_background',
          initialNotificationTitle: 'DocYa Pro activo',
          initialNotificationContent:
              'Enviando ubicación y escuchando consultas...',
          foregroundServiceNotificationId: 88,
        ),
        iosConfiguration: IosConfiguration(),
      );

      await service.startService();
    }

    // Enviar el userId al background
    service.invoke("setUserId", {"userId": widget.userId});
  }


  // --------------------------------------------------------
  // 🛑 DETENER SERVICIO BACKGROUND
  // --------------------------------------------------------
  Future<void> _detenerServicioBackground() async {
    final service = FlutterBackgroundService();
    if (await service.isRunning()) {
      service.invoke("stopService");
    }
    _timerUbicacion?.cancel();
    _timerUbicacion = null;

  }

  // --------------------------------------------------------
  // 🟢/🔴 TOGGLE DISPONIBLE
  // --------------------------------------------------------
  Future<void> _handleToggleDisponible(bool value) async {
    if (_conectando) return;

    if (value) {
      setState(() {
        _conectando = true;
        disponible = false;
      });

      // 1) Permisos
      final permisosOk = await _verificarUbicacionReal(context);
      if (!permisosOk) {
        setState(() => _conectando = false);
        return;
      }

      // 2) Guardar intención
      await _guardarDisponibilidad(true);

      // 3) Iniciar background (abre WS)
      await _iniciarServicioBackground();

      // 4) ESPERAR STATUS OK
      bool activado = false;

      for (int i = 0; i < 10; i++) {
        try {
          final res = await http.post(
            Uri.parse(
              "https://docya-railway-production.up.railway.app/medico/${widget.userId}/status",
            ),
            headers: {"Content-Type": "application/json"},
            body: jsonEncode({"disponible": true}),
          );

          final data = jsonDecode(res.body);
          if (data["ok"] == true) {
            activado = true;
            break;
          }
        } catch (_) {}

        await Future.delayed(const Duration(milliseconds: 500));
      }

      // 5) FALLÓ → rollback limpio
      if (!activado) {
        await _guardarDisponibilidad(false);
        setState(() {
          disponible = false;
          _conectando = false;
        });

        DocYaSnackbar.show(
          context,
          title: "Error",
          message: "No se pudo conectar. Revisá permisos o conexión.",
          type: SnackType.error,
        );
        return;
      }

      // ==================================================
      // 🟢 NUEVO → GUARDAR UBICACIÓN INICIAL DEL MÉDICO
      // ==================================================
      try {
        final pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );

        await http.post(
          Uri.parse(
            "https://docya-railway-production.up.railway.app/medico/${widget.userId}/ubicacion",
          ),
          headers: {"Content-Type": "application/json"},
          body: jsonEncode({
            "lat": pos.latitude,
            "lng": pos.longitude,
          }),
        );
      } catch (e) {
        debugPrint("⚠️ Error guardando ubicación inicial: $e");
      }

      // 6) TODO OK
      setState(() {
        disponible = true;
        _conectando = false;
      });

      _pulseController.repeat();
      // 🔥 ACÁ SÍ
      _iniciarEnvioUbicacionPeriodico();

      DocYaSnackbar.show(
        context,
        title: "🟢 Disponible",
        message: "Conectado. Podés bloquear el teléfono.",
        type: SnackType.success,
      );
    } else {
      // 🔴 APAGAR DISPONIBLE
      setState(() {
        disponible = false;
        _conectando = false;
      });

      await _guardarDisponibilidad(false);
      // 🛑 cortar envíos
      _timerUbicacion?.cancel();
      _timerUbicacion = null;

      try {
        await http.post(
          Uri.parse(
            "https://docya-railway-production.up.railway.app/medico/${widget.userId}/status",
          ),
          headers: {"Content-Type": "application/json"},
          body: jsonEncode({"disponible": false}),
        );
      } catch (_) {}

      _pulseController.stop();
      await _detenerServicioBackground();

      DocYaSnackbar.show(
        context,
        title: "🔴 No disponible",
        message: "Ya no recibirás consultas.",
        type: SnackType.error,
      );
    }

  }




  // --------------------------------------------------------
  // MAPA
  // --------------------------------------------------------
  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
    _mapController.setMapStyle(_mapStyle);
  }

  // --------------------------------------------------------
  // UI
  // --------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async => !disponible,
      child: Stack(
        children: [
          GoogleMap(
            onMapCreated: _onMapCreated,
            initialCameraPosition: const CameraPosition(
                target: LatLng(-34.6037, -58.3816), zoom: 12),
            myLocationEnabled: true,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
          ),

          // Logo
          Positioned(
            top: 55,
            left: 0,
            right: 0,
            child: Center(
              child: Image.asset("assets/DOCYAPROBLANCO.png", height: 40)
                  .animate()
                  .fadeIn(duration: 600.ms)
                  .slideY(begin: -0.3),
            ),
          ),

          if (disponible)
            Positioned(
              top: 190,
              left: 0,
              right: 0,
              child: Center(
                child: AnimatedBuilder(
                  animation: _pulseController,
                  builder: (_, __) {
                    final scale = 1 + (_pulseController.value * 1.2);
                    final opacity = 1 - _pulseController.value;
                    return Transform.scale(
                      scale: scale,
                      child: Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color:
                              const Color(0xFF14B8A6).withOpacity(opacity * 0.3),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

          if (disponible)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  DocYaSnackbar.show(
                    context,
                    title: "⚠ Modo disponible",
                    message: "Ponete en 'NO disponible' para usar la app.",
                    type: SnackType.warning,
                  );
                },
                child: Container(color: Colors.transparent),
              ),
            ),

          Positioned(
            top: 100,
            left: 20,
            right: 20,
            child: _buildCardDisponibilidad(),
          ),

          Positioned(
            bottom: 30,
            left: 20,
            right: 20,
            child: _buildStatsInferiores(),
          ),

          if (mostrarRecordatorio)
            RecordatorioElementosMedico(
              onClose: () => setState(() => mostrarRecordatorio = false),
            ),
        ],
      ),
    );
  }

  // --------------------------------------------------------
  // INFO CARDS
  // --------------------------------------------------------
  Widget _buildCardDisponibilidad() {
    return Card(
      color: Colors.white.withOpacity(0.95),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      elevation: 6,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(
                  disponible ? Icons.check_circle : Icons.cancel,
                  color: disponible ? const Color(0xFF14B8A6) : Colors.red,
                  size: 28,
                ),
                const SizedBox(width: 10),
                Text(
                  _conectando
                      ? "Conectando..."
                      : (disponible ? "Disponible" : "No disponible"),
                  style: GoogleFonts.manrope(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),

              ],
            ),
            _conectando
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFF14B8A6),
                    ),
                  )
                : Switch.adaptive(
                    value: disponible,
                    activeColor: const Color(0xFF14B8A6),
                    onChanged: _handleToggleDisponible,
                  ),

                      ],
                    ),
                  ),
                );
              }

  Widget _buildStatsInferiores() {
    return Card(
      color: Colors.white.withOpacity(0.95),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      elevation: 5,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            Column(
              children: [
                Text("Consultas",
                    style: GoogleFonts.manrope(
                        fontSize: 14, color: Colors.black54)),
                const SizedBox(height: 5),
                Text(
                  "$totalConsultas",
                  style: GoogleFonts.manrope(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87),
                ),
              ],
            ),
            Container(width: 1, height: 35, color: Colors.grey.shade300),
            Column(
              children: [
                Text("Ganancias",
                    style: GoogleFonts.manrope(
                        fontSize: 14, color: Colors.black54)),
                const SizedBox(height: 5),
                Text(
                  "\$${totalGanancias.toString()}",
                  style: GoogleFonts.manrope(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF14B8A6)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
