import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/documento_emitido_aviso.dart';
import '../services/recetario_service.dart';
import '../theme/docya_theme.dart';
import '../widgets/docya_snackbar.dart';

enum _CertFieldType { text, number, date, time, textarea, select }

class _CertField {
  final String key;
  final String label;
  final String placeholder;
  final _CertFieldType type;
  final List<String> options;
  final bool required;

  const _CertField({
    required this.key,
    required this.label,
    required this.placeholder,
    this.type = _CertFieldType.text,
    this.options = const [],
    this.required = false,
  });
}

class _CertTemplate {
  final String id;
  final String label;
  final String desc;
  final IconData icon;
  final Color accent;
  final bool requiresDiagnostico;
  final List<_CertField> fields;

  const _CertTemplate({
    required this.id,
    required this.label,
    required this.desc,
    required this.icon,
    required this.accent,
    this.requiresDiagnostico = false,
    required this.fields,
  });
}

const _templates = <_CertTemplate>[
  _CertTemplate(
    id: 'ausentismo_laboral',
    label: 'Ausentismo laboral',
    desc: 'Justificación para trabajo, empresa u organismo',
    icon: PhosphorIconsRegular.briefcase,
    accent: Color(0xFF14B8A6),
    requiresDiagnostico: true,
    fields: [
      _CertField(
          key: 'presentar_ante',
          label: 'Presentar ante',
          placeholder: 'Empresa / empleador / organismo',
          required: true),
      _CertField(
          key: 'tipo_indicacion',
          label: 'Tipo de indicación',
          placeholder: '',
          type: _CertFieldType.select,
          required: true,
          options: [
            'ausencia laboral justificada',
            'reposo domiciliario absoluto',
            'reposo relativo',
            'reducción de tareas'
          ]),
      _CertField(
          key: 'dias_indicados',
          label: 'Días indicados',
          placeholder: '3',
          type: _CertFieldType.number,
          required: true),
      _CertField(
          key: 'fecha_inicio',
          label: 'Fecha inicio',
          placeholder: 'YYYY-MM-DD',
          type: _CertFieldType.date,
          required: true),
      _CertField(
          key: 'fecha_fin',
          label: 'Fecha fin',
          placeholder: 'YYYY-MM-DD',
          type: _CertFieldType.date,
          required: true),
      _CertField(
          key: 'tratamiento_indicacion',
          label: 'Tratamiento e indicacion de reposo laboral',
          placeholder:
              'Reposo laboral indicado, tratamiento y aclaraciones clinicas',
          type: _CertFieldType.textarea,
          required: true),
    ],
  ),
  _CertTemplate(
    id: 'ausentismo_escolar',
    label: 'Ausentismo escolar',
    desc: 'Justificación de inasistencia para institución educativa',
    icon: PhosphorIconsRegular.student,
    accent: Color(0xFF0EA5E9),
    requiresDiagnostico: true,
    fields: [
      _CertField(
          key: 'responsable',
          label: 'Padre, madre o tutor',
          placeholder: 'Nombre del responsable',
          required: true),
      _CertField(
          key: 'institucion',
          label: 'Institución educativa',
          placeholder: 'Nombre de la escuela / jardín',
          required: true),
      _CertField(
          key: 'fecha_desde',
          label: 'Desde',
          placeholder: 'YYYY-MM-DD',
          type: _CertFieldType.date,
          required: true),
      _CertField(
          key: 'fecha_hasta',
          label: 'Hasta',
          placeholder: 'YYYY-MM-DD',
          type: _CertFieldType.date,
          required: true),
      _CertField(
          key: 'dias_habiles',
          label: 'Días hábiles',
          placeholder: '2',
          type: _CertFieldType.number,
          required: true),
    ],
  ),
  _CertTemplate(
    id: 'constancia_asistencia',
    label: 'Constancia de atención',
    desc: 'Acredita atención médica sin exponer datos clínicos',
    icon: PhosphorIconsRegular.stethoscope,
    accent: Color(0xFF22C55E),
    fields: [
      _CertField(
          key: 'fecha_asistencia',
          label: 'Fecha de atención',
          placeholder: 'YYYY-MM-DD',
          type: _CertFieldType.date,
          required: true),
      _CertField(
          key: 'hora_asistencia',
          label: 'Hora',
          placeholder: 'HH:MM',
          type: _CertFieldType.time,
          required: true),
      _CertField(
          key: 'duracion_minutos',
          label: 'Duración en minutos',
          placeholder: '30',
          type: _CertFieldType.number,
          required: true),
      _CertField(
          key: 'motivo_consulta',
          label: 'Motivo de consulta',
          placeholder: 'Control clínico / seguimiento / síntomas',
          required: true),
    ],
  ),
  _CertTemplate(
    id: 'reposo_domiciliario',
    label: 'Reposo domiciliario',
    desc: 'Indicación formal de reposo con período e indicaciones',
    icon: PhosphorIconsRegular.house,
    accent: Color(0xFFF59E0B),
    requiresDiagnostico: true,
    fields: [
      _CertField(
          key: 'tipo_reposo',
          label: 'Tipo de reposo',
          placeholder: '',
          type: _CertFieldType.select,
          required: true,
          options: ['absoluto', 'relativo', 'en cama']),
      _CertField(
          key: 'dias_indicados',
          label: 'Días indicados',
          placeholder: '4',
          type: _CertFieldType.number,
          required: true),
      _CertField(
          key: 'fecha_inicio',
          label: 'Fecha inicio',
          placeholder: 'YYYY-MM-DD',
          type: _CertFieldType.date,
          required: true),
      _CertField(
          key: 'fecha_fin',
          label: 'Fecha fin',
          placeholder: 'YYYY-MM-DD',
          type: _CertFieldType.date,
          required: true),
      _CertField(
          key: 'tratamiento_indicacion',
          label: 'Tratamiento e indicacion de reposo',
          placeholder:
              'Reposo, tratamiento indicado, signos de alarma y control',
          type: _CertFieldType.textarea,
          required: true),
    ],
  ),
];

InputDecoration _inp(String label, {String? hint}) {
  final t = DocYaColors(DocYaThemeNotifier.instance.value);
  return InputDecoration(
    labelText: label,
    hintText: hint,
    labelStyle: GoogleFonts.manrope(color: t.textMuted),
    hintStyle: GoogleFonts.manrope(color: t.textMuted.withValues(alpha: 0.7)),
    filled: true,
    fillColor: t.input,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: t.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: t.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: t.teal),
    ),
  );
}

class RecetarioCertificadoScreen extends StatefulWidget {
  final RecetarioPaciente paciente;

  const RecetarioCertificadoScreen({super.key, required this.paciente});

  @override
  State<RecetarioCertificadoScreen> createState() =>
      _RecetarioCertificadoScreenState();
}

class _RecetarioCertificadoScreenState
    extends State<RecetarioCertificadoScreen> {
  final _diagnosticoCtrl = TextEditingController();
  final _reposoCtrl = TextEditingController();
  final _obsCtrl = TextEditingController();
  final Map<String, TextEditingController> _fieldControllers = {
    for (final template in _templates)
      for (final field in template.fields) field.key: TextEditingController(),
  };

  String _tipo = 'ausentismo_laboral';
  bool _saving = false;

  _CertTemplate get _template => _templates.firstWhere((t) => t.id == _tipo);

  @override
  void dispose() {
    _diagnosticoCtrl.dispose();
    _reposoCtrl.dispose();
    _obsCtrl.dispose();
    for (final ctrl in _fieldControllers.values) ctrl.dispose();
    super.dispose();
  }

  TextEditingController _ctrl(String key) => _fieldControllers[key]!;

  Future<void> _pickDate(_CertField field) async {
    FocusScope.of(context).unfocus();
    final controller = _ctrl(field.key);
    final now = DateTime.now();
    final currentValue = DateTime.tryParse(controller.text.trim());
    final picked = await showDatePicker(
      context: context,
      initialDate: currentValue ?? now,
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year + 10, 12, 31),
      helpText: 'Seleccionar ${field.label.toLowerCase()}',
      cancelText: 'Cancelar',
      confirmText: 'Elegir',
    );
    if (picked == null) return;

    controller.text = '${picked.year.toString().padLeft(4, '0')}-'
        '${picked.month.toString().padLeft(2, '0')}-'
        '${picked.day.toString().padLeft(2, '0')}';
  }

  Future<void> _emitir() async {
    for (final field in _template.fields) {
      if (field.required && _ctrl(field.key).text.trim().isEmpty) {
        DocYaSnackbar.show(context,
            title: 'Certificado',
            message: 'Completa el campo obligatorio: ${field.label}.',
            type: SnackType.warning);
        return;
      }
    }

    if (_template.requiresDiagnostico && _diagnosticoCtrl.text.trim().isEmpty) {
      DocYaSnackbar.show(context,
          title: 'Certificado',
          message: 'Este tipo requiere diagnóstico.',
          type: SnackType.warning);
      return;
    }

    setState(() => _saving = true);
    try {
      final campos = <String, dynamic>{};
      for (final field in _template.fields) {
        final value = _ctrl(field.key).text.trim();
        if (value.isNotEmpty) campos[field.key] = value;
      }

      final result = await RecetarioService.instance.emitirCertificado(
        pacienteId: widget.paciente.id,
        tipoCertificado: _tipo,
        diagnostico: _diagnosticoCtrl.text.trim(),
        reposoDias: _reposoCtrl.text.trim().isEmpty
            ? null
            : int.tryParse(_reposoCtrl.text.trim()),
        observaciones: _obsCtrl.text.trim(),
        campos: campos,
      );

      if (!mounted) return;
      await mostrarAvisoDocumentoEmitido(context, 'certificado', result.id);
      if (!mounted) return;

      final ok = await launchUrl(Uri.parse(result.htmlUrl),
          mode: LaunchMode.externalApplication);
      if (!ok) throw Exception('No se pudo abrir el certificado generado.');

      if (!mounted) return;
      setState(() => _saving = false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      DocYaSnackbar.show(context,
          title: 'Certificado',
          message: e.toString().replaceFirst('Exception: ', ''),
          type: SnackType.error);
    }
  }

  Widget _fieldWidget(_CertField field) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    if (field.type == _CertFieldType.select) {
      return DropdownButtonFormField<String>(
        value: _ctrl(field.key).text.isEmpty ? null : _ctrl(field.key).text,
        dropdownColor: t.surface,
        style: GoogleFonts.manrope(color: t.textMain),
        decoration: _inp(field.label),
        items: field.options
            .map((item) => DropdownMenuItem(value: item, child: Text(item)))
            .toList(),
        onChanged: (v) => _ctrl(field.key).text = v ?? '',
      );
    }

    final isDate = field.type == _CertFieldType.date;
    return TextField(
      controller: _ctrl(field.key),
      readOnly: isDate,
      showCursor: !isDate,
      onTap: isDate ? () => _pickDate(field) : null,
      maxLines: field.type == _CertFieldType.textarea ? 4 : 1,
      keyboardType: field.type == _CertFieldType.number
          ? TextInputType.number
          : TextInputType.text,
      style: GoogleFonts.manrope(color: t.textMain),
      decoration: _inp(
        field.label,
        hint: isDate
            ? 'Tocá para seleccionar'
            : (field.placeholder.isEmpty ? null : field.placeholder),
      ).copyWith(
        suffixIcon: isDate
            ? Icon(PhosphorIconsRegular.calendarBlank, color: t.teal)
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: DocYaThemeNotifier.instance,
      builder: (context, isDark, _) => _buildScaffold(context, isDark),
    );
  }

  Widget _buildScaffold(BuildContext context, bool isDark) {
    final _kBg = DocYaColors(isDark).bg;
    final _kSurface = DocYaColors(isDark).surface;
    final _kInput = DocYaColors(isDark).input;
    final _kTeal = DocYaColors(isDark).teal;
    final _kGreen = DocYaColors(isDark).green;
    final _kText = DocYaColors(isDark).textMain;
    final _kMuted = DocYaColors(isDark).textMuted;
    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: _kText,
        title: Text('Certificados',
            style: GoogleFonts.manrope(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 40),
          children: [
            // ── Patient header ─────────────────────────────────────────
            _PatientHeader(paciente: widget.paciente),
            const SizedBox(height: 18),

            // ── Template selector ──────────────────────────────────────
            _Card(
              title: 'Tipo de certificado',
              icon: PhosphorIconsRegular.certificate,
              iconColor: _kTeal,
              child: Column(
                children: _templates.map((item) {
                  final selected = _tipo == item.id;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GestureDetector(
                      onTap: () => setState(() => _tipo = item.id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: selected
                              ? item.accent.withOpacity(0.10)
                              : const Color(0xFF041A22),
                          border: Border.all(
                            color: selected
                                ? item.accent.withOpacity(0.40)
                                : Colors.white.withOpacity(0.07),
                          ),
                        ),
                        child: Row(children: [
                          Container(
                            width: 40,
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: item.accent.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child:
                                Icon(item.icon, color: item.accent, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.label,
                                    style: GoogleFonts.manrope(
                                        color: _kText,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.5)),
                                const SizedBox(height: 3),
                                Text(item.desc,
                                    style: GoogleFonts.manrope(
                                        color: _kMuted, fontSize: 12)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color:
                                  selected ? item.accent : Colors.transparent,
                              border: Border.all(
                                color: selected
                                    ? item.accent
                                    : Colors.white.withOpacity(0.20),
                              ),
                            ),
                            child: selected
                                ? const Icon(PhosphorIconsRegular.check,
                                    size: 12, color: Color(0xFF03151B))
                                : null,
                          ),
                        ]),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 14),

            // ── Form fields ────────────────────────────────────────────
            _Card(
              title: 'Datos del certificado',
              icon: PhosphorIconsRegular.notepad,
              iconColor: _template.accent,
              child: Column(
                children: [
                  if (_template.requiresDiagnostico) ...[
                    TextField(
                      controller: _diagnosticoCtrl,
                      maxLines: 3,
                      style: GoogleFonts.manrope(color: _kText),
                      decoration: _inp('Diagnóstico'),
                    ),
                    const SizedBox(height: 12),
                  ],
                  ..._template.fields.map((field) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _fieldWidget(field),
                      )),
                  if (_tipo == 'reposo_domiciliario' ||
                      _tipo == 'ausentismo_laboral') ...[
                    TextField(
                      controller: _reposoCtrl,
                      keyboardType: TextInputType.number,
                      style: GoogleFonts.manrope(color: _kText),
                      decoration: _inp('Días de reposo'),
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    controller: _obsCtrl,
                    maxLines: 4,
                    style: GoogleFonts.manrope(color: _kText),
                    decoration: _inp('Observaciones'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // ── Generate button ────────────────────────────────────────
            _GradientButton(
              icon: PhosphorIconsRegular.sealCheck,
              label:
                  _saving ? 'Generando certificado...' : 'Generar certificado',
              busy: _saving,
              onTap: _saving ? null : _emitir,
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Shared widgets ───────────────────────────────────────────────────────────
class _PatientHeader extends StatelessWidget {
  final RecetarioPaciente paciente;

  const _PatientHeader({required this.paciente});

  @override
  Widget build(BuildContext context) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    final initial =
        paciente.fullName.isEmpty ? 'P' : paciente.fullName[0].toUpperCase();
    final extra = [
      if ((paciente.fechaNacimiento ?? '').isNotEmpty)
        'Nac: ${paciente.fechaNacimiento}',
      if ((paciente.cuil ?? '').isNotEmpty) 'CUIL: ${paciente.cuil}',
    ].join(' · ');

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
          color: t.surface, borderRadius: BorderRadius.circular(20)),
      child: Row(children: [
        Container(
          width: 50,
          height: 50,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
                colors: [Color(0xFF00D4A8), Color(0xFF0091FF)]),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(initial,
              style: GoogleFonts.manrope(
                  color: const Color(0xFF032229),
                  fontSize: 20,
                  fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('PACIENTE',
                  style: GoogleFonts.manrope(
                      color: t.textMuted,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1)),
              const SizedBox(height: 4),
              Text(paciente.fullName,
                  style: GoogleFonts.manrope(
                      color: t.textMain,
                      fontSize: 16,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(
                [paciente.shortDocument, if (extra.isNotEmpty) extra]
                    .join(' · '),
                style: GoogleFonts.manrope(color: t.textMuted, fontSize: 12),
              ),
            ],
          ),
        ),
        Icon(PhosphorIconsRegular.fileText, color: t.green, size: 20),
      ]),
    );
  }
}

class _Card extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color iconColor;
  final Widget child;

  const _Card({
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
          color: t.surface, borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, color: iconColor, size: 18),
            const SizedBox(width: 8),
            Text(title,
                style: GoogleFonts.manrope(
                    color: t.textMain,
                    fontSize: 14,
                    fontWeight: FontWeight.w700)),
          ]),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, color: t.border),
          ),
          child,
        ],
      ),
    );
  }
}

class _GradientButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool busy;

  const _GradientButton(
      {required this.icon, required this.label, this.onTap, this.busy = false});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 15),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [Color(0xFF00D4A8), Color(0xFF0091FF)]),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF00D4A8).withOpacity(0.22),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (busy)
              const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Color(0xFF032229)))
            else
              Icon(icon, color: const Color(0xFF032229), size: 17),
            const SizedBox(width: 8),
            Text(label,
                style: GoogleFonts.manrope(
                    color: const Color(0xFF032229),
                    fontSize: 15,
                    fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}
