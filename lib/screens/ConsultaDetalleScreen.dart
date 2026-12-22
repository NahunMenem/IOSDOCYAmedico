import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../globals.dart';
import '../widgets/documento_emitido_aviso.dart';
import '../widgets/patient_avatar.dart';
import '../widgets/pro_ui.dart';
import 'certificado_screen.dart';
import 'historia_clinica_screen.dart';
import 'orden_desde_consulta_screen.dart';
import 'receta_screen.dart';
import 'whatsapp_institucional_screen.dart';

class ConsultaDetalleScreen extends StatefulWidget {
  final Map<String, dynamic> consulta;
  final int medicoId;

  const ConsultaDetalleScreen({
    super.key,
    required this.consulta,
    required this.medicoId,
  });

  @override
  State<ConsultaDetalleScreen> createState() => _ConsultaDetalleScreenState();
}

class _ConsultaDetalleScreenState extends State<ConsultaDetalleScreen> {
  List<Map<String, dynamic>> _documentos = [];
  Map<String, dynamic> _estadosWhatsApp = {};
  Map<String, dynamic>? _historiaClinica;
  bool _loading = false;
  Future<bool>? _whatsappDisponible;
  Future<(String, String)?>? _documentoPaciente;

  Color _colorEstado(String estado) {
    switch (estado) {
      case 'finalizada':
        return const Color(0xFF22C55E);
      case 'rechazada':
        return const Color(0xFFEF4444);
      case 'en_camino':
        return const Color(0xFFF97316);
      case 'en_domicilio':
        return const Color(0xFF3B82F6);
      case 'aceptada':
        return const Color(0xFF14B8A6);
      default:
        return Colors.grey.shade600;
    }
  }

  @override
  void initState() {
    super.initState();
    _verificarArchivos();
    final consulta = widget.consulta;
    final consultaId = int.tryParse(consulta['id'].toString());
    if (consultaId != null) {
      _documentoPaciente = _cargarDocumentoPaciente(consultaId);
    }
    if (consultaId != null && consulta['canal_atencion'] == 'teleconsulta') {
      _whatsappDisponible = whatsappInstitucionalDisponible(consultaId);
    }
  }

  Future<(String, String)?> _cargarDocumentoPaciente(int consultaId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = (prefs.getString('auth_token_medico') ?? '').trim();
      if (token.isEmpty) return null;
      final url = Uri.parse(
        '$API_URL/clinical-records/consultas/$consultaId/identidad-paciente',
      ).replace(queryParameters: {'medico_id': widget.medicoId.toString()});
      final res = await http.get(
        url,
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final numero = (data['numero'] ?? '').toString().trim();
      if (numero.isEmpty) return null;
      final etiqueta = switch (data['tipo']) {
        'dni' => 'DNI',
        'pasaporte' => 'Pasaporte',
        _ => 'Documento',
      };
      return (etiqueta, numero);
    } catch (_) {
      return null;
    }
  }

  Future<void> _verificarArchivos() async {
    setState(() => _loading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = (prefs.getString('auth_token_medico') ?? '').trim();
      if (token.isEmpty) throw Exception('Sesión médica vencida');
      final headers = {'Authorization': 'Bearer $token'};
      final consultaId = int.tryParse((widget.consulta['id'] ?? '').toString());
      final pacienteUuid = (widget.consulta['paciente_uuid'] ?? '').toString();
      final estadosFuture = _cargarEstadosWhatsApp(consultaId, headers);
      final futures = <Future<http.Response>>[
        http.get(
          Uri.parse(
            '$API_URL/clinical-records/consultas/$consultaId/latest-note?medico_id=${widget.medicoId}',
          ),
          headers: headers,
        ),
      ];

      if (pacienteUuid.isNotEmpty && pacienteUuid != 'null') {
        futures.add(
          http.get(
            Uri.parse('$API_URL/pacientes/$pacienteUuid/archivos'),
            headers: headers,
          ),
        );
      }

      final responses = await Future.wait(futures);
      final estados = await estadosFuture;
      final notaRes = responses.first;
      final archivosRes = responses.length > 1 ? responses[1] : null;

      Map<String, dynamic>? historia;
      if (notaRes.statusCode == 200) {
        final data = jsonDecode(notaRes.body);
        final nota = data is Map ? data['nota'] : null;
        final contenido = nota is Map ? nota['contenido'] : null;
        if (contenido != null) {
          dynamic parsed = contenido;
          if (contenido is String) {
            try {
              parsed = jsonDecode(contenido);
            } catch (_) {
              parsed = {'observacion': contenido};
            }
          }
          if (parsed is Map) {
            historia =
                parsed.map((key, value) => MapEntry(key.toString(), value));
          }
        }
      }

      final documentos = <Map<String, dynamic>>[];
      if (archivosRes?.statusCode == 200) {
        final data = jsonDecode(archivosRes!.body);
        if (data is List) {
          for (final a in data) {
            if (a is! Map) continue;
            final item = a.map((key, value) => MapEntry(key.toString(), value));
            final docConsultaId =
                int.tryParse((item['consulta_id'] ?? '').toString());
            if (consultaId != null && docConsultaId == consultaId) {
              documentos.add(item);
            }
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _historiaClinica = historia;
        _documentos = documentos;
        _estadosWhatsApp = estados;
      });
    } catch (e) {
      debugPrint('Error verificando archivos: $e');
    }
    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<Map<String, dynamic>> _cargarEstadosWhatsApp(
    int? consultaId,
    Map<String, String> headers,
  ) async {
    if (consultaId == null) return {};
    try {
      final url = Uri.parse(
        '$API_URL/clinical-records/consultas/$consultaId/estados-whatsapp-documentos',
      ).replace(queryParameters: {'medico_id': widget.medicoId.toString()});
      final res = await http.get(url, headers: headers)
          .timeout(const Duration(seconds: 3));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return {};
  }

  Future<void> _abrirEnlace(String url) async {
    final absoluteUrl = url.startsWith('http') ? url : '$API_URL$url';
    final uri = Uri.parse(absoluteUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir el enlace')),
      );
    }
  }

  Future<void> _abrirHerramienta(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    if (mounted) await _verificarArchivos();
  }

  bool get _esPediatrica =>
      (widget.consulta['categoria_consulta'] ?? '').toString() == 'pediatria';

  bool get _esOtraPersona =>
      widget.consulta['family_member_id'] != null ||
      (widget.consulta['paciente_menor_nombre'] ?? '')
          .toString()
          .trim()
          .isNotEmpty;

  String get _pacienteAtendido {
    final menor =
        (widget.consulta['paciente_menor_nombre'] ?? '').toString().trim();
    if (_esOtraPersona && menor.isNotEmpty) return menor;
    return (widget.consulta['paciente_nombre'] ?? 'Paciente').toString();
  }

  String get _detallePacienteAtendido {
    if (!_esOtraPersona) return '';
    return [
      (widget.consulta['paciente_menor_dni'] ?? '').toString().trim(),
      (widget.consulta['paciente_menor_fecha_nacimiento'] ?? '')
          .toString()
          .trim(),
    ].where((value) => value.isNotEmpty).join(' · ');
  }

  String? get _fotoPacienteAtendido {
    // En consultas para otra persona paciente_uuid corresponde al solicitante.
    // Evitamos mostrar una foto de otra persona hasta que el familiar tenga
    // una foto propia asociada en la API.
    if (_esOtraPersona) return null;
    final value = widget.consulta['paciente_foto_perfil']?.toString().trim();
    return value == null || value.isEmpty ? null : value;
  }

  bool _puedeDocumentar(String estado) => !{
        'rechazada',
        'cancelada_paciente',
        'cancelada_sin_medico',
        'expirada',
        'buscando_medico',
      }.contains(estado);

  @override
  Widget build(BuildContext context) {
    final c = widget.consulta;
    final estado = (c['estado'] ?? 'desconocido').toString();
    final color = _colorEstado(estado);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          'Detalle de Consulta',
          style: GoogleFonts.manrope(
            color: ProPalette.textMain,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: ProBackground(
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(color: ProPalette.primary),
              )
            : ListView(
                padding: const EdgeInsets.only(
                  top: kToolbarHeight + 30,
                  left: 20,
                  right: 20,
                  bottom: 40,
                ),
                children: [
                  _heroCard(c, estado, color)
                      .animate()
                      .fadeIn(duration: 380.ms)
                      .slideY(begin: 0.18),
                  const SizedBox(height: 18),
                  if (_whatsappDisponible != null)
                    FutureBuilder<bool>(
                      future: _whatsappDisponible,
                      builder: (context, snapshot) {
                        if (snapshot.data != true) return const SizedBox.shrink();
                        final consultaId = int.parse(c['id'].toString());
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 18),
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  settings: RouteSettings(
                                    name: '/whatsapp-institucional/$consultaId',
                                  ),
                                  builder: (_) => WhatsappInstitucionalScreen(
                                    consultaId: consultaId,
                                  ),
                                ),
                              );
                              if (!mounted) return;
                              setState(() {
                                _whatsappDisponible =
                                    whatsappInstitucionalDisponible(consultaId);
                              });
                            },
                            icon: const Icon(Icons.chat_outlined),
                            label: const Text('Contactar por WhatsApp de DocYa'),
                          ),
                        );
                      },
                    ),
                  _sectionCard(
                    title: 'Motivo de consulta',
                    child: Column(
                      children: [
                        _infoCard(
                          icon: PhosphorIconsRegular.heartbeat,
                          titulo: 'Consulta',
                          contenido: (c['motivo'] ?? 'Sin motivo especificado')
                              .toString(),
                        ),
                        _infoCard(
                          icon: PhosphorIconsRegular.user,
                          titulo: 'Paciente',
                          contenido: _esOtraPersona
                              ? '$_pacienteAtendido${_detallePacienteAtendido.isEmpty ? '' : '\n$_detallePacienteAtendido'}\nSolicitado por: ${(c['solicitante_nombre'] ?? c['paciente_nombre'] ?? 'No informado')}${(c['responsable_vinculo'] ?? '').toString().trim().isEmpty ? '' : ' · ${c['responsable_vinculo']}'}'
                              : (c['paciente_nombre'] ?? 'Desconocido')
                                  .toString(),
                        ),
                        if (_documentoPaciente != null)
                          FutureBuilder<(String, String)?>(
                            future: _documentoPaciente,
                            builder: (context, snapshot) {
                              final documento = snapshot.data;
                              if (documento == null) {
                                return const SizedBox.shrink();
                              }
                              return _infoCard(
                                icon: PhosphorIconsRegular.identificationCard,
                                titulo: documento.$1,
                                contenido: documento.$2,
                              );
                            },
                          ),
                        if ((c['direccion'] ?? '').toString().trim().isNotEmpty)
                          _infoCard(
                            icon: PhosphorIconsRegular.mapPin,
                            titulo: 'Dirección de atención',
                            contenido: c['direccion'].toString(),
                            last: true,
                          ),
                      ],
                    ),
                  ).animate().fadeIn(duration: 470.ms).slideY(begin: 0.12),
                  if (_puedeDocumentar(estado)) ...[
                    const SizedBox(height: 18),
                    _accionesClinicasCard(c)
                        .animate()
                        .fadeIn(duration: 490.ms)
                        .slideY(begin: 0.11),
                  ],
                  const SizedBox(height: 18),
                  if (_historiaClinica != null) ...[
                    _sectionCard(
                      title: 'Ficha clínica',
                      child: _historiaClinicaCard(_historiaClinica!),
                    ).animate().fadeIn(duration: 500.ms).slideY(begin: 0.10),
                    const SizedBox(height: 18),
                  ],
                  if (_documentos.isNotEmpty)
                    _sectionCard(
                      title: 'Documentación emitida',
                      child: Column(
                        children: [
                          for (int i = 0; i < _documentos.length; i++) ...[
                            _documentoEmitido(_documentos[i]),
                            if (i < _documentos.length - 1)
                              const SizedBox(height: 15),
                          ],
                        ],
                      ),
                    ).animate().fadeIn(duration: 520.ms).slideY(begin: 0.10)
                  else if (estado == 'finalizada')
                    const ProEmptyState(
                      icon: Icons.description_outlined,
                      title: 'Sin documentos generados',
                      subtitle:
                          'Esta consulta todavia no tiene receta ni certificado disponibles.',
                    ).animate().fadeIn(duration: 520.ms).slideY(begin: 0.10),
                ],
              ),
      ),
    );
  }

  Widget _documentoEmitido(Map<String, dynamic> documento) {
    final tipo = (documento['tipo'] ?? 'Documento médico').toString();
    final url = (documento['url'] ?? '').toString();
    final fecha = (documento['creado_en'] ?? documento['fecha_emision'] ?? '')
        .toString()
        .trim();
    final color = _documentoColor(documento);
    final ruta = RegExp(r'/recetario/(recetas|certificados|ordenes)/(\d+)')
        .firstMatch(Uri.tryParse(url)?.path ?? '');
    final tipoEstado = switch (ruta?.group(1)) {
      'recetas' => 'receta',
      'certificados' => 'certificado',
      'ordenes' => 'orden',
      _ => null,
    };
    final clave = '$tipoEstado/${ruta?.group(2)}';
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: color.withValues(alpha: .14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(_documentoIcono(documento), color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tipo,
                  style: GoogleFonts.manrope(
                      color: ProPalette.textMain, fontWeight: FontWeight.w800)),
              if (fecha.isNotEmpty)
                Text('Emitido $fecha',
                    style: GoogleFonts.manrope(
                        color: ProPalette.textMuted, fontSize: 11.5)),
              if (_estadosWhatsApp.containsKey(clave))
                Text(estadoWhatsAppDocumento(_estadosWhatsApp[clave] as String?),
                    style: GoogleFonts.manrope(
                        color: ProPalette.textMuted, fontSize: 11.5)),
            ],
          ),
        ),
        TextButton(
            onPressed: url.isEmpty ? null : () => _abrirEnlace(url),
            child: const Text('Ver')),
        IconButton(
          tooltip: 'Compartir',
          onPressed: url.isEmpty ? null : () => Share.share(url),
          icon: const Icon(PhosphorIconsRegular.shareNetwork),
        ),
      ],
    );
  }

  Widget _accionesClinicasCard(Map<String, dynamic> consulta) {
    final consultaId = int.parse(consulta['id'].toString());
    final pacienteUuid = (consulta['paciente_uuid'] ?? '').toString();
    final responsable = (consulta['paciente_nombre'] ?? '').toString();
    final vinculo = (consulta['responsable_vinculo'] ?? '').toString();

    return _sectionCard(
      title: 'Continuar documentación clínica',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Podés completar la atención aunque la llamada o la visita ya hayan terminado.',
            style: GoogleFonts.manrope(
              color: ProPalette.textMuted,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          _botonAccion(
            icon: PhosphorIconsRegular.notebook,
            label: _historiaClinica == null
                ? 'Cargar historia clínica'
                : 'Agregar evolución clínica',
            color: const Color(0xFF0F766E),
            onTap: () => _abrirHerramienta(
              HistoriaClinicaScreen(
                consultaId: consultaId,
                medicoId: widget.medicoId,
                pacienteUuid: pacienteUuid,
                pacienteNombreAtendido: _pacienteAtendido,
                pacienteDetalleAtendido: _detallePacienteAtendido,
                responsableNombre: responsable,
                responsableVinculo: vinculo,
                esPediatrica: _esPediatrica,
              ),
            ),
          ),
          const SizedBox(height: 12),
          _botonAccion(
            icon: PhosphorIconsRegular.prescription,
            label: 'Emitir receta',
            color: const Color(0xFF14B8A6),
            onTap: () => _abrirHerramienta(
              RecetaScreen(
                consultaId: consultaId,
                medicoId: widget.medicoId,
                pacienteUuid: pacienteUuid,
                pacienteNombre: _pacienteAtendido,
                pacienteDetalle: _detallePacienteAtendido,
              ),
            ),
          ),
          const SizedBox(height: 12),
          _botonAccion(
            icon: PhosphorIconsRegular.fileText,
            label: 'Emitir certificado',
            color: const Color(0xFF2563EB),
            onTap: () => _abrirHerramienta(
              CertificadoScreen(
                consultaId: consultaId,
                medicoId: widget.medicoId,
                pacienteUuid: pacienteUuid,
                pacienteNombre: _pacienteAtendido,
                pacienteDetalle: _detallePacienteAtendido,
              ),
            ),
          ),
          const SizedBox(height: 12),
          _botonAccion(
            icon: PhosphorIconsRegular.clipboardText,
            label: 'Emitir orden médica',
            color: const Color(0xFF7C3AED),
            onTap: () => _abrirHerramienta(
              OrdenDesdeConsultaScreen(
                pacienteUuid: pacienteUuid,
                consultaId: consultaId,
                pacienteNombre: _esOtraPersona ? _pacienteAtendido : null,
                pacienteDni: _esOtraPersona
                    ? (widget.consulta['paciente_menor_dni'] ?? '').toString()
                    : null,
                pacienteFechaNacimiento: _esOtraPersona
                    ? (widget.consulta['paciente_menor_fecha_nacimiento'] ?? '')
                        .toString()
                    : null,
                pacienteSexo: _esOtraPersona
                    ? (widget.consulta['paciente_menor_sexo'] ?? '').toString()
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _documentoIcono(Map<String, dynamic> documento) {
    final tipo = (documento['tipo'] ?? '').toString().toLowerCase();
    if (tipo.contains('certificado')) return PhosphorIconsRegular.fileText;
    if (tipo.contains('orden')) return PhosphorIconsRegular.clipboardText;
    return PhosphorIconsRegular.prescription;
  }

  Color _documentoColor(Map<String, dynamic> documento) {
    final tipo = (documento['tipo'] ?? '').toString().toLowerCase();
    if (tipo.contains('certificado')) return Colors.blueAccent;
    if (tipo.contains('orden')) return const Color(0xFF7C3AED);
    return const Color(0xFF14B8A6);
  }

  Widget _heroCard(Map<String, dynamic> c, String estado, Color color) {
    return ProGlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PatientAvatar(
                imageUrl: _fotoPacienteAtendido,
                name: _pacienteAtendido,
                size: 64,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ProEyebrow(
                      text: (c['canal_atencion'] ?? '').toString() ==
                              'teleconsulta'
                          ? 'Teleconsulta DocYa'
                          : 'Atención a domicilio',
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _pacienteAtendido,
                      style: GoogleFonts.manrope(
                        color: ProPalette.textMain,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Consulta #${c["id"] ?? "-"}',
                      style: GoogleFonts.manrope(
                        color: ProPalette.textMuted,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              _statusPill(estado, color),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            (c['motivo'] ?? 'Sin motivo especificado').toString(),
            style: GoogleFonts.manrope(
              color: ProPalette.textMuted,
              fontSize: 14,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionCard({required String title, required Widget child}) {
    return ProGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.manrope(
              color: ProPalette.textMain,
              fontWeight: FontWeight.w800,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _infoCard({
    required IconData icon,
    required String titulo,
    required String contenido,
    bool last = false,
  }) {
    return Container(
      margin: EdgeInsets.only(bottom: last ? 0 : 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: ProPalette.secondary.withOpacity(0.13),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: ProPalette.accent, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: GoogleFonts.manrope(
                    color: ProPalette.textMuted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  contenido,
                  style: GoogleFonts.manrope(
                    color: ProPalette.textMain,
                    fontWeight: FontWeight.bold,
                    fontSize: 15.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _historiaClinicaCard(Map<String, dynamic> historia) {
    final signos = historia['signos_vitales'];
    final diagnostico = (historia['diagnostico'] ?? '').toString().trim();
    final motivo = (historia['motivo'] ?? '').toString().trim();
    final evaluaciones = <MapEntry<String, String>>[
      MapEntry('Respiratorio', (historia['respiratorio'] ?? '').toString()),
      MapEntry('Cardiovascular', (historia['cardio'] ?? '').toString()),
      MapEntry('Abdomen', (historia['abdomen'] ?? '').toString()),
      MapEntry('SNC', (historia['snc'] ?? '').toString()),
      MapEntry('Observaciones', (historia['observacion'] ?? '').toString()),
    ].where((item) => item.value.trim().isNotEmpty).toList();
    final vitales = signos is Map
        ? <MapEntry<String, String>>[
            MapEntry('TA', (signos['ta'] ?? '').toString()),
            MapEntry('FC', (signos['fc'] ?? '').toString()),
            MapEntry('Sat O₂', (signos['sat'] ?? '').toString()),
            MapEntry('Temp.', (signos['temp'] ?? '').toString()),
          ].where((item) => item.value.trim().isNotEmpty).toList()
        : <MapEntry<String, String>>[];

    if (motivo.isEmpty &&
        diagnostico.isEmpty &&
        evaluaciones.isEmpty &&
        vitales.isEmpty) {
      return const ProEmptyState(
        icon: Icons.note_alt_outlined,
        title: 'Sin detalle para mostrar',
        subtitle: 'La historia clinica existe, pero no tiene campos cargados.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (motivo.isNotEmpty) _clinicalSection('Motivo de consulta', motivo),
        if (diagnostico.isNotEmpty) ...[
          if (motivo.isNotEmpty) const Divider(height: 28),
          _clinicalSection('Diagnóstico', diagnostico),
        ],
        if (vitales.isNotEmpty) ...[
          const Divider(height: 28),
          Text('Examen clínico',
              style: GoogleFonts.manrope(
                  color: ProPalette.textMain,
                  fontWeight: FontWeight.w800,
                  fontSize: 15)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: vitales
                .map((vital) => _vitalBlock(vital.key, vital.value))
                .toList(),
          ),
        ],
        if (evaluaciones.isNotEmpty) ...[
          const Divider(height: 28),
          for (final item in evaluaciones) ...[
            _clinicalEvaluation(item.key, item.value),
            if (item != evaluaciones.last) const Divider(height: 22),
          ],
        ],
      ],
    );
  }

  Widget _clinicalSection(String title, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: GoogleFonts.manrope(
                  color: ProPalette.textMain,
                  fontWeight: FontWeight.w800,
                  fontSize: 15)),
          const SizedBox(height: 6),
          Text(value,
              style: GoogleFonts.manrope(
                  color: ProPalette.textMuted, fontSize: 13.5, height: 1.45)),
        ],
      );

  Widget _vitalBlock(String label, String value) => Container(
        width: 84,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .045),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: .1)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: GoogleFonts.manrope(
                    color: ProPalette.primary,
                    fontSize: 10,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(value,
                style: GoogleFonts.manrope(
                    color: ProPalette.textMain,
                    fontSize: 14,
                    fontWeight: FontWeight.w800)),
          ],
        ),
      );

  Widget _clinicalEvaluation(String title, String value) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(PhosphorIconsRegular.stethoscope,
              color: ProPalette.primary, size: 19),
          const SizedBox(width: 10),
          Expanded(child: _clinicalSection(title, value)),
        ],
      );

  Widget _botonAccion({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: color.withOpacity(0.9),
          foregroundColor: Colors.white,
          elevation: 8,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
        ),
        onPressed: onTap,
        icon: Icon(icon, size: 22),
        label: Text(
          label,
          style: GoogleFonts.manrope(
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ),
    );
  }

  Widget _statusPill(String estado, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(0.28)),
      ),
      child: Text(
        estado.replaceAll('_', ' ').toUpperCase(),
        style: GoogleFonts.manrope(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
