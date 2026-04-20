import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/recetario_service.dart';
import '../widgets/docya_snackbar.dart';
import '../widgets/pro_ui.dart';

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
    desc: 'Justificacion para trabajo, empresa u organismo',
    icon: PhosphorIconsRegular.briefcase,
    accent: Color(0xFF14B8A6),
    requiresDiagnostico: true,
    fields: [
      _CertField(
        key: 'presentar_ante',
        label: 'Presentar ante',
        placeholder: 'Empresa / empleador / organismo',
        required: true,
      ),
      _CertField(
        key: 'tipo_indicacion',
        label: 'Tipo de indicacion',
        placeholder: '',
        type: _CertFieldType.select,
        required: true,
        options: [
          'ausencia laboral justificada',
          'reposo domiciliario absoluto',
          'reposo relativo',
          'reduccion de tareas',
        ],
      ),
      _CertField(
        key: 'dias_indicados',
        label: 'Dias indicados',
        placeholder: '3',
        type: _CertFieldType.number,
        required: true,
      ),
      _CertField(
        key: 'fecha_inicio',
        label: 'Fecha inicio',
        placeholder: 'YYYY-MM-DD',
        type: _CertFieldType.date,
        required: true,
      ),
      _CertField(
        key: 'fecha_fin',
        label: 'Fecha fin',
        placeholder: 'YYYY-MM-DD',
        type: _CertFieldType.date,
        required: true,
      ),
    ],
  ),
  _CertTemplate(
    id: 'ausentismo_escolar',
    label: 'Ausentismo escolar',
    desc: 'Justificacion de inasistencia para institucion educativa',
    icon: PhosphorIconsRegular.student,
    accent: Color(0xFF0EA5E9),
    requiresDiagnostico: true,
    fields: [
      _CertField(
        key: 'responsable',
        label: 'Padre, madre o tutor',
        placeholder: 'Nombre del responsable',
        required: true,
      ),
      _CertField(
        key: 'institucion',
        label: 'Institucion educativa',
        placeholder: 'Nombre de la escuela / jardin',
        required: true,
      ),
      _CertField(
        key: 'fecha_desde',
        label: 'Desde',
        placeholder: 'YYYY-MM-DD',
        type: _CertFieldType.date,
        required: true,
      ),
      _CertField(
        key: 'fecha_hasta',
        label: 'Hasta',
        placeholder: 'YYYY-MM-DD',
        type: _CertFieldType.date,
        required: true,
      ),
      _CertField(
        key: 'dias_habiles',
        label: 'Dias habiles',
        placeholder: '2',
        type: _CertFieldType.number,
        required: true,
      ),
    ],
  ),
  _CertTemplate(
    id: 'constancia_asistencia',
    label: 'Constancia de asistencia',
    desc: 'Acredita concurrencia a consulta sin exponer datos clinicos de mas',
    icon: PhosphorIconsRegular.stethoscope,
    accent: Color(0xFF22C55E),
    fields: [
      _CertField(
        key: 'fecha_asistencia',
        label: 'Fecha de asistencia',
        placeholder: 'YYYY-MM-DD',
        type: _CertFieldType.date,
        required: true,
      ),
      _CertField(
        key: 'hora_asistencia',
        label: 'Hora',
        placeholder: 'HH:MM',
        type: _CertFieldType.time,
        required: true,
      ),
      _CertField(
        key: 'duracion_minutos',
        label: 'Duracion en minutos',
        placeholder: '30',
        type: _CertFieldType.number,
        required: true,
      ),
      _CertField(
        key: 'motivo_consulta',
        label: 'Motivo de consulta',
        placeholder: 'Control clinico / seguimiento / sintomas',
        required: true,
      ),
    ],
  ),
  _CertTemplate(
    id: 'reposo_domiciliario',
    label: 'Reposo domiciliario',
    desc: 'Indicacion formal de reposo con periodo e indicaciones',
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
        options: ['absoluto', 'relativo', 'en cama'],
      ),
      _CertField(
        key: 'dias_indicados',
        label: 'Dias indicados',
        placeholder: '4',
        type: _CertFieldType.number,
        required: true,
      ),
      _CertField(
        key: 'fecha_inicio',
        label: 'Fecha inicio',
        placeholder: 'YYYY-MM-DD',
        type: _CertFieldType.date,
        required: true,
      ),
      _CertField(
        key: 'fecha_fin',
        label: 'Fecha fin',
        placeholder: 'YYYY-MM-DD',
        type: _CertFieldType.date,
        required: true,
      ),
      _CertField(
        key: 'indicaciones_adicionales',
        label: 'Indicaciones adicionales',
        placeholder: 'Hidratacion, control, medicacion...',
        type: _CertFieldType.textarea,
      ),
    ],
  ),
];

class RecetarioCertificadoScreen extends StatefulWidget {
  final RecetarioPaciente paciente;

  const RecetarioCertificadoScreen({
    super.key,
    required this.paciente,
  });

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

  _CertTemplate get _template =>
      _templates.firstWhere((template) => template.id == _tipo);

  @override
  void dispose() {
    _diagnosticoCtrl.dispose();
    _reposoCtrl.dispose();
    _obsCtrl.dispose();
    for (final ctrl in _fieldControllers.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerFor(String key) => _fieldControllers[key]!;

  Future<void> _emitir() async {
    for (final field in _template.fields) {
      if (field.required && _controllerFor(field.key).text.trim().isEmpty) {
        DocYaSnackbar.show(
          context,
          title: 'Certificado',
          message: 'Completa el campo obligatorio: ${field.label}.',
          type: SnackType.warning,
        );
        return;
      }
    }

    if (_template.requiresDiagnostico && _diagnosticoCtrl.text.trim().isEmpty) {
      DocYaSnackbar.show(
        context,
        title: 'Certificado',
        message: 'Este tipo requiere diagnostico.',
        type: SnackType.warning,
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final campos = <String, dynamic>{};
      for (final field in _template.fields) {
        final value = _controllerFor(field.key).text.trim();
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
      final ok = await launchUrl(
        Uri.parse(result.htmlUrl),
        mode: LaunchMode.externalApplication,
      );
      if (!ok) {
        throw Exception('No se pudo abrir el certificado generado.');
      }
      if (!mounted) return;
      setState(() => _saving = false);
      DocYaSnackbar.show(
        context,
        title: 'Certificado emitido',
        message: 'El certificado ya esta disponible para revisar.',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      DocYaSnackbar.show(
        context,
        title: 'Certificado',
        message: e.toString().replaceFirst('Exception: ', ''),
        type: SnackType.error,
      );
    }
  }

  Widget _fieldWidget(_CertField field) {
    if (field.type == _CertFieldType.select) {
      return DropdownButtonFormField<String>(
        initialValue: _controllerFor(field.key).text.isEmpty
            ? null
            : _controllerFor(field.key).text,
        dropdownColor: ProPalette.bgSurface,
        decoration: InputDecoration(labelText: field.label),
        items: field.options
            .map((item) => DropdownMenuItem(value: item, child: Text(item)))
            .toList(),
        onChanged: (value) {
          _controllerFor(field.key).text = value ?? '';
        },
      );
    }

    return TextField(
      controller: _controllerFor(field.key),
      maxLines: field.type == _CertFieldType.textarea ? 4 : 1,
      keyboardType: field.type == _CertFieldType.number
          ? TextInputType.number
          : TextInputType.text,
      style: GoogleFonts.manrope(color: ProPalette.textMain),
      decoration: InputDecoration(
        labelText: field.label,
        hintText: field.placeholder.isEmpty ? null : field.placeholder,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ProPalette.bgBase,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: ProPalette.textMain,
        title: Text(
          'Certificados',
          style: GoogleFonts.manrope(fontWeight: FontWeight.w800),
        ),
      ),
      body: ProBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 34),
            children: [
              ProHeroCard(
                icon: PhosphorIconsRegular.fileText,
                eyebrow: 'Paciente',
                title: widget.paciente.fullName,
                subtitle:
                    '${widget.paciente.shortDocument}${(widget.paciente.fechaNacimiento ?? '').isNotEmpty ? ' · Nac: ${widget.paciente.fechaNacimiento}' : ''}${(widget.paciente.cuil ?? '').isNotEmpty ? ' · CUIL: ${widget.paciente.cuil}' : ''}',
              ),
              const SizedBox(height: 18),
              ProGlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tipo de certificado',
                      style: GoogleFonts.manrope(
                        color: ProPalette.textMain,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ..._templates.map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => setState(() => _tipo = item.id),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: _tipo == item.id
                                    ? item.accent
                                    : Colors.white.withValues(alpha: 0.10),
                              ),
                              color: Colors.white.withValues(
                                alpha: _tipo == item.id ? 0.08 : 0.04,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  height: 40,
                                  width: 40,
                                  decoration: BoxDecoration(
                                    color: item.accent.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Icon(item.icon, color: item.accent),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.label,
                                        style: GoogleFonts.manrope(
                                          color: ProPalette.textMain,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        item.desc,
                                        style: GoogleFonts.manrope(
                                          color: ProPalette.textMuted,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              ProGlassCard(
                child: Column(
                  children: [
                    if (_template.requiresDiagnostico) ...[
                      TextField(
                        controller: _diagnosticoCtrl,
                        maxLines: 3,
                        style: GoogleFonts.manrope(color: ProPalette.textMain),
                        decoration: const InputDecoration(
                          labelText: 'Diagnostico',
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    ..._template.fields.map(
                      (field) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _fieldWidget(field),
                      ),
                    ),
                    if (_tipo == 'reposo_domiciliario' ||
                        _tipo == 'ausentismo_laboral') ...[
                      TextField(
                        controller: _reposoCtrl,
                        keyboardType: TextInputType.number,
                        style: GoogleFonts.manrope(color: ProPalette.textMain),
                        decoration: const InputDecoration(
                          labelText: 'Dias de reposo',
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: _obsCtrl,
                      maxLines: 4,
                      style: GoogleFonts.manrope(color: ProPalette.textMain),
                      decoration: const InputDecoration(
                        labelText: 'Observaciones',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              ProPrimaryButton(
                icon: PhosphorIconsRegular.sealCheck,
                label: _saving
                    ? 'Generando certificado...'
                    : 'Generar certificado',
                busy: _saving,
                onTap: _saving ? null : _emitir,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
