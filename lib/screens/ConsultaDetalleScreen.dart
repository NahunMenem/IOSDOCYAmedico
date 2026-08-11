import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../globals.dart';
import '../widgets/pro_ui.dart';
import 'certificado_screen.dart';
import 'historia_clinica_screen.dart';
import 'orden_desde_consulta_screen.dart';
import 'receta_screen.dart';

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
  Map<String, dynamic>? _historiaClinica;
  bool _loading = false;

  bool get _tieneReceta => _documentos.any((doc) =>
      (doc['tipo'] ?? '').toString().toLowerCase().contains('receta'));
  bool get _tieneCertificado => _documentos.any((doc) =>
      (doc['tipo'] ?? '').toString().toLowerCase().contains('certificado'));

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
    _cargarDatosClinicos();
  }

  Future<void> _cargarDatosClinicos() async {
    setState(() => _loading = true);
    await Future.wait([
      _verificarArchivos(),
      _cargarHistoriaClinica(),
    ]);
    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _verificarArchivos() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = (prefs.getString('auth_token_medico') ?? '').trim();
      if (token.isEmpty) throw Exception('Sesión médica vencida');
      final headers = {'Authorization': 'Bearer $token'};
      final consultaId = int.tryParse((widget.consulta['id'] ?? '').toString());
      final pacienteUuid = (widget.consulta['paciente_uuid'] ?? '').toString();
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
      });
    } catch (e) {
      debugPrint('Error verificando archivos: $e');
    }
  }

  Future<void> _cargarHistoriaClinica() async {
    final consultaId = widget.consulta['id']?.toString();
    if (consultaId == null || consultaId.isEmpty) return;

    try {
      final res =
          await http.get(Uri.parse('$API_URL/consultas/$consultaId/nota'));
      if (res.statusCode != 200) {
        _historiaClinica = _historiaDesdeConsulta();
        return;
      }

      final decoded = jsonDecode(res.body);
      _historiaClinica =
          _normalizarHistoria(decoded) ?? _historiaDesdeConsulta();
    } catch (e) {
      debugPrint('Error cargando historia clinica: $e');
      _historiaClinica = _historiaDesdeConsulta();
    }
  }

  bool _perteneceAConsulta(Map<dynamic, dynamic> archivo) {
    final consultaId = widget.consulta['id']?.toString();
    if (consultaId == null || consultaId.isEmpty) return false;

    final raw = archivo['consulta_id'] ??
        archivo['consultaId'] ??
        archivo['id_consulta'] ??
        (archivo['consulta'] is Map ? archivo['consulta']['id'] : null);
    return raw != null && raw.toString() == consultaId;
  }

  String? _extraerUrlDocumento(Map<dynamic, dynamic> archivo) {
    for (final key in const [
      'url_html',
      'html_url',
      'url',
      'pdf_url',
      'archivo_url',
    ]) {
      final raw = archivo[key]?.toString().trim();
      if (raw != null && raw.isNotEmpty) return raw;
    }
    return null;
  }

  String? _tipoDocumento(Map<dynamic, dynamic> archivo, String url) {
    final raw = (archivo['tipo'] ??
            archivo['tipo_documento'] ??
            archivo['categoria'] ??
            archivo['nombre'] ??
            '')
        .toString()
        .toLowerCase();
    final source = '$raw ${url.toLowerCase()}';
    if (source.contains('receta')) return 'receta';
    if (source.contains('certificado')) return 'certificado';
    return null;
  }

  Map<String, dynamic>? _historiaDesdeConsulta() {
    final raw = widget.consulta['historia_clinica'] ??
        widget.consulta['historiaClinica'] ??
        widget.consulta['nota'] ??
        widget.consulta['nota_clinica'];
    return _normalizarHistoria(raw);
  }

  Map<String, dynamic>? _normalizarHistoria(dynamic raw) {
    if (raw == null) return null;
    dynamic value = raw;
    if (value is List && value.isNotEmpty) {
      value = value.first;
    }
    if (value is Map && value['contenido'] != null) {
      value = value['contenido'];
    } else if (value is Map && value['nota'] != null) {
      value = value['nota'];
      if (value is Map && value['contenido'] != null) {
        value = value['contenido'];
      }
    }

    if (value is String) {
      if (value.trim().isEmpty) return null;
      try {
        value = jsonDecode(value);
      } catch (_) {
        return {'observacion': value};
      }
    }

    if (value is Map) {
      return value.map((key, val) => MapEntry(key.toString(), val));
    }
    return null;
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

  String get _pacienteAtendido {
    final menor =
        (widget.consulta['paciente_menor_nombre'] ?? '').toString().trim();
    if (_esPediatrica && menor.isNotEmpty) return menor;
    return (widget.consulta['paciente_nombre'] ?? 'Paciente').toString();
  }

  String get _detallePacienteAtendido {
    if (!_esPediatrica) return '';
    return [
      (widget.consulta['paciente_menor_dni'] ?? '').toString().trim(),
      (widget.consulta['paciente_menor_fecha_nacimiento'] ?? '')
          .toString()
          .trim(),
    ].where((value) => value.isNotEmpty).join(' · ');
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
                  _quickMeta(c)
                      .animate()
                      .fadeIn(duration: 430.ms)
                      .slideY(begin: 0.12),
                  const SizedBox(height: 18),
                  _sectionCard(
                    title: 'Informacion de la consulta',
                    child: Column(
                      children: [
                        _infoCard(
                          icon: Icons.healing,
                          titulo: 'Motivo',
                          contenido: (c['motivo'] ?? 'Sin motivo especificado')
                              .toString(),
                        ),
                        _infoCard(
                          icon: Icons.person,
                          titulo: 'Paciente',
                          contenido: (c['paciente_nombre'] ?? 'Desconocido')
                              .toString(),
                        ),
                        _infoCard(
                          icon: Icons.location_on_outlined,
                          titulo: 'Direccion',
                          contenido:
                              (c['direccion'] ?? 'No disponible').toString(),
                        ),
                        _infoCard(
                          icon: Icons.calendar_today,
                          titulo: 'Fecha',
                          contenido: (c['creado_en'] ?? '-').toString(),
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
                      title: 'Historia clinica cargada',
                      child: _historiaClinicaCard(_historiaClinica!),
                    ).animate().fadeIn(duration: 500.ms).slideY(begin: 0.10),
                    const SizedBox(height: 18),
                  ],
                  if (_documentos.isNotEmpty)
                    _sectionCard(
                      title: 'Documentos clinicos',
                      child: Column(
                        children: [
                          for (int i = 0; i < _documentos.length; i++) ...[
                            _botonAccion(
                              icon: _documentoIcono(_documentos[i]),
                              label:
                                  'Ver ${(_documentos[i]['tipo'] ?? 'documento').toString().toLowerCase()}',
                              color: _documentoColor(_documentos[i]),
                              onTap: () => _abrirEnlace(
                                (_documentos[i]['url'] ?? '').toString(),
                              ),
                            ),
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
            icon: Icons.menu_book_outlined,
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
            icon: Icons.medication_outlined,
            label: 'Emitir receta',
            color: const Color(0xFF14B8A6),
            onTap: () => _abrirHerramienta(
              RecetaScreen(
                consultaId: consultaId,
                medicoId: widget.medicoId,
                pacienteUuid: pacienteUuid,
                pacienteNombre: _pacienteAtendido,
              ),
            ),
          ),
          const SizedBox(height: 12),
          _botonAccion(
            icon: Icons.description_outlined,
            label: 'Emitir certificado',
            color: const Color(0xFF2563EB),
            onTap: () => _abrirHerramienta(
              CertificadoScreen(
                consultaId: consultaId,
                medicoId: widget.medicoId,
                pacienteUuid: pacienteUuid,
                pacienteNombre: _pacienteAtendido,
              ),
            ),
          ),
          const SizedBox(height: 12),
          _botonAccion(
            icon: Icons.assignment_outlined,
            label: 'Emitir orden médica',
            color: const Color(0xFF7C3AED),
            onTap: () => _abrirHerramienta(
              OrdenDesdeConsultaScreen(
                pacienteUuid: pacienteUuid,
                consultaId: consultaId,
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _documentoIcono(Map<String, dynamic> documento) {
    final tipo = (documento['tipo'] ?? '').toString().toLowerCase();
    if (tipo.contains('certificado')) return Icons.description_outlined;
    if (tipo.contains('orden')) return Icons.assignment_outlined;
    return Icons.receipt_long;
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
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: color.withOpacity(0.14),
                  border: Border.all(color: color.withOpacity(0.26)),
                ),
                child: Icon(Icons.info_outline, color: color, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ProEyebrow(text: 'Consulta clinica'),
                    const SizedBox(height: 4),
                    Text(
                      'Consulta #${c["id"] ?? "-"}',
                      style: GoogleFonts.manrope(
                        color: ProPalette.textMain,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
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

  Widget _quickMeta(Map<String, dynamic> c) {
    return Row(
      children: [
        Expanded(
          child: _metaCard(
            icon: Icons.person_outline,
            label: 'Paciente',
            value: (c['paciente_nombre'] ?? 'Desconocido').toString(),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _metaCard(
            icon: Icons.calendar_month_outlined,
            label: 'Fecha',
            value: (c['creado_en'] ?? '-').toString(),
          ),
        ),
      ],
    );
  }

  String _textoHistoria(dynamic value) {
    final raw = (value ?? '').toString().trim();
    return raw == 'null' ? '' : raw;
  }

  Widget _metaCard({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: ProPalette.accent, size: 18),
          const SizedBox(height: 12),
          Text(
            label,
            style: GoogleFonts.manrope(
              color: ProPalette.textMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.manrope(
              color: ProPalette.textMain,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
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
      margin: EdgeInsets.only(bottom: last ? 0 : 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFF14B8A6), size: 24),
          const SizedBox(width: 14),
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
    final rows = <MapEntry<String, String>>[
      MapEntry('Motivo', (historia['motivo'] ?? '').toString()),
      MapEntry('Diagnostico', (historia['diagnostico'] ?? '').toString()),
      if (signos is Map)
        MapEntry(
          'Signos vitales',
          [
            if ((signos['ta'] ?? '').toString().trim().isNotEmpty)
              "TA ${signos['ta']}",
            if ((signos['sat'] ?? '').toString().trim().isNotEmpty)
              "Sat ${signos['sat']}",
            if ((signos['temp'] ?? '').toString().trim().isNotEmpty)
              "Temp ${signos['temp']}",
            if ((signos['fc'] ?? '').toString().trim().isNotEmpty)
              "FC ${signos['fc']}",
          ].join(' · '),
        ),
      MapEntry('Respiratorio', (historia['respiratorio'] ?? '').toString()),
      MapEntry('Cardiovascular', (historia['cardio'] ?? '').toString()),
      MapEntry('Abdomen', (historia['abdomen'] ?? '').toString()),
      MapEntry('SNC', (historia['snc'] ?? '').toString()),
      MapEntry('Observaciones', (historia['observacion'] ?? '').toString()),
    ].where((item) => item.value.trim().isNotEmpty).toList();

    if (rows.isEmpty) {
      return const ProEmptyState(
        icon: Icons.note_alt_outlined,
        title: 'Sin detalle para mostrar',
        subtitle: 'La historia clinica existe, pero no tiene campos cargados.',
      );
    }

    return Column(
      children: [
        for (int i = 0; i < rows.length; i++)
          _infoCard(
            icon: Icons.note_alt_outlined,
            titulo: rows[i].key,
            contenido: rows[i].value,
            last: i == rows.length - 1,
          ),
      ],
    );
  }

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
