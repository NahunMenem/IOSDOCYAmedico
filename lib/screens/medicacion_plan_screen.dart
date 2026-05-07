import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../globals.dart';
import '../widgets/docya_snackbar.dart';
import '../widgets/pro_ui.dart';

class MedicacionPlanScreen extends StatefulWidget {
  final int consultaId;
  final int medicoId;
  final String pacienteUuid;
  final String pacienteNombre;

  const MedicacionPlanScreen({
    super.key,
    required this.consultaId,
    required this.medicoId,
    required this.pacienteUuid,
    required this.pacienteNombre,
  });

  @override
  State<MedicacionPlanScreen> createState() => _MedicacionPlanScreenState();
}

class _MedicacionPlanScreenState extends State<MedicacionPlanScreen> {
  final _nombreCtrl = TextEditingController();
  final _dosisCtrl = TextEditingController();
  final _frecuenciaCtrl = TextEditingController();
  final _observacionesCtrl = TextEditingController();

  final List<TimeOfDay> _horarios = [];
  DateTime _fechaInicio = DateTime.now();
  DateTime? _fechaFin;
  bool _guardando = false;
  String _pacienteNombre = '';

  String get _pacienteNombreVisible {
    final fromPerfil = _pacienteNombre.trim();
    if (fromPerfil.isNotEmpty) return fromPerfil;
    final fromWidget = widget.pacienteNombre.trim();
    return fromWidget.isEmpty ? 'Paciente' : fromWidget;
  }

  @override
  void initState() {
    super.initState();
    _cargarPaciente();
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _dosisCtrl.dispose();
    _frecuenciaCtrl.dispose();
    _observacionesCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargarPaciente() async {
    try {
      final response = await http.get(
        Uri.parse('$API_URL/users/${widget.pacienteUuid}'),
      );
      if (response.statusCode != 200 || !mounted) return;
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final nombre = (data['full_name'] ?? '').toString().trim();
      if (nombre.isNotEmpty) {
        setState(() => _pacienteNombre = nombre);
      }
    } catch (_) {}
  }

  Future<void> _pickTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      helpText: 'Selecciona un horario',
    );
    if (selected == null) return;

    setState(() {
      final exists = _horarios.any(
        (item) => item.hour == selected.hour && item.minute == selected.minute,
      );
      if (!exists) {
        _horarios.add(selected);
        _horarios.sort(
          (a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute),
        );
      }
    });
  }

  Future<void> _pickDate({required bool end}) async {
    final initial = end ? (_fechaFin ?? _fechaInicio) : _fechaInicio;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked == null) return;

    setState(() {
      if (end) {
        _fechaFin = picked;
      } else {
        _fechaInicio = picked;
        if (_fechaFin != null && _fechaFin!.isBefore(_fechaInicio)) {
          _fechaFin = _fechaInicio;
        }
      }
    });
  }

  String _formatDate(DateTime value) => DateFormat('dd/MM/yyyy').format(value);

  Future<void> _guardar() async {
    if (_nombreCtrl.text.trim().isEmpty ||
        _dosisCtrl.text.trim().isEmpty ||
        _horarios.isEmpty) {
      DocYaSnackbar.show(
        context,
        title: 'Faltan datos',
        message: 'Completa nombre, dosis y al menos un horario.',
        type: SnackType.warning,
      );
      return;
    }

    setState(() => _guardando = true);

    try {
      final response = await http.post(
        Uri.parse('$API_URL/pastillero/medicacion'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'consulta_id': widget.consultaId,
          'medico_id': widget.medicoId,
          'paciente_uuid': widget.pacienteUuid,
          'nombre': _nombreCtrl.text.trim(),
          'dosis': _dosisCtrl.text.trim(),
          'frecuencia': _frecuenciaCtrl.text.trim().isEmpty
              ? null
              : _frecuenciaCtrl.text.trim(),
          'horarios': _horarios
              .map(
                (h) =>
                    '${h.hour.toString().padLeft(2, '0')}:${h.minute.toString().padLeft(2, '0')}:00',
              )
              .toList(),
          'fecha_inicio': DateFormat('yyyy-MM-dd').format(_fechaInicio),
          'fecha_fin': _fechaFin == null
              ? null
              : DateFormat('yyyy-MM-dd').format(_fechaFin!),
          'observaciones': _observacionesCtrl.text.trim().isEmpty
              ? null
              : _observacionesCtrl.text.trim(),
        }),
      );

      if (response.statusCode != 200) {
        throw Exception(response.body);
      }

      if (!mounted) return;
      DocYaSnackbar.show(
        context,
        title: 'Medicacion guardada',
        message:
            'El paciente ya tiene el plan cargado y recibira recordatorios automaticamente.',
        type: SnackType.success,
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      DocYaSnackbar.show(
        context,
        title: 'No se pudo guardar la medicacion',
        message: '$e',
        type: SnackType.error,
      );
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Widget _glass({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(0.10)),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _input(
    TextEditingController controller,
    String label, {
    int maxLines = 1,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      style: GoogleFonts.manrope(color: ProPalette.textMain),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.manrope(color: ProPalette.textMuted),
        filled: true,
        fillColor: Colors.white.withOpacity(0.05),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.10)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.10)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: ProPalette.textMain,
        title: Text(
          'Plan de medicacion',
          style: GoogleFonts.manrope(fontWeight: FontWeight.w700),
        ),
      ),
      body: ProBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _glass(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const ProEyebrow(text: 'Plan terapeutico'),
                      const SizedBox(height: 8),
                      Text(
                        _pacienteNombreVisible,
                        style: GoogleFonts.manrope(
                          color: ProPalette.textMain,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Carga la medicacion desde esta consulta y DocYa le recordara al paciente cada toma aunque cierre la app.',
                        style: GoogleFonts.manrope(
                          color: ProPalette.textMuted,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _summaryChip(
                              label: 'Consulta',
                              value: '#${widget.consultaId}',
                              icon: PhosphorIconsRegular.firstAid,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _summaryChip(
                              label: 'Horarios',
                              value: _horarios.isEmpty
                                  ? 'Sin cargar'
                                  : '${_horarios.length} definidos',
                              icon: PhosphorIconsRegular.clock,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _glass(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const ProEyebrow(text: 'Indicacion'),
                      const SizedBox(height: 12),
                      _input(_nombreCtrl, 'Medicamento'),
                      const SizedBox(height: 12),
                      _input(_dosisCtrl, 'Dosis e indicacion breve'),
                      const SizedBox(height: 12),
                      _input(_frecuenciaCtrl, 'Frecuencia'),
                      const SizedBox(height: 12),
                      _input(
                        _observacionesCtrl,
                        'Observaciones',
                        maxLines: 3,
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _dateTile(
                              label: 'Inicio',
                              value: _formatDate(_fechaInicio),
                              onTap: () => _pickDate(end: false),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _dateTile(
                              label: 'Fin',
                              value: _fechaFin == null
                                  ? 'Sin fecha'
                                  : _formatDate(_fechaFin!),
                              onTap: () => _pickDate(end: true),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Text(
                            'Horarios',
                            style: GoogleFonts.manrope(
                              color: ProPalette.textMain,
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: _pickTime,
                            icon: const Icon(PhosphorIconsRegular.plus),
                            label: const Text('Agregar'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (_horarios.isEmpty)
                        Text(
                          'Agrega al menos un horario para activar los recordatorios.',
                          style: GoogleFonts.manrope(
                            color: ProPalette.textMuted,
                          ),
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _horarios
                              .map(
                                (item) => Chip(
                                  label: Text(item.format(context)),
                                  deleteIcon: const Icon(Icons.close),
                                  onDeleted: () =>
                                      setState(() => _horarios.remove(item)),
                                ),
                              )
                              .toList(),
                        ),
                      const SizedBox(height: 22),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _guardando ? null : _guardar,
                          icon: _guardando
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  PhosphorIconsRegular.floppyDiskBack,
                                ),
                          label: Text(
                            _guardando ? 'Guardando...' : 'Guardar medicacion',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: ProPalette.secondary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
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
    );
  }

  Widget _summaryChip({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Row(
        children: [
          Icon(icon, color: ProPalette.accent, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.manrope(
                    color: ProPalette.textMain,
                    fontSize: 13.2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _dateTile({
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withOpacity(0.10)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: GoogleFonts.manrope(
                color: ProPalette.textMuted,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: GoogleFonts.manrope(
                color: ProPalette.textMain,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
