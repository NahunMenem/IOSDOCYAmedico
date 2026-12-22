import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/documento_emitido_aviso.dart';
import '../services/recetario_service.dart';
import '../widgets/docya_snackbar.dart';

enum _CertFieldKind { text, number, date, time }

class _CertFieldSchema {
  final String key;
  final String label;
  final String hint;
  final bool required;
  final _CertFieldKind kind;
  final int maxLines;

  const _CertFieldSchema({
    required this.key,
    required this.label,
    required this.hint,
    this.required = true,
    this.kind = _CertFieldKind.text,
    this.maxLines = 1,
  });
}

class _CertTemplate {
  final String id;
  final String title;
  final String subtitle;
  final String blurb;
  final IconData icon;
  final bool requiresDiagnosis;
  final bool requiresRestDays;
  final List<_CertFieldSchema> fields;

  const _CertTemplate({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.blurb,
    required this.icon,
    required this.fields,
    this.requiresDiagnosis = true,
    this.requiresRestDays = false,
  });
}

const List<_CertTemplate> _templates = [
  _CertTemplate(
    id: 'ausentismo_laboral',
    title: 'Ausentismo laboral',
    subtitle: 'Justifica ausencia con periodo e indicacion profesional.',
    blurb: 'Ideal para empresas, RRHH o presentacion laboral.',
    icon: PhosphorIconsRegular.briefcase,
    requiresRestDays: true,
    fields: [
      _CertFieldSchema(
        key: 'tipo_indicacion',
        label: 'Tipo de indicacion',
        hint: 'Ej: Ausencia laboral justificada',
      ),
      _CertFieldSchema(
        key: 'fecha_inicio',
        label: 'Fecha de inicio',
        hint: 'AAAA-MM-DD',
        kind: _CertFieldKind.date,
      ),
      _CertFieldSchema(
        key: 'fecha_fin',
        label: 'Fecha de fin',
        hint: 'AAAA-MM-DD',
        kind: _CertFieldKind.date,
      ),
      _CertFieldSchema(
        key: 'tratamiento_indicacion',
        label: 'Tratamiento e indicacion de reposo laboral',
        hint: 'Ej: Reposo laboral, tratamiento indicado y control evolutivo',
        maxLines: 4,
      ),
      _CertFieldSchema(
        key: 'presentar_ante',
        label: 'Presentar ante',
        hint: 'Ej: Recursos Humanos de la empresa',
      ),
    ],
  ),
  _CertTemplate(
    id: 'ausentismo_escolar',
    title: 'Ausentismo escolar',
    subtitle: 'Certifica inasistencia para institucion educativa.',
    blurb: 'Pensado para escuelas, jardines y colegios.',
    icon: PhosphorIconsRegular.student,
    fields: [
      _CertFieldSchema(
        key: 'institucion',
        label: 'Institucion',
        hint: 'Ej: Colegio San Martin',
      ),
      _CertFieldSchema(
        key: 'fecha_desde',
        label: 'Fecha desde',
        hint: 'AAAA-MM-DD',
        kind: _CertFieldKind.date,
      ),
      _CertFieldSchema(
        key: 'fecha_hasta',
        label: 'Fecha hasta',
        hint: 'AAAA-MM-DD',
        kind: _CertFieldKind.date,
      ),
      _CertFieldSchema(
        key: 'dias_habiles',
        label: 'Dias habiles',
        hint: 'Ej: 2',
        kind: _CertFieldKind.number,
      ),
      _CertFieldSchema(
        key: 'responsable',
        label: 'Solicitado por',
        hint: 'Ej: Madre / Padre / Tutor',
      ),
    ],
  ),
  _CertTemplate(
    id: 'constancia_asistencia',
    title: 'Constancia de atención',
    subtitle: 'Acredita que el paciente fue atendido en consulta.',
    blurb: 'Sin exponer mas informacion clinica de la necesaria.',
    icon: PhosphorIconsRegular.checkCircle,
    requiresDiagnosis: false,
    fields: [
      _CertFieldSchema(
        key: 'fecha_asistencia',
        label: 'Fecha de atención',
        hint: 'AAAA-MM-DD',
        kind: _CertFieldKind.date,
      ),
      _CertFieldSchema(
        key: 'hora_asistencia',
        label: 'Hora',
        hint: 'Ej: 09:30',
        kind: _CertFieldKind.time,
      ),
      _CertFieldSchema(
        key: 'duracion_minutos',
        label: 'Duracion en minutos',
        hint: 'Ej: 25',
        kind: _CertFieldKind.number,
      ),
      _CertFieldSchema(
        key: 'motivo_consulta',
        label: 'Motivo de consulta',
        hint: 'Ej: Control clinico general',
        required: false,
        maxLines: 3,
      ),
    ],
  ),
  _CertTemplate(
    id: 'reposo_domiciliario',
    title: 'Reposo domiciliario',
    subtitle: 'Indica reposo con periodo y recomendaciones clinicas.',
    blurb: 'Version profesional con el look DocYa del recetario.',
    icon: PhosphorIconsRegular.houseLine,
    requiresRestDays: true,
    fields: [
      _CertFieldSchema(
        key: 'tipo_reposo',
        label: 'Tipo de reposo',
        hint: 'Ej: Relativo',
      ),
      _CertFieldSchema(
        key: 'fecha_inicio',
        label: 'Fecha de inicio',
        hint: 'AAAA-MM-DD',
        kind: _CertFieldKind.date,
      ),
      _CertFieldSchema(
        key: 'fecha_fin',
        label: 'Fecha de fin',
        hint: 'AAAA-MM-DD',
        kind: _CertFieldKind.date,
      ),
      _CertFieldSchema(
        key: 'tratamiento_indicacion',
        label: 'Tratamiento e indicacion de reposo',
        hint: 'Ej: Reposo, tratamiento indicado, signos de alarma y control',
        maxLines: 4,
      ),
    ],
  ),
  _CertTemplate(
    id: 'buena_salud',
    title: 'Certificado de buena salud',
    subtitle: 'Constancia clínica para universidad o institución.',
    blurb: 'Incluye fecha de evaluación e institución de destino.',
    icon: PhosphorIconsRegular.heart,
    requiresDiagnosis: false,
    fields: [
      _CertFieldSchema(
        key: 'fecha_evaluacion',
        label: 'Fecha de evaluación',
        hint: 'AAAA-MM-DD',
        kind: _CertFieldKind.date,
      ),
      _CertFieldSchema(
        key: 'destino_certificado',
        label: 'Presentar ante',
        hint: 'Ej: Universidad, facultad o institución',
      ),
    ],
  ),
  _CertTemplate(
    id: 'apto_fisico',
    title: 'Certificado de aptitud física',
    subtitle: 'Para actividad recreativa o institucional indicada.',
    blurb: 'No aplica para licencia de conducir, armas ni competencia federada.',
    icon: PhosphorIconsRegular.barbell,
    requiresDiagnosis: false,
    fields: [
      _CertFieldSchema(
        key: 'fecha_evaluacion',
        label: 'Fecha de evaluación',
        hint: 'AAAA-MM-DD',
        kind: _CertFieldKind.date,
      ),
      _CertFieldSchema(
        key: 'actividad',
        label: 'Actividad física',
        hint: 'Ej: Educación física universitaria o gimnasio recreativo',
      ),
      _CertFieldSchema(
        key: 'restricciones',
        label: 'Restricciones u observaciones',
        hint: 'Sin restricciones, o indicar las que correspondan',
        required: false,
        maxLines: 3,
      ),
    ],
  ),
];

class CertificadoScreen extends StatefulWidget {
  final int consultaId;
  final int medicoId;
  final String pacienteUuid;
  final String pacienteNombre;
  final String pacienteDetalle;

  const CertificadoScreen({
    super.key,
    required this.consultaId,
    required this.medicoId,
    required this.pacienteUuid,
    required this.pacienteNombre,
    this.pacienteDetalle = '',
  });

  @override
  State<CertificadoScreen> createState() => _CertificadoScreenState();
}

class _CertificadoScreenState extends State<CertificadoScreen> {
  final _diagnosticoCtrl = TextEditingController();
  final _reposoCtrl = TextEditingController();
  final _observacionesCtrl = TextEditingController();
  final Map<String, TextEditingController> _fieldControllers = {
    for (final template in _templates)
      for (final field in template.fields) field.key: TextEditingController(),
  };

  late _CertTemplate _selectedTemplate;
  bool _guardando = false;
  bool _cargandoPaciente = true;
  String _pacienteDetalle = '';
  String _pacienteNombre = '';

  final Color _bgBase = const Color(0xFF04151C);
  final Color _bgSurface = const Color(0xFF0D1E25);
  final Color _primary = const Color(0xFF4FDBC8);
  final Color _secondary = const Color(0xFF14B8A6);
  final Color _accent = const Color(0xFF71F8E4);
  final Color _textMain = const Color(0xFFD3E5EF);
  final Color _textMuted = const Color(0xFFBBCAC6);

  String get _pacienteNombreVisible {
    final fromPerfil = _pacienteNombre.trim();
    if (fromPerfil.isNotEmpty) return fromPerfil;
    final fromWidget = widget.pacienteNombre.trim();
    return fromWidget.isEmpty ? 'Paciente' : fromWidget;
  }

  @override
  void initState() {
    super.initState();
    _selectedTemplate = _templates.last;
    _precargarPaciente();
  }

  @override
  void dispose() {
    _diagnosticoCtrl.dispose();
    _reposoCtrl.dispose();
    _observacionesCtrl.dispose();
    for (final controller in _fieldControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _precargarPaciente() async {
    try {
      final perfil = await RecetarioService.instance.getPacienteDesdeConsulta(
        widget.pacienteUuid,
      );
      if (!mounted) return;
      setState(() {
        _pacienteNombre = widget.pacienteNombre.trim().isNotEmpty
            ? widget.pacienteNombre.trim()
            : [perfil.nombre, perfil.apellido]
                .where((part) => part.trim().isNotEmpty)
                .join(' ')
                .trim();
        _pacienteDetalle = widget.pacienteDetalle.trim().isNotEmpty
            ? widget.pacienteDetalle.trim()
            : '${perfil.tipoDocumento} ${perfil.nroDocumento}';
        _cargandoPaciente = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _cargandoPaciente = false);
      _showSnack(
        'Paciente incompleto',
        e.toString(),
        SnackType.warning,
      );
    }
  }

  void _showSnack(String title, String message, SnackType type) {
    DocYaSnackbar.show(
      context,
      title: title,
      message: message,
      type: type,
    );
  }

  Map<String, dynamic> _buildCamposPayload() {
    final payload = <String, dynamic>{};
    for (final field in _selectedTemplate.fields) {
      final value = _fieldControllers[field.key]?.text.trim() ?? '';
      if (value.isNotEmpty) {
        payload[field.key] = value;
      }
    }

    if (_selectedTemplate.requiresRestDays &&
        _reposoCtrl.text.trim().isNotEmpty) {
      payload['dias_indicados'] = _reposoCtrl.text.trim();
    }

    return payload;
  }

  Future<void> _pickDate(
    TextEditingController controller,
    String label,
  ) async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final currentValue = DateTime.tryParse(controller.text.trim());
    final picked = await showDatePicker(
      context: context,
      initialDate: currentValue ?? now,
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year + 10, 12, 31),
      helpText: 'Seleccionar ${label.toLowerCase()}',
      cancelText: 'Cancelar',
      confirmText: 'Elegir',
    );
    if (picked == null) return;

    controller.text = '${picked.year.toString().padLeft(4, '0')}-'
        '${picked.month.toString().padLeft(2, '0')}-'
        '${picked.day.toString().padLeft(2, '0')}';
  }

  String? _validateForm() {
    if (_selectedTemplate.requiresDiagnosis &&
        _diagnosticoCtrl.text.trim().isEmpty) {
      return 'Completa el diagnostico para continuar.';
    }

    if (_selectedTemplate.requiresRestDays && _reposoCtrl.text.trim().isEmpty) {
      return 'Indica la cantidad de dias para este certificado.';
    }

    for (final field in _selectedTemplate.fields) {
      final value = _fieldControllers[field.key]?.text.trim() ?? '';
      if (field.required && value.isEmpty) {
        return 'Falta completar "${field.label}".';
      }
    }

    return null;
  }

  Future<void> _guardarYVerCertificado() async {
    FocusScope.of(context).unfocus();

    final error = _validateForm();
    if (error != null) {
      _showSnack(
        'Faltan datos',
        error,
        SnackType.warning,
      );
      return;
    }

    setState(() => _guardando = true);

    try {
      final resultado =
          await RecetarioService.instance.emitirCertificadoDesdeConsulta(
        pacienteUuid: widget.pacienteUuid,
        consultaId: widget.consultaId,
        tipoCertificado: _selectedTemplate.id,
        diagnostico: _diagnosticoCtrl.text.trim(),
        reposoDias: int.tryParse(_reposoCtrl.text.trim()),
        observaciones: _observacionesCtrl.text.trim(),
        campos: _buildCamposPayload(),
      );

      if (!mounted) return;
      await mostrarAvisoDocumentoEmitido(context, 'certificado', resultado.id);
      if (!mounted) return;

      final pdfUrl = Uri.parse(resultado.htmlUrl);
      var opened = false;
      try {
        opened = await launchUrl(
          pdfUrl,
          mode: LaunchMode.externalApplication,
        );
      } catch (_) {
        opened = false;
      }
      if (!opened) {
        opened = await launchUrl(
          pdfUrl,
          mode: LaunchMode.inAppBrowserView,
        );
      }

      if (!opened) {
        throw Exception('No se pudo abrir el PDF del certificado.');
      }

      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      _showSnack(
        'Error',
        'Hubo un problema al generar el certificado: $e',
        SnackType.error,
      );
    } finally {
      if (mounted) {
        setState(() => _guardando = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedTemplate;
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          'Certificados DocYa',
          style: GoogleFonts.manrope(fontWeight: FontWeight.w700),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: _textMain,
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusScope.of(context).unfocus(),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [_bgBase, _bgSurface, const Color(0xFF12303A)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                top: -90,
                left: -40,
                child: _ambientGlow(_secondary.withValues(alpha: 0.14), 220),
              ),
              Positioned(
                bottom: -110,
                right: -50,
                child: _ambientGlow(_accent.withValues(alpha: 0.10), 250),
              ),
              SafeArea(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 120),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _heroCard(selected)
                          .animate()
                          .fadeIn(duration: 350.ms)
                          .slideY(begin: 0.08),
                      const SizedBox(height: 18),
                      _glassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _sectionHeader(
                              icon: PhosphorIconsRegular.sparkle,
                              eyebrow: 'Modelo',
                              title: 'Elegi el tipo de certificado',
                              subtitle:
                                  'Cada modelo completa el PDF con el estilo DocYa y los campos correctos.',
                            ),
                            const SizedBox(height: 16),
                            ..._templates.map(
                              (template) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _templateCard(template),
                              ),
                            ),
                          ],
                        ),
                      ).animate().fadeIn(duration: 430.ms).slideY(begin: 0.1),
                      const SizedBox(height: 18),
                      _glassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _sectionHeader(
                              icon: PhosphorIconsRegular.user,
                              eyebrow: 'Paciente',
                              title: _pacienteNombreVisible,
                              subtitle: _pacienteDetalle.isEmpty
                                  ? selected.blurb
                                  : '$selected.blurb $_pacienteDetalle.',
                            ),
                            const SizedBox(height: 18),
                            if (selected.requiresDiagnosis) ...[
                              _inputField(
                                _diagnosticoCtrl,
                                'Diagnostico',
                                'Ej: Cuadro viral agudo',
                                maxLines: 3,
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (selected.requiresRestDays) ...[
                              _inputField(
                                _reposoCtrl,
                                'Dias indicados',
                                'Ej: 3',
                                inputType: TextInputType.number,
                              ),
                              const SizedBox(height: 12),
                            ],
                            ...selected.fields.map((field) {
                              final controller = _fieldControllers[field.key]!;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _inputField(
                                  controller,
                                  field.label,
                                  field.kind == _CertFieldKind.date
                                      ? 'Tocá para seleccionar'
                                      : field.hint,
                                  inputType: _keyboardType(field.kind),
                                  maxLines: field.maxLines,
                                  readOnly: field.kind == _CertFieldKind.date,
                                  onTap: field.kind == _CertFieldKind.date
                                      ? () => _pickDate(
                                            controller,
                                            field.label,
                                          )
                                      : null,
                                  suffixIcon: field.kind == _CertFieldKind.date
                                      ? PhosphorIconsRegular.calendarBlank
                                      : null,
                                ),
                              );
                            }),
                            _inputField(
                              _observacionesCtrl,
                              'Observaciones',
                              'Opcional: aclaraciones que quieras agregar al certificado',
                              maxLines: 4,
                            ),
                          ],
                        ),
                      ).animate().fadeIn(duration: 500.ms).slideY(begin: 0.12),
                      const SizedBox(height: 18),
                      _glassCard(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              height: 44,
                              width: 44,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                color: _primary.withValues(alpha: 0.14),
                                border: Border.all(
                                    color: _primary.withValues(alpha: 0.22)),
                              ),
                              child: Icon(
                                PhosphorIconsRegular.sealCheck,
                                color: _primary,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _eyebrow('Salida profesional'),
                                  const SizedBox(height: 4),
                                  Text(
                                    selected.title,
                                    style: GoogleFonts.manrope(
                                      color: _textMain,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 17,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Se genera con el mismo diseÃ±o premium del recetario y se abre al finalizar.',
                                    style: GoogleFonts.manrope(
                                      color: _textMuted,
                                      fontSize: 13,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ).animate().fadeIn(duration: 560.ms).slideY(begin: 0.14),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: EdgeInsets.only(bottom: keyboardInset),
        child: SafeArea(
          minimum: const EdgeInsets.fromLTRB(18, 10, 18, 18),
          child: _footerAction(selected),
        ),
      ),
    );
  }

  TextInputType _keyboardType(_CertFieldKind kind) {
    switch (kind) {
      case _CertFieldKind.number:
        return TextInputType.number;
      case _CertFieldKind.date:
        return TextInputType.datetime;
      case _CertFieldKind.time:
        return TextInputType.datetime;
      case _CertFieldKind.text:
        return TextInputType.text;
    }
  }

  Widget _heroCard(_CertTemplate template) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          colors: [
            _secondary.withValues(alpha: 0.88),
            const Color(0xFF0A232D),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.24),
            blurRadius: 24,
            offset: const Offset(0, 14),
          ),
        ],
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: Row(
        children: [
          Container(
            height: 58,
            width: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [_accent, _secondary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Icon(
              template.icon,
              color: const Color(0xFF032229),
              size: 28,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _eyebrow('Consulta #${widget.consultaId}'),
                const SizedBox(height: 4),
                Text(
                  template.title,
                  style: GoogleFonts.manrope(
                    color: _textMain,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  template.subtitle,
                  style: GoogleFonts.manrope(
                    color: _textMuted.withValues(alpha: 0.92),
                    fontSize: 13.2,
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

  Widget _templateCard(_CertTemplate template) {
    final selected = template.id == _selectedTemplate.id;
    return InkWell(
      onTap: _guardando
          ? null
          : () {
              setState(() {
                _selectedTemplate = template;
              });
            },
      borderRadius: BorderRadius.circular(22),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            colors: selected
                ? [
                    _secondary.withValues(alpha: 0.26),
                    Colors.white.withValues(alpha: 0.06),
                  ]
                : [
                    Colors.white.withValues(alpha: 0.05),
                    Colors.white.withValues(alpha: 0.03),
                  ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(
            color: selected
                ? _accent.withValues(alpha: 0.68)
                : Colors.white.withValues(alpha: 0.10),
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 46,
              width: 46,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: _primary.withValues(alpha: selected ? 0.24 : 0.12),
              ),
              child: Icon(template.icon, color: _primary, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    template.title,
                    style: GoogleFonts.manrope(
                      color: _textMain,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    template.subtitle,
                    style: GoogleFonts.manrope(
                      color: _textMuted,
                      fontSize: 12.8,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Icon(
              selected
                  ? PhosphorIconsFill.checkCircle
                  : PhosphorIconsRegular.circle,
              color: selected ? _accent : _textMuted.withValues(alpha: 0.8),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _footerAction(_CertTemplate selected) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Se abrira el PDF de ${selected.title.toLowerCase()} al terminar de generarlo.',
                style: GoogleFonts.manrope(
                  color: _textMuted,
                  fontSize: 12.8,
                ),
              ),
              const SizedBox(height: 12),
              _primaryButton(
                icon: PhosphorIconsRegular.filePdf,
                label: (_guardando || _cargandoPaciente)
                    ? 'Generando certificado...'
                    : 'Generar y ver certificado',
                busy: _guardando || _cargandoPaciente,
                onTap: (_guardando || _cargandoPaciente)
                    ? null
                    : _guardarYVerCertificado,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionHeader({
    required IconData icon,
    required String eyebrow,
    required String title,
    required String subtitle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 44,
          width: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: _primary.withValues(alpha: 0.14),
            border: Border.all(color: _primary.withValues(alpha: 0.24)),
          ),
          child: Icon(icon, color: _primary, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _eyebrow(eyebrow),
              const SizedBox(height: 3),
              Text(
                title,
                style: GoogleFonts.manrope(
                  color: _textMain,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: GoogleFonts.manrope(
                  color: _textMuted,
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _eyebrow(String text) {
    return Text(
      text.toUpperCase(),
      style: GoogleFonts.manrope(
        color: _accent,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
      ),
    );
  }

  Widget _inputField(
    TextEditingController controller,
    String label,
    String hint, {
    int maxLines = 1,
    TextInputType? inputType,
    bool readOnly = false,
    VoidCallback? onTap,
    IconData? suffixIcon,
  }) {
    return TextField(
      controller: controller,
      readOnly: readOnly,
      showCursor: !readOnly,
      onTap: onTap,
      keyboardType: maxLines > 1 ? TextInputType.multiline : inputType,
      maxLines: maxLines,
      textInputAction:
          maxLines > 1 ? TextInputAction.newline : TextInputAction.done,
      onEditingComplete: () {
        if (maxLines == 1) {
          FocusScope.of(context).unfocus();
        }
      },
      onTapOutside: (_) => FocusScope.of(context).unfocus(),
      style: GoogleFonts.manrope(color: _textMain),
      cursorColor: _accent,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        hintStyle:
            GoogleFonts.manrope(color: _textMuted.withValues(alpha: 0.55)),
        labelStyle: GoogleFonts.manrope(color: _textMuted),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.05),
        suffixIcon: suffixIcon == null
            ? null
            : Icon(suffixIcon, color: _primary, size: 21),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: _primary, width: 1.6),
        ),
      ),
    );
  }

  Widget _glassCard({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.14),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _primaryButton({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    bool busy = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Ink(
        height: 56,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            colors: onTap == null
                ? [
                    Colors.white.withValues(alpha: 0.10),
                    Colors.white.withValues(alpha: 0.05),
                  ]
                : [_secondary, const Color(0xFF08303B)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: onTap == null
              ? null
              : [
                  BoxShadow(
                    color: _secondary.withValues(alpha: 0.24),
                    blurRadius: 18,
                    offset: const Offset(0, 10),
                  ),
                ],
        ),
        child: Center(
          child: busy
              ? const SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, color: Colors.white, size: 20),
                    const SizedBox(width: 10),
                    Text(
                      label,
                      style: GoogleFonts.manrope(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 15.5,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _ambientGlow(Color color, double size) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, Colors.transparent],
          ),
        ),
      ),
    );
  }
}
