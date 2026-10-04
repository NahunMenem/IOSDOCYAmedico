// ==================================================
// 🧭 INICIOSCREEN (DocYa Pro) – VERSION FINAL SIN WEBSOCKET EN UI
// Fix: _escucharEventosBackground usaba context local en vez del global
// ==================================================

import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:flutter_animate/flutter_animate.dart';
import '../services/active_consultation_service.dart';
import '../services/background_service.dart';
import '../services/consulta_navigation.dart';
import '../globals.dart';
import '../widgets/active_consultation_home_card.dart';
import '../widgets/docya_snackbar.dart';
import '../widgets/recordatorio_elementos_medico.dart';
import '../widgets/consultation_map_marker.dart';
import 'teleconsulta_detalle_screen.dart';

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
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  bool disponible = false;
  bool mostrarRecordatorio = false;
  bool _conectando = false;
  bool _notifGranted = true;
  bool _notifChecked = false;
  bool _locationGranted = true;
  bool _locationChecked = false;
  bool _restaurandoConsulta = false;
  late GoogleMapController _mapController;
  int totalConsultas = 0;
  int totalGanancias = 0;
  Timer? _timerUbicacion;
  Timer? _timerConsultasMapa;
  bool _cargandoConsultasMapa = false;
  bool _cargandoTeleconsultasMapa = false;
  bool _enfocarTeleconsultasDespuesDeDomicilio = false;
  bool _mapReady = false;
  Map<String, dynamic>? _consultaDomicilioMapa;
  List<Map<String, dynamic>> _teleconsultasMapa = [];
  Map<String, dynamic>? _teleconsultaSeleccionada;
  final Map<String, BitmapDescriptor> _marcadoresMapa = {};
  final Map<String, Map<String, dynamic>> _detalleTeleconsultas = {};
  bool _mostrarConsultaMapa = false;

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
    WidgetsBinding.instance.addObserver(this);

    _pulseController =
        AnimationController(vsync: this, duration: const Duration(seconds: 2))
          ..repeat(reverse: false);

    _cargarDisponibilidad();
    _cargarStats();
    _cargarConsultasMapa();
    _timerConsultasMapa = Timer.periodic(
      const Duration(seconds: 12),
      (_) => _cargarConsultasMapa(),
    );
    _escucharEventosBackground();
    _mostrarRecordatorioSiCorresponde();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reanudarDisponibilidadSiCorresponde();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _restaurarConsultaActivaSiExiste();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkNotificationPermission();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkLocationPermission();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _actualizarUbicacionSilenciosa();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pulseController.dispose();
    _detenerServicioBackground();
    _timerUbicacion?.cancel();
    _timerConsultasMapa?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _restaurarConsultaActivaSiExiste();
      _cargarConsultasMapa();
      _checkLocationPermission();
      _actualizarUbicacionSilenciosa();
    }
  }

  // --------------------------------------------------------
  // 🔔 ESCUCHAR EVENTOS DEL BACKGROUND SERVICE
  //
  // FIX: antes usaba `context` (el BuildContext local de este
  // widget), lo que fallaba si el médico estaba en otra pantalla
  // cuando llegaba la consulta (el context de InicioScreen ya no
  // era el context activo del árbol de widgets).
  //
  // Ahora usamos navigatorKey.currentContext que siempre apunta
  // al context activo actual, sin importar en qué pantalla esté
  // el médico. Además usamos addPostFrameCallback para garantizar
  // que no interrumpimos una animación de navegación en curso.
  // --------------------------------------------------------
  void _escucharEventosBackground() {
    final service = getBackgroundServiceInstance();

    service.on("consulta_nueva").listen((data) {
      // Solo recargar stats; la apertura del modal la gestiona
      // exclusivamente NotificationService._bindBackgroundConsultaListener
      // en main.dart (con reintentos). Tener dos llamadas simultáneas
      // provoca que la primera bloquee el guard y, si falla, la segunda
      // queda vetada sin posibilidad de reintento.
      _cargarStats();
      _restaurarConsultaActivaSiExiste();
      _cargarConsultasMapa();
    });
  }

  Future<void> _cargarConsultasMapa() async {
    if (_cargandoConsultasMapa) return;
    _cargandoConsultasMapa = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token_medico') ?? '';
      final tipo = (prefs.getString('medico_tipo') ?? 'medico').toLowerCase();
      if (tipo != 'enfermero') unawaited(_cargarTeleconsultasMapa(token));

      final response = await http.get(
        Uri.parse('$API_URL/consultas/disponibles/${widget.userId}'),
        headers: {if (token.isNotEmpty) 'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200 || !mounted) return;
      final domicilios = (jsonDecode(response.body) as List<dynamic>)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .where(_tieneCoordenadas)
          .toList();
      final anterior = _consultaDomicilioMapa?['id']?.toString();
      final seleccionado = domicilios.firstWhere(
        (item) => item['id'].toString() == anterior,
        orElse: () =>
            domicilios.isEmpty ? <String, dynamic>{} : domicilios.first,
      );
      final domicilio = seleccionado.isEmpty ? null : seleccionado;
      final cambioDomicilio = domicilio?['id']?.toString() != anterior;
      setState(() {
        _consultaDomicilioMapa = domicilio;
        if (domicilio != null && cambioDomicilio) {
          _mostrarConsultaMapa = true;
        }
        if (domicilio == null) {
          _mostrarConsultaMapa = _teleconsultasMapa.isNotEmpty;
        }
      });
      if (domicilio != null) {
        final id = domicilio['id'].toString();
        if (!_marcadoresMapa.containsKey('dom_$id')) {
          _marcadoresMapa['dom_$id'] = await buildConsultationMapMarker(
            label: 'Paciente',
            photoUrl: domicilio['paciente_foto_perfil']?.toString(),
          );
          if (mounted) setState(() {});
        }
        if (cambioDomicilio) {
          _enfocarEnMapa([_posicion(domicilio)!], singlePointZoom: 12.5);
        }
      } else if (_teleconsultasMapa.isNotEmpty &&
          (_enfocarTeleconsultasDespuesDeDomicilio || anterior != null)) {
        _enfocarTeleconsultasDespuesDeDomicilio = false;
        _enfocarTeleconsultasEnMapa();
      }
    } catch (_) {
      // El mapa principal permanece disponible ante errores de red.
    } finally {
      _cargandoConsultasMapa = false;
    }
  }

  bool _tieneCoordenadas(Map<String, dynamic> consulta) =>
      _posicion(consulta) != null;

  LatLng? _posicion(Map<String, dynamic> consulta) {
    final lat = double.tryParse(consulta['lat']?.toString() ?? '');
    final lng = double.tryParse(consulta['lng']?.toString() ?? '');
    if (lat == null || lng == null || (lat == 0 && lng == 0)) return null;
    final factor = consulta['canal_atencion'] == 'teleconsulta' ? 100 : 1000;
    return LatLng(
        (lat * factor).round() / factor, (lng * factor).round() / factor);
  }

  Future<void> _cargarTeleconsultasMapa(String token) async {
    if (_cargandoTeleconsultasMapa) return;
    _cargandoTeleconsultasMapa = true;
    try {
      final response = await http.get(
        Uri.parse('$API_URL/teleconsultas/pendientes'),
        headers: {if (token.isNotEmpty) 'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200 || !mounted) return;
      final consultas = (jsonDecode(response.body) as List<dynamic>)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .map((item) => {...item, 'canal_atencion': 'teleconsulta'})
          .toList();
      final idsNuevos = consultas.map((item) => item['id'].toString()).toSet();
      final idsPrevios =
          _teleconsultasMapa.map((item) => item['id'].toString()).toSet();
      final cambio = idsNuevos.length != idsPrevios.length ||
          !idsPrevios.containsAll(idsNuevos);
      await Future.wait(consultas.map((consulta) async {
        final id = consulta['id'].toString();
        consulta.addAll(_detalleTeleconsultas[id] ?? const {});
        if (!_tieneCoordenadas(consulta)) {
          try {
            final detalle = await http.get(
              Uri.parse('$API_URL/consultas/$id'),
              headers: {if (token.isNotEmpty) 'Authorization': 'Bearer $token'},
            ).timeout(const Duration(seconds: 8));
            if (detalle.statusCode == 200) {
              final data =
                  Map<String, dynamic>.from(jsonDecode(detalle.body) as Map);
              _detalleTeleconsultas[id] = data;
              consulta.addAll(data);
              consulta['canal_atencion'] = 'teleconsulta';
            }
          } catch (_) {}
        }
        if (_tieneCoordenadas(consulta) &&
            !_marcadoresMapa.containsKey('tele_$id')) {
          _marcadoresMapa['tele_$id'] = await buildConsultationMapMarker(
            label: 'Paciente',
            photoUrl: consulta['paciente_foto_perfil']?.toString(),
            teleconsulta: true,
          );
        }
      }));
      if (!mounted) return;
      setState(() {
        _teleconsultasMapa = consultas;
        _teleconsultaSeleccionada = consultas.isEmpty
            ? null
            : consultas.firstWhere(
                (item) =>
                    item['id'].toString() ==
                    _teleconsultaSeleccionada?['id']?.toString(),
                orElse: () => consultas.first,
              );
        _detalleTeleconsultas.removeWhere((id, _) => !idsNuevos.contains(id));
        _marcadoresMapa.removeWhere((id, _) =>
            id.startsWith('tele_') && !idsNuevos.contains(id.substring(5)));
        if (_consultaDomicilioMapa == null && consultas.isNotEmpty) {
          _mostrarConsultaMapa = true;
        } else if (_consultaDomicilioMapa == null && consultas.isEmpty) {
          _mostrarConsultaMapa = false;
        }
      });
      if (_consultaDomicilioMapa == null && cambio && consultas.isNotEmpty) {
        if (_cargandoConsultasMapa) {
          _enfocarTeleconsultasDespuesDeDomicilio = true;
        } else {
          _enfocarTeleconsultasEnMapa();
        }
      }
    } catch (_) {
      // Una falla de teleconsultas no bloquea el mapa ni las consultas a domicilio.
    } finally {
      _cargandoTeleconsultasMapa = false;
    }
  }

  Future<void> _enfocarTeleconsultasEnMapa() async {
    if (!_mapReady || _consultaDomicilioMapa != null) return;
    final points =
        _teleconsultasMapa.map(_posicion).whereType<LatLng>().toList();
    await _enfocarEnMapa(points);
  }

  Future<void> _enfocarEnMapa(List<LatLng> points,
      {double singlePointZoom = 8.5}) async {
    if (!_mapReady || points.isEmpty) return;
    if (points.length == 1 || points.every((point) => point == points.first)) {
      await _mapController.animateCamera(
          CameraUpdate.newLatLngZoom(points.first, singlePointZoom));
      return;
    }
    await _mapController.animateCamera(CameraUpdate.newLatLngBounds(
      LatLngBounds(
        southwest: LatLng(
          points.map((p) => p.latitude).reduce((a, b) => a < b ? a : b),
          points.map((p) => p.longitude).reduce((a, b) => a < b ? a : b),
        ),
        northeast: LatLng(
          points.map((p) => p.latitude).reduce((a, b) => a > b ? a : b),
          points.map((p) => p.longitude).reduce((a, b) => a > b ? a : b),
        ),
      ),
      70,
    ));
  }

  void _abrirConsultaMapa(Map<String, dynamic> consulta) {
    Navigator.of(context)
        .push(MaterialPageRoute(
      builder: (_) => TeleconsultaDetalleScreen(
        consulta: consulta,
        medicoId: int.tryParse(widget.userId) ?? 0,
      ),
    ))
        .then((_) {
      if (mounted) _cargarConsultasMapa();
    });
  }

  /// Detecta sola una consulta ya asignada/en curso (domicilio O
  /// teleconsulta) sin esperar un push nuevo y sin volver a aceptar nada.
  /// Antes esto solo cubría domicilio (vía /consultas/asignadas); ahora
  /// delega en ActiveConsultationService, que unifica ambos circuitos con
  /// un solo llamado al backend.
  Future<void> _restaurarConsultaActivaSiExiste() async {
    if (!mounted || _restaurandoConsulta) return;

    _restaurandoConsulta = true;
    debugPrint(
        "🔎 InicioScreen: verificando consulta activa para medico=${widget.userId}");
    try {
      final prefs = await SharedPreferences.getInstance();
      final medicoId = prefs.getString("medico_id") ?? widget.userId;

      await ActiveConsultationService.instance.refrescar(medicoId);
      final info = ActiveConsultationService.instance.current;
      if (info == null) {
        debugPrint(
            "🔎 InicioScreen: sin consulta activa para medico=$medicoId");
        return;
      }

      debugPrint(
          "🔎 InicioScreen: consulta activa id=${info.consultaId} estado=${info.estado}");

      await prefs.setString("consulta_activa_id", info.consultaId.toString());
      debugPrint(
          "💾 InicioScreen: consulta_activa_id=${info.consultaId} guardado");

      if (!mounted) return;
      debugPrint("🧭 InicioScreen: navegando a pantalla de consulta activa");
      Navigator.of(context).push(
        buildActiveConsultationRoute(info, medicoId: medicoId),
      );
    } catch (e) {
      debugPrint("Error restaurando consulta activa desde home: $e");
    } finally {
      _restaurandoConsulta = false;
    }
  }

  Future<void> _actualizarUbicacionSilenciosa() async {
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) return;

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      ).timeout(const Duration(seconds: 8));

      if (pos.latitude == 0 || pos.longitude == 0) return;

      await http
          .post(
            Uri.parse("$API_URL/medico/${widget.userId}/ubicacion"),
            headers: {"Content-Type": "application/json"},
            body: jsonEncode({"lat": pos.latitude, "lng": pos.longitude}),
          )
          .timeout(const Duration(seconds: 6));

      debugPrint("📍 Ubicación silenciosa actualizada al abrir app");
    } catch (_) {
      // Silencioso — no afecta la experiencia del usuario
    }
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

    if (Platform.isIOS && permission == LocationPermission.whileInUse) {
      final alwaysStatus = await ph.Permission.locationAlways.request();
      if (!alwaysStatus.isGranted) {
        DocYaSnackbar.show(
          context,
          title: "Permiso en segundo plano",
          message:
              "En iPhone seleccioná 'Siempre' para recibir consultas con la app bloqueada.",
          type: SnackType.warning,
        );
      }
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

  Future<void> _reanudarDisponibilidadSiCorresponde() async {
    final prefs = await SharedPreferences.getInstance();
    final debeEstarDisponible = prefs.getBool("disponible") ?? false;
    if (!mounted || !debeEstarDisponible) return;

    setState(() {
      disponible = true;
      _conectando = true;
    });

    try {
      await _iniciarServicioBackground();
      await http.post(
        Uri.parse("$API_URL/medico/${widget.userId}/status"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "disponible": true,
          "platform": Theme.of(context).platform.name,
        }),
      );
      _iniciarEnvioUbicacionPeriodico();
    } catch (e) {
      debugPrint("No se pudo reanudar disponibilidad: $e");
    } finally {
      if (mounted) setState(() => _conectando = false);
    }
  }

  Future<void> _guardarDisponibilidad(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool("disponible", value);
  }

  bool _ubicacionPeriodicaPreConsultaActiva() => false;

  void _iniciarEnvioUbicacionPeriodico() {
    _timerUbicacion?.cancel();
    _timerUbicacion = null;
    if (!_ubicacionPeriodicaPreConsultaActiva()) return;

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
              "$API_URL/medico/${widget.userId}/ubicacion",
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
        Uri.parse("$API_URL/auth/medico/${widget.userId}/stats"),
      );

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (mounted) {
          setState(() {
            totalConsultas = data["consultas"] ?? 0;
            final gananciasNetas = data["ganancias_netas_estimadas"];
            if (gananciasNetas is num) {
              totalGanancias = gananciasNetas.round();
            } else {
              final gananciasBrutas = (data["ganancias"] ?? 0) as num;
              final profesionalPorcentaje =
                  ((data["profesional_porcentaje"] ?? 80) as num) / 100;
              totalGanancias =
                  (gananciasBrutas * profesionalPorcentaje).round();
            }
          });
        }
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
    // Background WS/ping/ubicacion periodica desactivados.
    // Las consultas llegan por push/listado. La ubicacion en vivo se inicia
    // cuando hay una consulta aceptada.
    return;
  }

  // --------------------------------------------------------
  // 🛑 DETENER SERVICIO BACKGROUND
  // --------------------------------------------------------
  Future<void> _detenerServicioBackground() async {
    if (await isBackgroundServiceRunning()) {
      await sendBackgroundCommand("stopService");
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
              "$API_URL/medico/${widget.userId}/status",
            ),
            headers: {"Content-Type": "application/json"},
            body: jsonEncode({
              "disponible": true,
              "platform": Theme.of(context).platform.name,
            }),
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
      // 🟢 GUARDAR UBICACIÓN INICIAL DEL MÉDICO
      // ==================================================
      try {
        final pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );

        await http.post(
          Uri.parse(
            "$API_URL/medico/${widget.userId}/ubicacion",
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
      _timerUbicacion?.cancel();
      _timerUbicacion = null;

      // Reintentar hasta 3 veces para asegurar que el backend reciba el cambio
      for (int i = 0; i < 3; i++) {
        try {
          final res = await http
              .post(
                Uri.parse("$API_URL/medico/${widget.userId}/status"),
                headers: {"Content-Type": "application/json"},
                body: jsonEncode({
                  "disponible": false,
                  "platform": Theme.of(context).platform.name,
                }),
              )
              .timeout(const Duration(seconds: 8));
          if (res.statusCode == 200) break;
        } catch (e) {
          debugPrint("⚠️ Error al marcar no disponible (intento ${i + 1}): $e");
          await Future.delayed(const Duration(seconds: 1));
        }
      }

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
  // 🔔 NOTIFICACIONES
  // --------------------------------------------------------
  bool _isNotifAccepted(ph.PermissionStatus s) =>
      s.isGranted || s.isLimited || s.isProvisional;

  Future<void> _checkNotificationPermission() async {
    var status = await ph.Permission.notification.status;
    if (!_isNotifAccepted(status) && !status.isPermanentlyDenied) {
      status = await ph.Permission.notification.request();
    }
    if (!mounted) return;
    setState(() {
      _notifGranted = _isNotifAccepted(status);
      _notifChecked = true;
    });
  }

  // --------------------------------------------------------
  // 📍 UBICACIÓN
  // --------------------------------------------------------
  bool _isLocationAccepted(LocationPermission p) =>
      p == LocationPermission.always || p == LocationPermission.whileInUse;

  Future<void> _checkLocationPermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (!mounted) return;
      setState(() {
        _locationGranted = false;
        _locationChecked = true;
      });
      return;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (!mounted) return;
    setState(() {
      _locationGranted = _isLocationAccepted(permission);
      _locationChecked = true;
    });
  }

  // --------------------------------------------------------
  // MAPA
  // --------------------------------------------------------
  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
    _mapReady = true;
    _mapController.setMapStyle(_mapStyle);
    if (_consultaDomicilioMapa != null) {
      _enfocarEnMapa([_posicion(_consultaDomicilioMapa!)!],
          singlePointZoom: 12.5);
    } else {
      _enfocarTeleconsultasEnMapa();
    }
  }

  String _zonaConsulta(Map<String, dynamic> consulta) {
    final localidad = (consulta['localidad'] ?? '').toString().trim();
    final provincia = (consulta['provincia'] ?? '').toString().trim();
    if (localidad.isNotEmpty && provincia.isNotEmpty)
      return '$localidad, $provincia';
    if (localidad.isNotEmpty) return localidad;
    if (provincia.isNotEmpty) return provincia;
    return 'Zona aproximada';
  }

  Widget _buildConsultaEntrante(Map<String, dynamic> consulta,
      {bool teleconsulta = false}) {
    final azul = teleconsulta;
    final color = azul ? const Color(0xFF4B9EFF) : const Color(0xFF25D7C8);
    final nombre =
        (consulta['paciente_menor_nombre'] ?? '').toString().trim().isNotEmpty
            ? consulta['paciente_menor_nombre'].toString()
            : (consulta['paciente_nombre'] ?? 'Paciente').toString();
    final detalles = <String>[
      '${azul ? 'Teleconsulta' : 'Consulta a domicilio'} · ${_zonaConsulta(consulta)}',
    ];
    if (!azul && consulta['distancia_km'] != null) {
      detalles.add('${consulta['distancia_km']} km');
    }
    if (!azul && consulta['tiempo_estimado_min'] != null) {
      detalles.add('${consulta['tiempo_estimado_min']} min');
    }
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFF102730).withOpacity(0.97),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: color.withOpacity(0.65)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x55000000), blurRadius: 16, offset: Offset(0, 6))
        ],
      ),
      child: Row(children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
              color: color.withOpacity(0.16), shape: BoxShape.circle),
          child: Icon(azul ? Icons.videocam_rounded : Icons.home_rounded,
              color: color),
        ),
        const SizedBox(width: 11),
        Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
              Text(nombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.manrope(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w800)),
              Text(detalles.join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: azul ? const Color(0xFF9FCBFF) : Colors.white70,
                      fontSize: 11)),
            ])),
        TextButton(
          onPressed: () => _abrirConsultaMapa(consulta),
          style: TextButton.styleFrom(
              foregroundColor: color,
              padding: const EdgeInsets.symmetric(horizontal: 8)),
          child: const Text('Ver consulta'),
        ),
      ]),
    );
  }

  // --------------------------------------------------------
  // UI
  // --------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final statsBottomSpacing = 56 + MediaQuery.of(context).padding.bottom;
    final hayDomicilio = _consultaDomicilioMapa != null;
    final hayConsulta = hayDomicilio || _teleconsultasMapa.isNotEmpty;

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
            markers: {
              if (_consultaDomicilioMapa != null)
                Marker(
                  markerId: MarkerId('dom_${_consultaDomicilioMapa!['id']}'),
                  position: _posicion(_consultaDomicilioMapa!)!,
                  icon:
                      _marcadoresMapa['dom_${_consultaDomicilioMapa!['id']}'] ??
                          BitmapDescriptor.defaultMarkerWithHue(
                              BitmapDescriptor.hueGreen),
                  infoWindow: const InfoWindow(title: 'Consulta a domicilio'),
                  onTap: () => setState(() => _mostrarConsultaMapa = true),
                ),
              if (!hayDomicilio)
                for (final consulta in _teleconsultasMapa)
                  if (_tieneCoordenadas(consulta))
                    Marker(
                      markerId: MarkerId('tele_${consulta['id']}'),
                      position: _posicion(consulta)!,
                      icon: _marcadoresMapa['tele_${consulta['id']}'] ??
                          BitmapDescriptor.defaultMarkerWithHue(
                              BitmapDescriptor.hueAzure),
                      infoWindow: InfoWindow(
                        title: (consulta['paciente_nombre'] ?? 'Paciente')
                            .toString(),
                        snippet: 'Teleconsulta · ${_zonaConsulta(consulta)}',
                      ),
                      onTap: () => setState(() {
                        _teleconsultaSeleccionada = consulta;
                        _mostrarConsultaMapa = true;
                      }),
                    ),
            },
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

          if (disponible && !hayConsulta)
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
                          color: const Color(0xFF14B8A6)
                              .withOpacity(opacity * 0.3),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          if (disponible && !hayConsulta)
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
          if (!hayConsulta)
            Positioned(
              top: 100,
              left: 20,
              right: 20,
              child: Column(
                children: [
                  ActiveConsultationHomeCard(
                    onReingresar: (info) async {
                      final prefs = await SharedPreferences.getInstance();
                      final medicoId =
                          prefs.getString("medico_id") ?? widget.userId;
                      if (!mounted) return;
                      Navigator.of(context).push(
                        buildActiveConsultationRoute(info, medicoId: medicoId),
                      );
                    },
                  ),
                  _buildCardDisponibilidad(),
                  if (_notifChecked && !_notifGranted) ...[
                    const SizedBox(height: 10),
                    _buildNotifBanner(),
                  ],
                  if (_locationChecked && !_locationGranted) ...[
                    const SizedBox(height: 10),
                    _buildLocationBanner(),
                  ],
                ],
              ),
            ),
          if (!hayConsulta)
            Positioned(
              bottom: statsBottomSpacing,
              left: 20,
              right: 20,
              child: _buildStatsInferiores(),
            ),
          if (_mostrarConsultaMapa && _consultaDomicilioMapa != null)
            Positioned(
              bottom: MediaQuery.of(context).padding.bottom + 96,
              left: 18,
              right: 18,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                _buildConsultaEntrante(_consultaDomicilioMapa!),
                if (_teleconsultasMapa.isNotEmpty)
                  _buildConsultaEntrante(_teleconsultasMapa.first,
                      teleconsulta: true),
                if (_teleconsultasMapa.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '+ ${_teleconsultasMapa.length - 1} teleconsultas disponibles',
                      style: const TextStyle(
                          color: Color(0xFF9FCBFF), fontSize: 11),
                    ),
                  ),
              ]),
            ),
          if (_mostrarConsultaMapa &&
              !hayDomicilio &&
              _teleconsultaSeleccionada != null)
            Positioned(
              bottom: MediaQuery.of(context).padding.bottom + 96,
              left: 18,
              right: 18,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                _buildConsultaEntrante(_teleconsultaSeleccionada!,
                    teleconsulta: true),
                if (_teleconsultasMapa.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${_teleconsultasMapa.length} teleconsultas disponibles',
                      style: const TextStyle(
                          color: Color(0xFF9FCBFF), fontSize: 11),
                    ),
                  ),
              ]),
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

  Widget _buildNotifBanner() {
    return Card(
      color: const Color(0xFFFFFBEB).withOpacity(0.97),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFFFBBF24).withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.notifications_off_rounded,
                color: Color(0xFFD97706),
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Activá las notificaciones',
                    style: GoogleFonts.manrope(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Para recibir consultas de pacientes y usar DocYa Pro correctamente necesitás tener las notificaciones activas.',
                    style: GoogleFonts.manrope(
                      fontSize: 11.5,
                      color: Colors.black54,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                GestureDetector(
                  onTap: () async {
                    await _checkNotificationPermission();
                    if (!mounted) return;
                    if (_notifGranted) {
                      DocYaSnackbar.show(
                        context,
                        title: 'Notificaciones activas',
                        message: 'Ya podés recibir consultas de pacientes.',
                        type: SnackType.success,
                      );
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF14B8A6),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Activar',
                      style: GoogleFonts.manrope(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                GestureDetector(
                  onTap: () => ph.openAppSettings(),
                  child: Text(
                    'Ajustes',
                    style: GoogleFonts.manrope(
                      color: const Color(0xFF14B8A6),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLocationBanner() {
    return Card(
      color: const Color(0xFFFFF1F2).withOpacity(0.97),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withOpacity(0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.location_off_rounded,
                color: Color(0xFFDC2626),
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ubicación desactivada',
                    style: GoogleFonts.manrope(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Sin GPS no podés ponerte disponible ni recibir consultas de pacientes.',
                    style: GoogleFonts.manrope(
                      fontSize: 11.5,
                      color: Colors.black54,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                GestureDetector(
                  onTap: () async {
                    await _checkLocationPermission();
                    if (!mounted) return;
                    if (_locationGranted) {
                      DocYaSnackbar.show(
                        context,
                        title: 'Ubicación activa',
                        message: 'Ya podés recibir consultas.',
                        type: SnackType.success,
                      );
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDC2626),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Activar',
                      style: GoogleFonts.manrope(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                GestureDetector(
                  onTap: () => ph.openAppSettings(),
                  child: Text(
                    'Ajustes',
                    style: GoogleFonts.manrope(
                      color: const Color(0xFFDC2626),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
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
                Text(
                  "Consultas",
                  style: GoogleFonts.manrope(
                    fontSize: 14,
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  "$totalConsultas",
                  style: GoogleFonts.manrope(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
            Container(width: 1, height: 35, color: Colors.grey.shade300),
            Column(
              children: [
                Text(
                  "Ganancias",
                  style: GoogleFonts.manrope(
                    fontSize: 14,
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  "\$${totalGanancias.toString()}",
                  style: GoogleFonts.manrope(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF14B8A6),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
