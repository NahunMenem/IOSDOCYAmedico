import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../globals.dart';
import 'ubicacion_medico_manager.dart';

/// Fases posibles de la consulta activa de un profesional, en el orden en
/// que las va viviendo.
class ConsultaFase {
  static const profesionalEnCamino = 'profesional_en_camino';
  static const salaLista = 'sala_lista';
  static const enCurso = 'en_curso';
}

class ActiveConsultationInfo {
  final int consultaId;
  final String fase;
  final String estado;
  final String tipo; // medico | enfermero
  final String canalAtencion; // domicilio | teleconsulta
  final String motivo;
  final String direccion;
  final double lat;
  final double lng;
  final String pacienteUuid;
  final String pacienteNombre;
  final String? pacienteFotoPerfil;
  final String solicitanteNombre;
  final int? pacienteEdad;
  final String pacienteTelefono;
  final String categoriaConsulta;
  final String pacienteMenorNombre;
  final String pacienteMenorDni;
  final String pacienteMenorFechaNacimiento;
  final String pacienteMenorSexo;
  final String responsableVinculo;
  final String? videoUrl;
  final DateTime? expiresAt;
  final bool medicoConectado;
  final bool pacienteConectado;

  const ActiveConsultationInfo({
    required this.consultaId,
    required this.fase,
    required this.estado,
    required this.tipo,
    required this.canalAtencion,
    required this.motivo,
    required this.direccion,
    required this.lat,
    required this.lng,
    required this.pacienteUuid,
    required this.pacienteNombre,
    this.pacienteFotoPerfil,
    this.solicitanteNombre = '',
    this.pacienteEdad,
    required this.pacienteTelefono,
    required this.categoriaConsulta,
    required this.pacienteMenorNombre,
    required this.pacienteMenorDni,
    required this.pacienteMenorFechaNacimiento,
    required this.pacienteMenorSexo,
    required this.responsableVinculo,
    this.videoUrl,
    this.expiresAt,
    this.medicoConectado = false,
    this.pacienteConectado = false,
  });

  bool get esTeleconsulta => canalAtencion == 'teleconsulta';

  factory ActiveConsultationInfo.fromJson(Map<String, dynamic> json) {
    return ActiveConsultationInfo(
      consultaId: int.tryParse(json['consulta_id']?.toString() ?? '') ?? 0,
      fase: (json['fase'] ?? '').toString(),
      estado: (json['estado'] ?? '').toString(),
      tipo: (json['tipo'] ?? 'medico').toString(),
      canalAtencion: (json['canal_atencion'] ?? 'domicilio').toString(),
      motivo: (json['motivo'] ?? '').toString(),
      direccion: (json['direccion'] ?? '').toString(),
      lat: (json['lat'] as num?)?.toDouble() ?? 0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0,
      pacienteUuid: (json['paciente_uuid'] ?? '').toString(),
      pacienteNombre: (json['paciente_nombre'] ?? 'Paciente').toString(),
      pacienteFotoPerfil:
          (json['paciente_foto_perfil'] ?? '').toString().trim().isEmpty
              ? null
              : json['paciente_foto_perfil'].toString(),
      solicitanteNombre: (json['solicitante_nombre'] ?? '').toString(),
      pacienteEdad: int.tryParse(json['paciente_edad']?.toString() ?? ''),
      pacienteTelefono: (json['paciente_telefono'] ?? '').toString(),
      categoriaConsulta: (json['categoria_consulta'] ?? 'adultos').toString(),
      pacienteMenorNombre: (json['paciente_menor_nombre'] ?? '').toString(),
      pacienteMenorDni: (json['paciente_menor_dni'] ?? '').toString(),
      pacienteMenorFechaNacimiento:
          (json['paciente_menor_fecha_nacimiento'] ?? '').toString(),
      pacienteMenorSexo: (json['paciente_menor_sexo'] ?? '').toString(),
      responsableVinculo: (json['responsable_vinculo'] ?? '').toString(),
      videoUrl: (json['video_url'] ?? '').toString().isEmpty
          ? null
          : json['video_url'].toString(),
      expiresAt: DateTime.tryParse((json['expires_at'] ?? '').toString()),
      medicoConectado: json['medico_conectado'] == true,
      pacienteConectado: json['paciente_conectado'] == true,
    );
  }
}

/// Fuente unica de verdad, global a toda la app Pro, sobre si el
/// profesional tiene una consulta asignada/en curso para retomar (domicilio
/// o teleconsulta). Se refresca desde varios puntos de entrada (arranque de
/// la app, resumed desde background, login, apertura del Home) y notifica a
/// quien la este escuchando (tarjeta del Home, barra global, pantalla de
/// consultas) via [ChangeNotifier].
///
/// A diferencia del lado paciente, acá no hay pagos que recuperar: el
/// profesional solo necesita saber "¿tengo algo asignado ahora mismo?" —
/// por eso no hace falta un PendingPaymentRecoveryService equivalente.
class ActiveConsultationService extends ChangeNotifier {
  ActiveConsultationService._internal() : _get = http.get;
  @visibleForTesting
  ActiveConsultationService.forTesting(this._get);

  final Future<http.Response> Function(Uri) _get;
  static final ActiveConsultationService instance =
      ActiveConsultationService._internal();

  ActiveConsultationInfo? _current;
  ActiveConsultationInfo? get current => _current;
  bool get tieneConsultaActiva => _current != null;
  int _pantallasConsultaAbiertas = 0;
  bool get ocultarBarGlobal => _pantallasConsultaAbiertas > 0;

  int _revision = 0;
  final Set<int> _consultasTerminadas = {};
  Future<void>? _refreshFuture;
  Timer? _pollTimer;
  String? _medicoId;
  bool _reservandoAceptacion = false;
  bool _retomarDomicilio = false;
  bool get retomarDomicilio => _retomarDomicilio;
  int? _domicilioSuspendido;
  UbicacionMedicoManager? _ubicacionRetenida;

  bool retenerUbicacionDomicilio(UbicacionMedicoManager manager) {
    if (manager.consultaId != _domicilioSuspendido) return false;
    manager.onPosition = null;
    _ubicacionRetenida = manager;
    return true;
  }

  UbicacionMedicoManager? tomarUbicacionDomicilio(int consultaId) {
    final manager = _ubicacionRetenida;
    if (manager?.consultaId != consultaId) return null;
    _ubicacionRetenida = null;
    _domicilioSuspendido = null;
    return manager;
  }

  void _limpiarUbicacionRetenida() {
    _ubicacionRetenida?.stop();
    _ubicacionRetenida = null;
    _domicilioSuspendido = null;
  }

  static const _domicilioParaRetomar = 'domicilio_para_retomar_pro';

  Future<void> guardarDomicilioParaRetomar(
      String medicoId, int consultaId) async {
    _domicilioSuspendido = consultaId;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_domicilioParaRetomar, '$medicoId:$consultaId');
  }

  /// Verifica en el servidor que el profesional no tenga otra consulta activa
  /// y reserva el flujo de aceptación para evitar dobles toques simultáneos.
  /// Si el estado no se puede comprobar, falla cerrado para no aceptar a ciegas.
  Future<bool> reservarAceptacion(String medicoId,
      {bool esTeleconsulta = false}) async {
    if (_reservandoAceptacion || medicoId.isEmpty) return false;
    _reservandoAceptacion = true;
    final revision = _revision;
    try {
      final res = await _get(Uri.parse(
              '$API_URL/medicos/$medicoId/consulta_en_curso?concurrencia_pro=true'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200 || revision != _revision) {
        _reservandoAceptacion = false;
        return false;
      }
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (data['activa'] == true) {
        _current = ActiveConsultationInfo.fromJson(data);
        _medicoId = medicoId;
        _asegurarPolling();
        notifyListeners();
        if (esTeleconsulta &&
            data['admite_teleconsulta_en_camino'] == true &&
            _current?.estado == 'en_camino' &&
            _current?.esTeleconsulta == false) {
          return true;
        }
        _reservandoAceptacion = false;
        return false;
      }

      _current = null;
      _medicoId = medicoId;
      _detenerPolling();
      notifyListeners();
      return true;
    } catch (_) {
      _reservandoAceptacion = false;
      return false;
    }
  }

  void liberarReservaAceptacion() {
    _reservandoAceptacion = false;
  }

  Future<void> refrescar(String medicoId) async {
    if (medicoId.isEmpty) return;
    final refreshEnCurso = _refreshFuture;
    if (refreshEnCurso != null) return refreshEnCurso;

    final refresh = _refrescarInterno(medicoId);
    _refreshFuture = refresh;
    try {
      await refresh;
    } finally {
      if (identical(_refreshFuture, refresh)) _refreshFuture = null;
    }
  }

  Future<void> _refrescarInterno(String medicoId) async {
    _medicoId = medicoId;
    final revision = _revision;
    try {
      final res = await _get(
        Uri.parse(
            '$API_URL/medicos/$medicoId/consulta_en_curso?concurrencia_pro=true'),
      );
      if (res.statusCode != 200 || revision != _revision) return;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final prefs = await SharedPreferences.getInstance();
      if (revision != _revision || _medicoId != medicoId) return;
      final pendiente = prefs.getString(_domicilioParaRetomar);
      _retomarDomicilio = data['activa'] == true &&
          data['canal_atencion'] == 'domicilio' &&
          (data['retomar_domicilio'] == true ||
              pendiente == "$medicoId:${data['consulta_id']}") &&
          data['estado'] == 'en_camino';
      if (_ubicacionRetenida != null &&
          (data['activa'] != true ||
              (data['canal_atencion'] == 'domicilio' && !_retomarDomicilio))) {
        _limpiarUbicacionRetenida();
      }
      if (pendiente?.startsWith('$medicoId:') == true &&
          !_retomarDomicilio &&
          (data['activa'] != true || data['canal_atencion'] == 'domicilio')) {
        await prefs.remove(_domicilioParaRetomar);
        if (revision != _revision || _medicoId != medicoId) return;
      }

      if (data['activa'] == true &&
          !_consultasTerminadas
              .contains(int.tryParse(data['consulta_id']?.toString() ?? ''))) {
        _current = ActiveConsultationInfo.fromJson(data);
        _asegurarPolling();
      } else {
        _current = null;
        _detenerPolling();
      }
      notifyListeners();
    } catch (_) {
      // Sin red: mantenemos el ultimo estado conocido, no lo borramos.
    }
  }

  void _asegurarPolling() {
    _pollTimer ??= Timer.periodic(const Duration(seconds: 20), (_) {
      final id = _medicoId;
      if (id != null) refrescar(id);
    });
  }

  void _detenerPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  /// Se llama cuando la consulta termina/se cancela desde su propia
  /// pantalla, para que la barra/tarjeta global desaparezcan al instante.
  void limpiar({int? consultaId}) {
    _revision++;
    _refreshFuture = null;
    if (consultaId != null) _consultasTerminadas.add(consultaId);
    if (consultaId == null || consultaId == _domicilioSuspendido) {
      _limpiarUbicacionRetenida();
    }
    if (consultaId != null &&
        _current != null &&
        _current!.consultaId != consultaId) {
      return;
    }
    _current = null;
    _retomarDomicilio = false;
    _detenerPolling();
    notifyListeners();
  }

  /// La barra sirve para volver a una consulta desde otras secciones, pero no
  /// debe mostrarse dentro de la propia consulta porque tapa sus acciones
  /// (Herramientas y Finalizar). El contador tolera rutas superpuestas sin
  /// volver a mostrarla antes de tiempo.
  void entrarEnPantallaConsulta() {
    _pantallasConsultaAbiertas++;
    notifyListeners();
  }

  void salirDePantallaConsulta() {
    if (_pantallasConsultaAbiertas == 0) return;
    _pantallasConsultaAbiertas--;
    notifyListeners();
  }

  @override
  void dispose() {
    _limpiarUbicacionRetenida();
    _detenerPolling();
    super.dispose();
  }
}
