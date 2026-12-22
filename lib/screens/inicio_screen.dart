// ==================================================
// 🧭 INICIOSCREEN (DocYa Pro) – VERSION FINAL SIN WEBSOCKET EN UI
// Fix: _escucharEventosBackground usaba context local en vez del global
// ==================================================

import 'dart:convert';
import 'dart:async';
import 'dart:io';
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
import '../services/consultation_route_service.dart';
import '../services/consultation_offer_state.dart';
import '../widgets/consultation_map_marker.dart';
import '../globals.dart';
import '../widgets/active_consultation_home_card.dart';
import '../widgets/docya_snackbar.dart';
import '../widgets/prioridad_teleconsultas_card.dart';
import '../widgets/recordatorio_elementos_medico.dart';
import 'dashboard_screen.dart';
import 'teleconsulta_detalle_screen.dart';

class InicioScreen extends StatefulWidget {
  final String userId;
  final ValueChanged<bool>? onConsultationFocusChanged;

  const InicioScreen({
    super.key,
    required this.userId,
    this.onConsultationFocusChanged,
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
  int? _consultaActivaAnteriorId;
  late GoogleMapController _mapController;
  int totalConsultas = 0;
  int totalGanancias = 0;
  Timer? _timerUbicacion;
  Timer? _timerConsultasMapa;
  Timer? _timerPrioridad;
  Map<String, dynamic>? _prioridad;
  bool _cargandoPrioridad = false;
  bool _cargandoConsultaMapa = false;
  Map<String, dynamic>? _consultaDomicilioMapa;
  List<Map<String, dynamic>> _consultasDomicilioMapa = [];
  List<Map<String, dynamic>> _teleconsultasMapa = [];
  Map<String, dynamic>? _teleconsultaSeleccionada;
  bool _cargandoTeleconsultasMapa = false;
  final Map<String, BitmapDescriptor> _teleconsultaMarkers = {};
  final Map<String, Map<String, dynamic>> _teleconsultaDetalles = {};
  bool _mostrandoConsultaMapa = false;
  bool _mapReady = false;
  LatLng? _ubicacionActualMapa;
  BitmapDescriptor? _consultaMarkerDocya;
  BitmapDescriptor? _medicoMarkerDocya;
  List<LatLng> _rutaConsulta = [];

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
    consultationOffer.addListener(_actualizarOfertaEnMapa);
    _consultaActivaAnteriorId =
        ActiveConsultationService.instance.current?.consultaId;
    ActiveConsultationService.instance.addListener(_alCambiarConsultaActiva);

    _pulseController =
        AnimationController(vsync: this, duration: const Duration(seconds: 2))
          ..repeat(reverse: false);

    _cargarDisponibilidad();
    _cargarStats();
    _cargarPrioridad();
    _timerPrioridad = Timer.periodic(const Duration(minutes: 1), (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        _cargarPrioridad();
      }
    });
    _prepararMarcadorConsulta();
    _cargarFotoPerfilMapa();
    _escucharEventosBackground();
    _timerConsultasMapa = Timer.periodic(const Duration(seconds: 12), (_) {
      _cargarConsultaDomicilioMapa();
    });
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _cargarConsultaDomicilioMapa();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    consultationOffer.removeListener(_actualizarOfertaEnMapa);
    ActiveConsultationService.instance.removeListener(_alCambiarConsultaActiva);
    _pulseController.dispose();
    _detenerServicioBackground();
    _timerUbicacion?.cancel();
    _timerConsultasMapa?.cancel();
    _timerPrioridad?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _cargarStats();
      _cargarPrioridad();
      _restaurarConsultaActivaSiExiste();
      _checkNotificationPermission();
      _checkLocationPermission();
      _actualizarUbicacionSilenciosa();
      _cargarConsultaDomicilioMapa();
    }
  }

  Future<void> _cargarPrioridad() async {
    if (_cargandoPrioridad || !mounted) return;
    _cargandoPrioridad = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token_medico');
      if (token == null || token.isEmpty || prefs.getString('medico_tipo') == 'enfermero') return;
      final response = await http.get(
        Uri.parse('$API_URL/teleconsultas/mi-prioridad'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 5));
      if (!mounted) return;
      final estado = response.statusCode == 200
          ? jsonDecode(response.body) as Map<String, dynamic>
          : null;
      setState(() => _prioridad = estado?['activo'] == true ? estado : null);
    } catch (_) {
      if (mounted) setState(() => _prioridad = null);
    } finally {
      _cargandoPrioridad = false;
    }
  }

  void _alCambiarConsultaActiva() {
    final consulta = ActiveConsultationService.instance.current;
    if (consulta != null) {
      _consultaActivaAnteriorId = consulta.consultaId;
      return;
    }
    if (_consultaActivaAnteriorId == null) return;
    _consultaActivaAnteriorId = null;
    _restaurarMapaSinConsulta();
    _cargarStats();
    _cargarPrioridad();
    _cargarConsultaDomicilioMapa();
  }

  void _restaurarMapaSinConsulta() {
    if (!mounted || !_mapReady ||
        _consultaDomicilioMapa != null || _teleconsultasMapa.isNotEmpty) return;
    final ubicacion = _ubicacionActualMapa;
    if (ubicacion == null) return;
    unawaited(_mapController.animateCamera(
      CameraUpdate.newLatLngZoom(ubicacion, 14.5),
    ));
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
      _cargarConsultaDomicilioMapa();
    });
  }

  Future<void> _cargarConsultaDomicilioMapa() async {
    if (_cargandoConsultaMapa) return;
    _cargandoConsultaMapa = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token_medico') ?? '';
      final tipo = (prefs.getString('medico_tipo') ?? 'medico').toLowerCase();
      unawaited(_cargarTeleconsultasMapa(token, tipo != 'enfermero'));
      final res = await http.get(
        Uri.parse('$API_URL/consultas/disponibles/${widget.userId}'),
        headers: {if (token.isNotEmpty) 'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200 || !mounted) return;

      final items = (jsonDecode(res.body) as List<dynamic>)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .where((item) {
        final lat = double.tryParse((item['lat'] ?? '').toString());
        final lng = double.tryParse((item['lng'] ?? '').toString());
        return lat != null && lng != null && lat != 0 && lng != 0;
      }).toList();
      final idAnterior = _consultaDomicilioMapa?['id']?.toString();
      final offer = consultationOffer.value;
      if (offer != null &&
          !items
              .any((item) => item['id'].toString() == offer['id'].toString())) {
        items.insert(0, offer);
      }
      final selectedIndex =
          items.indexWhere((item) => item['id'].toString() == idAnterior);
      final siguiente = offer ??
          (items.isEmpty ? null : items[selectedIndex < 0 ? 0 : selectedIndex]);
      final idNuevo = siguiente?['id']?.toString();
      if (!mounted) return;
      setState(() {
        _consultasDomicilioMapa = items;
        _consultaDomicilioMapa = siguiente;
        if (idNuevo != null && idNuevo != idAnterior) {
          _mostrandoConsultaMapa = true;
        }
        if (idNuevo == null) {
          _mostrandoConsultaMapa = _teleconsultasMapa.isNotEmpty;
        }
        if (idNuevo != idAnterior) {
          _rutaConsulta = [];
          _consultaMarkerDocya = null;
        }
      });
      widget.onConsultationFocusChanged?.call(siguiente != null);
      if (siguiente != null) {
        if (idNuevo != idAnterior) {
          _prepararMarcadorConsulta(consulta: siguiente);
          _cargarRutaConsulta();
        }
        if (idNuevo != idAnterior) _enfocarConsultaEnMapa(siguiente);
      } else if (idAnterior != null && _teleconsultasMapa.isNotEmpty) {
        _enfocarTeleconsultasEnMapa(_teleconsultasMapa);
      }
    } catch (_) {
      // El mapa sigue funcionando aunque el listado momentáneamente no cargue.
    } finally {
      _cargandoConsultaMapa = false;
    }
  }

  Future<void> _cargarTeleconsultasMapa(String token, bool habilitadas) async {
    if (!habilitadas || _cargandoTeleconsultasMapa) return;
    _cargandoTeleconsultasMapa = true;
    try {
      final teleRes = await http.get(
        Uri.parse('$API_URL/teleconsultas/pendientes'),
        headers: {if (token.isNotEmpty) 'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 8));
      if (teleRes.statusCode != 200 || !mounted) return;
      final teleconsultas = (jsonDecode(teleRes.body) as List<dynamic>)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .map((item) => {...item, 'canal_atencion': 'teleconsulta'})
          .toList();
      final previousIds =
          _teleconsultasMapa.map((item) => item['id'].toString()).toSet();
      final nextIds =
          teleconsultas.map((item) => item['id'].toString()).toSet();
      await Future.wait(teleconsultas.map((teleconsulta) async {
        final id = teleconsulta['id']?.toString();
        if (id == null || id.isEmpty) return;
        teleconsulta.addAll(_teleconsultaDetalles[id] ?? const {});
        final lat = double.tryParse(teleconsulta['lat']?.toString() ?? '');
        final lng = double.tryParse(teleconsulta['lng']?.toString() ?? '');
        if (lat == null || lng == null || (lat == 0 && lng == 0)) {
          try {
            final detalleRes = await http.get(
              Uri.parse('$API_URL/consultas/$id'),
              headers: {if (token.isNotEmpty) 'Authorization': 'Bearer $token'},
            ).timeout(const Duration(seconds: 8));
            if (detalleRes.statusCode == 200) {
              final detalle =
                  Map<String, dynamic>.from(jsonDecode(detalleRes.body) as Map);
              _teleconsultaDetalles[id] = detalle;
              teleconsulta.addAll(detalle);
              teleconsulta['canal_atencion'] = 'teleconsulta';
            }
          } catch (_) {}
        }
        final detailLat =
            double.tryParse(teleconsulta['lat']?.toString() ?? '');
        final detailLng =
            double.tryParse(teleconsulta['lng']?.toString() ?? '');
        if (detailLat != null &&
            detailLng != null &&
            (detailLat != 0 || detailLng != 0) &&
            !_teleconsultaMarkers.containsKey(id)) {
          _teleconsultaMarkers[id] = await buildConsultationMapMarker(
            label: 'Paciente',
            photoUrl: teleconsulta['paciente_foto_perfil']?.toString(),
            teleconsulta: true,
          );
        }
      }));
      final consultasAnterioresPorId = {
        for (final consulta in _teleconsultasMapa)
          consulta['id'].toString(): consulta,
      };
      final ubicacionesCambiaron = teleconsultas.any((teleconsulta) {
        final anterior =
            consultasAnterioresPorId[teleconsulta['id'].toString()];
        return anterior == null ||
            _posicionTeleconsulta(anterior) !=
                _posicionTeleconsulta(teleconsulta);
      });
      final changed = previousIds.length != nextIds.length ||
          !previousIds.containsAll(nextIds) ||
          ubicacionesCambiaron;
      if (!mounted) return;
      setState(() {
        _teleconsultaDetalles.removeWhere((id, _) => !nextIds.contains(id));
        _teleconsultaMarkers.removeWhere((id, _) => !nextIds.contains(id));
        final selectedId = _teleconsultaSeleccionada?['id']?.toString();
        _teleconsultasMapa = teleconsultas;
        _teleconsultaSeleccionada = teleconsultas.isEmpty
            ? null
            : teleconsultas.firstWhere(
                (item) => item['id'].toString() == selectedId,
                orElse: () => teleconsultas.first,
              );
        if (_consultaDomicilioMapa == null) {
          _mostrandoConsultaMapa = teleconsultas.isNotEmpty;
        }
      });
      if (changed && teleconsultas.isEmpty) _restaurarMapaSinConsulta();
      if (_consultaDomicilioMapa == null &&
          teleconsultas.isNotEmpty &&
          changed) {
        _enfocarTeleconsultasEnMapa(teleconsultas);
      }
    } catch (_) {
      // La consulta de domicilio no debe esperar datos secundarios del mapa.
    } finally {
      _cargandoTeleconsultasMapa = false;
    }
  }

  void _actualizarOfertaEnMapa() {
    if (!mounted) return;
    final offer = consultationOffer.value;
    if (offer == null) {
      setState(() {});
      _cargarConsultaDomicilioMapa();
      final consulta = _consultaDomicilioMapa;
      if (consulta != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _enfocarConsultaEnMapa(consulta);
        });
      }
      return;
    }
    final lat = double.tryParse(offer['lat']?.toString() ?? '');
    final lng = double.tryParse(offer['lng']?.toString() ?? '');
    if (lat == null || lng == null || lat == 0 || lng == 0) return;
    setState(() {
      if (!_consultasDomicilioMapa
          .any((item) => item['id'].toString() == offer['id'].toString())) {
        _consultasDomicilioMapa = [..._consultasDomicilioMapa, offer];
      }
      _consultaDomicilioMapa = offer;
      _mostrandoConsultaMapa = true;
      _rutaConsulta = [];
      _consultaMarkerDocya = null;
    });
    widget.onConsultationFocusChanged?.call(true);
    _prepararMarcadorConsulta(consulta: offer);
    _cargarRutaConsulta();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _enfocarConsultaEnMapa(offer);
    });
  }

  Future<void> _enfocarConsultaEnMapa(Map<String, dynamic> consulta) async {
    if (!_mapReady) return;
    final lat = double.tryParse((consulta['lat'] ?? '').toString());
    final lng = double.tryParse((consulta['lng'] ?? '').toString());
    if (lat == null || lng == null) return;
    final destino =
        LatLng(_coordenadaAproximada(lat), _coordenadaAproximada(lng));
    final ubicacionMedico = _ubicacionActualMapa;
    if (ubicacionMedico == null) {
      await _mapController.animateCamera(
        CameraUpdate.newLatLngZoom(destino, 12.5),
      );
      return;
    }

    final delta = (ubicacionMedico.latitude - destino.latitude).abs() +
        (ubicacionMedico.longitude - destino.longitude).abs();
    if (delta < 0.0002) {
      await _mapController.animateCamera(
        CameraUpdate.newLatLngZoom(destino, 14.5),
      );
      return;
    }
    await _mapController.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(
            ubicacionMedico.latitude < destino.latitude
                ? ubicacionMedico.latitude
                : destino.latitude,
            ubicacionMedico.longitude < destino.longitude
                ? ubicacionMedico.longitude
                : destino.longitude,
          ),
          northeast: LatLng(
            ubicacionMedico.latitude > destino.latitude
                ? ubicacionMedico.latitude
                : destino.latitude,
            ubicacionMedico.longitude > destino.longitude
                ? ubicacionMedico.longitude
                : destino.longitude,
          ),
        ),
        consultationOffer.value != null ? 32 : 80,
      ),
    );
  }

  Future<void> _enfocarTeleconsultasEnMapa(
      List<Map<String, dynamic>> consultas) async {
    if (!_mapReady || _consultaDomicilioMapa != null) return;
    final puntos = consultas
        .map((consulta) {
          final lat = double.tryParse(consulta['lat']?.toString() ?? '');
          final lng = double.tryParse(consulta['lng']?.toString() ?? '');
          if (lat == null || lng == null || (lat == 0 && lng == 0)) return null;
          return LatLng((lat * 100).round() / 100, (lng * 100).round() / 100);
        })
        .whereType<LatLng>()
        .toList();
    if (puntos.isEmpty) return;
    if (puntos.length == 1 || puntos.every((p) => p == puntos.first)) {
      await _mapController.animateCamera(
        CameraUpdate.newLatLngZoom(puntos.first, 8.5),
      );
      return;
    }
    await _mapController.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(
            puntos.map((p) => p.latitude).reduce((a, b) => a < b ? a : b),
            puntos.map((p) => p.longitude).reduce((a, b) => a < b ? a : b),
          ),
          northeast: LatLng(
            puntos.map((p) => p.latitude).reduce((a, b) => a > b ? a : b),
            puntos.map((p) => p.longitude).reduce((a, b) => a > b ? a : b),
          ),
        ),
        70,
      ),
    );
  }

  bool _teleconsultaTieneCoordenadas(Map<String, dynamic> consulta) =>
      _posicionTeleconsulta(consulta) != null;

  LatLng? _posicionTeleconsulta(Map<String, dynamic> consulta) {
    final lat = double.tryParse(consulta['lat']?.toString() ?? '');
    final lng = double.tryParse(consulta['lng']?.toString() ?? '');
    if (lat == null || lng == null || (lat == 0 && lng == 0)) return null;
    return LatLng((lat * 100).round() / 100, (lng * 100).round() / 100);
  }

  // En Inicio se muestra una zona, no la puerta del paciente. La dirección
  // exacta permanece dentro del detalle de la consulta para el profesional.
  double _coordenadaAproximada(double valor) => (valor * 1000).round() / 1000;

  Future<void> _prepararMarcadorConsulta(
      {Map<String, dynamic>? consulta}) async {
    final anotherPatient = consulta?['family_member_id'] != null ||
        (consulta?['paciente_menor_nombre'] ?? '').toString().trim().isNotEmpty;
    final marker = await buildConsultationMapMarker(
      label: 'Paciente',
      photoUrl: anotherPatient
          ? null
          : (consulta?['paciente_foto_perfil'] ?? consulta?['foto_perfil'])
              ?.toString(),
    );
    if (consulta == null && _consultaDomicilioMapa != null) return;
    if (!mounted ||
        (consulta != null && consulta['id'] != _consultaDomicilioMapa?['id']))
      return;
    setState(() => _consultaMarkerDocya = marker);
  }

  Future<void> _cargarRutaConsulta() async {
    final consulta = _consultaDomicilioMapa;
    final origen = _ubicacionActualMapa;
    if (consulta == null || origen == null) return;
    final destino = LatLng(
      _coordenadaAproximada(double.parse(consulta['lat'].toString())),
      _coordenadaAproximada(double.parse(consulta['lng'].toString())),
    );
    final route = await ConsultationRouteService.fetch(origen, destino);
    if (!mounted || consulta['id'] != _consultaDomicilioMapa?['id']) return;
    setState(() => _rutaConsulta = route);
  }

  Future<void> _cargarFotoPerfilMapa() async {
    final prefs = await SharedPreferences.getInstance();
    var foto = prefs.getString('medico_foto_perfil')?.trim() ?? '';
    // Las sesiones iniciadas antes de este cambio no tenían la foto guardada.
    // La recuperamos una única vez y la dejamos en caché para las siguientes
    // aperturas; no se agrega polling ni consultas repetidas.
    if (foto.isEmpty) {
      try {
        final token = prefs.getString('auth_token_medico') ?? '';
        final response = await http.get(
          Uri.parse('$API_URL/medicos/${widget.userId}'),
          headers: {if (token.isNotEmpty) 'Authorization': 'Bearer $token'},
        ).timeout(const Duration(seconds: 8));
        if (response.statusCode == 200) {
          final profile = jsonDecode(response.body) as Map<String, dynamic>;
          foto = (profile['foto_perfil'] ?? '').toString().trim();
          if (foto.isNotEmpty) {
            await prefs.setString('medico_foto_perfil', foto);
          }
        }
      } catch (_) {
        // Si no hay red, se conserva el pin azul de respaldo.
      }
    }
    if (!mounted) return;
    await _prepararMarcadorMedico(foto);
  }

  Future<void> _prepararMarcadorMedico(String fotoUrl) async {
    final marker = await buildConsultationMapMarker(
        label: 'Médico', photoUrl: fotoUrl, doctor: true);
    if (mounted) setState(() => _medicoMarkerDocya = marker);
  }

  void _abrirConsultaMapa() {
    final consulta = _consultaDomicilioMapa;
    if (consulta == null) return;
    Navigator.of(context)
        .push(
      MaterialPageRoute(
        builder: (_) => TeleconsultaDetalleScreen(
          consulta: consulta,
          medicoId: int.tryParse(widget.userId) ?? 0,
        ),
      ),
    )
        .then((_) {
      if (mounted) _cargarConsultaDomicilioMapa();
    });
  }

  void _abrirTeleconsultaMapa(Map<String, dynamic> consulta) {
    Navigator.of(context)
        .push(MaterialPageRoute(
      builder: (_) => TeleconsultaDetalleScreen(
        consulta: consulta,
        medicoId: int.tryParse(widget.userId) ?? 0,
      ),
    ))
        .then((_) {
      if (mounted) _cargarConsultaDomicilioMapa();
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

      if (!mounted || ActiveConsultationService.instance.retomarDomicilio) return;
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

      if (mounted) {
        setState(() {
          _ubicacionActualMapa = LatLng(pos.latitude, pos.longitude);
        });
        final consulta = _consultaDomicilioMapa;
        if (consulta != null) {
          _enfocarConsultaEnMapa(consulta);
          _cargarRutaConsulta();
        }
      }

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
    final consulta = _consultaDomicilioMapa;
    if (consulta != null) {
      _enfocarConsultaEnMapa(consulta);
    } else if (_teleconsultasMapa.isNotEmpty) {
      _enfocarTeleconsultasEnMapa(_teleconsultasMapa);
    }
  }

  Widget _buildConsultaMapaCard(Map<String, dynamic> consulta) {
    final nombreMenor =
        (consulta['paciente_menor_nombre'] ?? '').toString().trim();
    final nombre = nombreMenor.isNotEmpty
        ? nombreMenor
        : (consulta['paciente_nombre'] ?? 'Nueva consulta').toString();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF102730).withOpacity(0.96),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF25D7C8).withOpacity(0.65)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          if (_consultasDomicilioMapa.length > 1)
            PopupMenuButton<String>(
              tooltip: 'Elegir consulta a domicilio',
              icon: const Icon(Icons.list_alt, color: Color(0xFF25D7C8)),
              onSelected: (id) {
                final selected = _consultasDomicilioMapa
                    .firstWhere((item) => item['id'].toString() == id);
                setState(() {
                  _consultaDomicilioMapa = selected;
                  _consultaMarkerDocya = null;
                  _rutaConsulta = [];
                });
                _prepararMarcadorConsulta(consulta: selected);
                _cargarRutaConsulta();
                _enfocarConsultaEnMapa(selected);
              },
              itemBuilder: (_) => _consultasDomicilioMapa.map((item) {
                final minor =
                    (item['paciente_menor_nombre'] ?? '').toString().trim();
                final name = minor.isNotEmpty
                    ? minor
                    : (item['paciente_nombre'] ?? 'Paciente').toString();
                return CheckedPopupMenuItem<String>(
                  value: item['id'].toString(),
                  checked: item['id'].toString() == consulta['id'].toString(),
                  child:
                      Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                );
              }).toList(),
            ),
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFF25D7C8).withOpacity(0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.home_rounded,
                color: Color(0xFF25D7C8), size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.manrope(
                    color: const Color(0xFF25D7C8),
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0,
                  ),
                ),
                Text(
                  _consultasDomicilioMapa.length > 1
                      ? '${_consultasDomicilioMapa.length} consultas a domicilio'
                      : 'Consulta a domicilio · ${_zonaConsulta(consulta)}',
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 5),
          TextButton(
            onPressed: _abrirConsultaMapa,
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF25D7C8),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            ),
            child: Text(
              'Ver consulta',
              style: GoogleFonts.manrope(fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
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

  Widget _buildTeleconsultaSecundaria(Map<String, dynamic> consulta) {
    final nombre = (consulta['paciente_nombre'] ?? 'Paciente').toString();
    return Container(
      margin: const EdgeInsets.only(top: 9),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF102730).withOpacity(0.96),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF4B9EFF).withOpacity(0.68)),
      ),
      child: Row(children: [
        const Icon(Icons.videocam_rounded, color: Color(0xFF4B9EFF), size: 22),
        const SizedBox(width: 10),
        Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
              Text(nombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.manrope(
                      color: Colors.white, fontWeight: FontWeight.w800)),
              Text('Teleconsulta · ${_zonaConsulta(consulta)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      const TextStyle(color: Color(0xFF9FCBFF), fontSize: 11)),
            ])),
        TextButton(
            onPressed: () => _abrirTeleconsultaMapa(consulta),
            style:
                TextButton.styleFrom(foregroundColor: const Color(0xFF72B2FF)),
            child: const Text('Ver consulta')),
      ]),
    );
  }

  // --------------------------------------------------------
  // UI
  // --------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final statsBottomSpacing = 26 + MediaQuery.of(context).padding.bottom;
    final consulta = _consultaDomicilioMapa;
    final consultaEnMapa = consulta != null;
    final teleconsultaEnMapa = _teleconsultasMapa.isNotEmpty;
    final hayConsultaEnMapa = consultaEnMapa || teleconsultaEnMapa;
    final destino = consulta == null
        ? null
        : LatLng(
            _coordenadaAproximada(double.parse(consulta['lat'].toString())),
            _coordenadaAproximada(double.parse(consulta['lng'].toString())),
          );

    return WillPopScope(
      onWillPop: () async => !disponible,
      child: Stack(
        children: [
          GoogleMap(
            onMapCreated: _onMapCreated,
            initialCameraPosition: const CameraPosition(
                target: LatLng(-34.6037, -58.3816), zoom: 12),
            myLocationEnabled: false,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
            padding: EdgeInsets.only(
                top: hayConsultaEnMapa ? 130 : 250,
                bottom: consultationOffer.value != null
                    ? MediaQuery.of(context).size.height * 0.50 + 20
                    : (hayConsultaEnMapa ? 220 : 200)),
            polylines: {
              if (destino != null && _ubicacionActualMapa != null)
                Polyline(
                  polylineId: const PolylineId('consulta_ruta'),
                  points: _rutaConsulta.isNotEmpty
                      ? _rutaConsulta
                      : [_ubicacionActualMapa!, destino],
                  color: const Color(0xFF25D7C8),
                  width: 4,
                  patterns: _rutaConsulta.isEmpty
                      ? [PatternItem.dash(18), PatternItem.gap(10)]
                      : [],
                ),
            },
            markers: {
              if (_ubicacionActualMapa != null)
                Marker(
                  markerId: const MarkerId('medico_actual'),
                  position: _ubicacionActualMapa!,
                  icon: _medicoMarkerDocya ??
                      BitmapDescriptor.defaultMarkerWithHue(
                        BitmapDescriptor.hueAzure,
                      ),
                  infoWindow: const InfoWindow(title: 'Tu ubicación'),
                  anchor: const Offset(0.5, 193 / 288),
                ),
              if (_consultaDomicilioMapa != null)
                Marker(
                  markerId: MarkerId(
                    'consulta_${_consultaDomicilioMapa!['id']}',
                  ),
                  position: LatLng(
                    _coordenadaAproximada(
                      double.parse(_consultaDomicilioMapa!['lat'].toString()),
                    ),
                    _coordenadaAproximada(
                      double.parse(_consultaDomicilioMapa!['lng'].toString()),
                    ),
                  ),
                  icon: _consultaMarkerDocya ??
                      BitmapDescriptor.defaultMarkerWithHue(
                        BitmapDescriptor.hueCyan,
                      ),
                  anchor: const Offset(0.5, 193 / 288),
                  infoWindow: const InfoWindow(
                    title: 'Consulta a domicilio',
                    snippet: 'Tocá para ver los detalles',
                  ),
                  onTap: () => setState(() => _mostrandoConsultaMapa = true),
                ),
              if (_consultaDomicilioMapa == null)
                for (final teleconsulta in _teleconsultasMapa)
                  if (_teleconsultaTieneCoordenadas(teleconsulta))
                    Marker(
                      markerId: MarkerId('tele_${teleconsulta['id']}'),
                      position: _posicionTeleconsulta(teleconsulta)!,
                      icon:
                          _teleconsultaMarkers[teleconsulta['id'].toString()] ??
                              BitmapDescriptor.defaultMarkerWithHue(
                                  BitmapDescriptor.hueAzure),
                      anchor: const Offset(0.5, 193 / 288),
                      infoWindow: InfoWindow(
                        title: (teleconsulta['paciente_nombre'] ?? 'Paciente')
                            .toString(),
                        snippet:
                            'Teleconsulta · ${_zonaConsulta(teleconsulta)}',
                      ),
                      onTap: () => setState(() {
                        _teleconsultaSeleccionada = teleconsulta;
                        _mostrandoConsultaMapa = true;
                      }),
                    ),
            },
          ),

          // Logo
          Positioned(
            top: 50,
            left: 0,
            right: 0,
            child: Center(
              child: Image.asset("assets/docyapro_definitivo.png", height: 58)
                  .animate()
                  .fadeIn(duration: 600.ms)
                  .slideY(begin: -0.3),
            ),
          ),

          if (disponible && !hayConsultaEnMapa)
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
          if (disponible &&
              _consultaDomicilioMapa == null &&
              _teleconsultasMapa.isEmpty)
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
          if (!hayConsultaEnMapa)
            Positioned(
              top: 124,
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
                  if (_prioridad case final estado?)
                    PrioridadTeleconsultasCard(estado: estado),
                  if (_consultaDomicilioMapa == null &&
                      _teleconsultasMapa.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    for (final teleconsulta in _teleconsultasMapa.take(3))
                      _buildTeleconsultaSecundaria(teleconsulta),
                    if (_teleconsultasMapa.length > 3)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                            '${_teleconsultasMapa.length} teleconsultas disponibles',
                            style: const TextStyle(
                                color: Color(0xFF72B2FF), fontSize: 12)),
                      ),
                  ],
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
          if (_mostrandoConsultaMapa && _consultaDomicilioMapa != null)
            Positioned(
              bottom: MediaQuery.of(context).padding.bottom + 100,
              left: 20,
              right: 20,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                _buildConsultaMapaCard(_consultaDomicilioMapa!),
                if (_teleconsultasMapa.isNotEmpty)
                  _buildTeleconsultaSecundaria(_teleconsultasMapa.first),
                if (_teleconsultasMapa.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(
                        '+ ${_teleconsultasMapa.length - 1} teleconsultas disponibles',
                        style: const TextStyle(
                            color: Color(0xFF9FCBFF), fontSize: 11)),
                  ),
              ]),
            ),
          if (_mostrandoConsultaMapa &&
              _consultaDomicilioMapa == null &&
              _teleconsultaSeleccionada != null)
            Positioned(
              bottom: MediaQuery.of(context).padding.bottom + 100,
              left: 20,
              right: 20,
              child: _buildTeleconsultaSecundaria(_teleconsultaSeleccionada!),
            ),
          if (!hayConsultaEnMapa)
            Positioned(
              bottom: statsBottomSpacing,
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
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => abrirMisGanancias(context, widget.userId),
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
      ),
    );
  }
}
