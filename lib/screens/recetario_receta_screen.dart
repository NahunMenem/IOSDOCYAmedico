import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/documento_emitido_aviso.dart';
import '../services/recetario_service.dart';
import '../theme/docya_theme.dart';
import '../widgets/docya_snackbar.dart';

InputDecoration _inp(String label) {
  final t = DocYaColors(DocYaThemeNotifier.instance.value);
  return InputDecoration(
    labelText: label,
    labelStyle: GoogleFonts.manrope(color: t.textMuted),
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

class RecetarioRecetaScreen extends StatefulWidget {
  final RecetarioPaciente paciente;

  const RecetarioRecetaScreen({super.key, required this.paciente});

  @override
  State<RecetarioRecetaScreen> createState() => _RecetarioRecetaScreenState();
}

class _RecetarioRecetaScreenState extends State<RecetarioRecetaScreen> {
  final _diagnosticoCtrl = TextEditingController();
  final _obraCtrl = TextEditingController();
  final _planCtrl = TextEditingController();
  final _credencialCtrl = TextEditingController();
  final _medCtrl = TextEditingController();
  final _indicacionesCtrl = TextEditingController();
  final _cantidadCtrl = TextEditingController(text: '1');
  final _medFocus = FocusNode();
  final _diagnosticoFocus = FocusNode();

  final List<Map<String, String>> _medicamentos = [];
  final List<RecetarioMedicamento> _sugerencias = [];
  final List<RecetarioDiagnostico> _diagnosticos = [];
  Timer? _debounce;
  Timer? _diagnosticoDebounce;

  bool _saving = false;
  bool _searching = false;
  bool _searchingDiagnosticos = false;
  RecetarioMedicamento? _selected;

  @override
  void initState() {
    super.initState();
    _obraCtrl.text = widget.paciente.obraSocial ?? '';
    _planCtrl.text = widget.paciente.plan ?? '';
    _credencialCtrl.text = widget.paciente.nroCredencial ?? '';
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _diagnosticoDebounce?.cancel();
    _diagnosticoCtrl.dispose();
    _obraCtrl.dispose();
    _planCtrl.dispose();
    _credencialCtrl.dispose();
    _medCtrl.dispose();
    _indicacionesCtrl.dispose();
    _cantidadCtrl.dispose();
    _medFocus.dispose();
    _diagnosticoFocus.dispose();
    super.dispose();
  }

  void _searchMedication(String value) {
    _debounce?.cancel();
    if (value.trim().length < 2) {
      setState(() {
        _sugerencias.clear();
        _searching = false;
      });
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 300), () async {
      if (!mounted) return;
      setState(() => _searching = true);
      try {
        final data =
            await RecetarioService.instance.buscarMedicamentos(value.trim());
        if (!mounted) return;
        setState(() {
          _sugerencias
            ..clear()
            ..addAll(data);
          _searching = false;
        });
      } catch (e) {
        if (!mounted) return;
        setState(() => _searching = false);
        DocYaSnackbar.show(context,
            title: 'Medicamentos',
            message: e.toString().replaceFirst('Exception: ', ''),
            type: SnackType.error);
      }
    });
  }

  void _pickMedication(RecetarioMedicamento item) {
    setState(() {
      _selected = item;
      _medCtrl.text = item.nombreComercial;
      _sugerencias.clear();
    });
    _medFocus.unfocus();
  }

  void _searchDiagnostico(String value) {
    _diagnosticoDebounce?.cancel();
    final cleaned = value.trim();
    if (cleaned.length < 3) {
      setState(() {
        _diagnosticos.clear();
        _searchingDiagnosticos = false;
      });
      return;
    }

    _diagnosticoDebounce = Timer(const Duration(milliseconds: 300), () async {
      if (!mounted) return;
      setState(() => _searchingDiagnosticos = true);
      try {
        final data =
            await RecetarioService.instance.buscarDiagnosticos(cleaned);
        if (!mounted || _diagnosticoCtrl.text.trim() != cleaned) return;
        setState(() {
          _diagnosticos
            ..clear()
            ..addAll(data);
          _searchingDiagnosticos = false;
        });
      } catch (e) {
        if (!mounted) return;
        setState(() => _searchingDiagnosticos = false);
        DocYaSnackbar.show(context,
            title: 'Diagnosticos RCTA',
            message: e.toString().replaceFirst('Exception: ', ''),
            type: SnackType.warning);
      }
    });
  }

  void _pickDiagnostico(RecetarioDiagnostico item) {
    setState(() {
      _diagnosticoCtrl.text = item.display;
      _diagnosticos.clear();
    });
    _diagnosticoCtrl.selection =
        TextSelection.collapsed(offset: _diagnosticoCtrl.text.length);
    _diagnosticoFocus.unfocus();
  }

  void _addMedication() {
    if (_medCtrl.text.trim().isEmpty || _indicacionesCtrl.text.trim().isEmpty) {
      DocYaSnackbar.show(context,
          title: 'Receta',
          message: 'Completa medicamento e indicaciones.',
          type: SnackType.warning);
      return;
    }

    setState(() {
      _medicamentos.add({
        'nombre': _medCtrl.text.trim(),
        'nombre_comercial': _selected?.nombreComercial ?? _medCtrl.text.trim(),
        'principio_activo': _selected?.principioActivo ?? '',
        'concentracion': _selected?.concentracion ?? '',
        'presentacion': _selected?.presentacion ?? '',
        'forma_farmaceutica': _selected?.forma ?? '',
        'categoria': _selected?.categoria ?? '',
        'regNo': _selected?.regNo ?? '',
        'codigo_alfabeta': _selected?.codigoAlfabeta ?? '',
        'nombreProducto': _selected?.nombreProducto ?? '',
        'nombreDroga': _selected?.nombreDroga ?? '',
        'requiereDuplicado': (_selected?.requiereDuplicado ?? false).toString(),
        'cantidad':
            _cantidadCtrl.text.trim().isEmpty ? '1' : _cantidadCtrl.text.trim(),
        'indicaciones': _indicacionesCtrl.text.trim(),
      });
      _medCtrl.clear();
      _indicacionesCtrl.clear();
      _cantidadCtrl.text = '1';
      _selected = null;
      _sugerencias.clear();
    });
  }

  Future<void> _emitir() async {
    if (_medicamentos.isEmpty) {
      DocYaSnackbar.show(context,
          title: 'Receta',
          message: 'Agrega al menos un medicamento.',
          type: SnackType.warning);
      return;
    }

    setState(() => _saving = true);
    try {
      final result = await RecetarioService.instance.emitirReceta(
        pacienteId: widget.paciente.id,
        diagnostico: _diagnosticoCtrl.text.trim(),
        obraSocial: _obraCtrl.text.trim(),
        plan: _planCtrl.text.trim(),
        nroCredencial: _credencialCtrl.text.trim(),
        medicamentos: _medicamentos,
      );

      if (!mounted) return;
      await mostrarAvisoDocumentoEmitido(context, 'receta', result.id);
      if (!mounted) return;

      final ok = await launchUrl(Uri.parse(result.htmlUrl),
          mode: LaunchMode.externalApplication);
      if (!ok) throw Exception('No se pudo abrir la receta generada.');

      if (!mounted) return;
      setState(() => _saving = false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      DocYaSnackbar.show(context,
          title: 'Receta',
          message: e.toString().replaceFirst('Exception: ', ''),
          type: SnackType.error);
    }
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
    final _kInput = DocYaColors(isDark).input;
    final _kTeal = DocYaColors(isDark).teal;
    final _kBlue = DocYaColors(isDark).blue;
    final _kText = DocYaColors(isDark).textMain;
    final _kMuted = DocYaColors(isDark).textMuted;

    Widget qbiChip(IconData icon, String label, Color color) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.28)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 12),
            const SizedBox(width: 4),
            Text(
              label,
              style: GoogleFonts.manrope(
                color: color,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: _kText,
        title: Text('Nueva Receta',
            style: GoogleFonts.manrope(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 40),
          children: [
            // ── Patient header ─────────────────────────────────────────
            _PatientHeader(
              paciente: widget.paciente,
              eyebrow: 'Nueva Receta',
              icon: PhosphorIconsRegular.prescription,
              accentColor: _kBlue,
            ),
            const SizedBox(height: 18),

            // ── Clinical data ──────────────────────────────────────────
            _Card(
              title: 'Datos clínicos',
              icon: PhosphorIconsRegular.notepad,
              iconColor: _kTeal,
              child: Column(children: [
                TextField(
                  controller: _diagnosticoCtrl,
                  focusNode: _diagnosticoFocus,
                  onChanged: _searchDiagnostico,
                  style: GoogleFonts.manrope(color: _kText),
                  maxLines: 3,
                  decoration: _inp('Diagnostico').copyWith(
                    suffixIcon: _searchingDiagnosticos
                        ? Padding(
                            padding: const EdgeInsets.all(12),
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: _kTeal),
                            ),
                          )
                        : null,
                  ),
                ),
                if (_diagnosticos.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: _kInput,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: DocYaColors(isDark).border),
                    ),
                    child: Column(
                      children: _diagnosticos.take(5).map((item) {
                        return InkWell(
                          onTap: () => _pickDiagnostico(item),
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 11),
                            child: Row(children: [
                              Icon(PhosphorIconsRegular.stethoscope,
                                  color: _kTeal, size: 16),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (item.codigo.isNotEmpty)
                                      Text(item.codigo,
                                          style: GoogleFonts.manrope(
                                              color: _kTeal,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 12)),
                                    Text(item.descripcion,
                                        style: GoogleFonts.manrope(
                                            color: _kText,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13.5)),
                                  ],
                                ),
                              ),
                            ]),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _obraCtrl,
                      style: GoogleFonts.manrope(color: _kText),
                      decoration: _inp('Obra social'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _planCtrl,
                      style: GoogleFonts.manrope(color: _kText),
                      decoration: _inp('Plan'),
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                TextField(
                  controller: _credencialCtrl,
                  style: GoogleFonts.manrope(color: _kText),
                  decoration: _inp('Nro. credencial'),
                ),
              ]),
            ),
            const SizedBox(height: 14),

            // ── Medication search ──────────────────────────────────────
            _Card(
              title: 'Agregar medicamento',
              icon: PhosphorIconsRegular.pill,
              iconColor: _kBlue,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _medCtrl,
                    focusNode: _medFocus,
                    onChanged: _searchMedication,
                    style: GoogleFonts.manrope(color: _kText),
                    decoration: _inp('Medicamento').copyWith(
                      suffixIcon: _searching
                          ? Padding(
                              padding: const EdgeInsets.all(12),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: _kTeal),
                              ),
                            )
                          : null,
                    ),
                  ),

                  // Suggestions
                  if (_sugerencias.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: _kInput,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: DocYaColors(isDark).border),
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 380),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: _sugerencias.length,
                          separatorBuilder: (_, __) => Divider(
                            height: 1,
                            color: DocYaColors(isDark).border,
                          ),
                          itemBuilder: (context, index) {
                            final item = _sugerencias[index];
                            final detalle = [
                              item.principioActivo,
                              item.presentacion,
                              item.forma,
                              item.concentracion,
                              item.laboratorio,
                            ]
                                .where(
                                    (value) => (value ?? '').trim().isNotEmpty)
                                .join(' · ');

                            return InkWell(
                              onTap: () => _pickMedication(item),
                              borderRadius: BorderRadius.circular(12),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 11),
                                child: Row(children: [
                                  Icon(PhosphorIconsRegular.pill,
                                      color: _kBlue, size: 16),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(item.nombreComercial,
                                            style: GoogleFonts.manrope(
                                                color: _kText,
                                                fontWeight: FontWeight.w700,
                                                fontSize: 13.5)),
                                        if (detalle.isNotEmpty) ...[
                                          const SizedBox(height: 3),
                                          Text(detalle,
                                              style: GoogleFonts.manrope(
                                                  color: _kMuted,
                                                  fontSize: 12,
                                                  height: 1.3)),
                                        ],
                                        if (item.regNo != null ||
                                            item.tieneCobertura ||
                                            item.requiereAprobacion ||
                                            (item.descuento ?? 0) > 0 ||
                                            item.alertas.isNotEmpty) ...[
                                          const SizedBox(height: 7),
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 6,
                                            children: [
                                              if (item.regNo != null)
                                                qbiChip(
                                                  PhosphorIconsRegular
                                                      .sealCheck,
                                                  'QBI2 · Reg. N° ${item.regNo}',
                                                  _kTeal,
                                                ),
                                              if (item.tieneCobertura)
                                                qbiChip(
                                                  PhosphorIconsRegular
                                                      .shieldCheck,
                                                  'Cobertura',
                                                  const Color(0xFF34D399),
                                                ),
                                              if ((item.descuento ?? 0) > 0)
                                                qbiChip(
                                                  PhosphorIconsRegular.percent,
                                                  'Descuento ${item.descuento!.toStringAsFixed(0)}%',
                                                  const Color(0xFF34D399),
                                                ),
                                              if (item.requiereAprobacion)
                                                qbiChip(
                                                  PhosphorIconsRegular
                                                      .warningCircle,
                                                  'Requiere aprobacion',
                                                  const Color(0xFFF59E0B),
                                                ),
                                              if (item.alertas.isNotEmpty)
                                                qbiChip(
                                                  PhosphorIconsRegular
                                                      .warningCircle,
                                                  item.alertas.join(' · '),
                                                  const Color(0xFFF59E0B),
                                                ),
                                            ],
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ]),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),

                  Row(children: [
                    SizedBox(
                      width: 90,
                      child: TextField(
                        controller: _cantidadCtrl,
                        keyboardType: TextInputType.number,
                        style: GoogleFonts.manrope(color: _kText),
                        decoration: _inp('Cant.'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _indicacionesCtrl,
                        maxLines: 2,
                        style: GoogleFonts.manrope(color: _kText),
                        decoration: _inp('Indicaciones'),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 14),

                  // Add button
                  GestureDetector(
                    onTap: _addMedication,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _kBlue.withOpacity(0.10),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _kBlue.withOpacity(0.25)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(PhosphorIconsRegular.plus,
                              color: _kBlue, size: 15),
                          const SizedBox(width: 8),
                          Text('Agregar a la receta',
                              style: GoogleFonts.manrope(
                                  color: _kBlue,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // ── Medication list ────────────────────────────────────────
            if (_medicamentos.isNotEmpty)
              _Card(
                title: 'Medicación cargada (${_medicamentos.length})',
                icon: PhosphorIconsRegular.listChecks,
                iconColor: _kTeal,
                child: Column(
                  children: _medicamentos.asMap().entries.map((e) {
                    final i = e.key;
                    final med = e.value;
                    return Container(
                      margin: EdgeInsets.only(
                          bottom: i < _medicamentos.length - 1 ? 8 : 0),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _kInput,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: DocYaColors(isDark).border),
                      ),
                      child: Row(children: [
                        Container(
                          width: 36,
                          height: 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _kTeal.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(PhosphorIconsRegular.pill,
                              color: _kTeal, size: 16),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(med['nombre'] ?? '-',
                                  style: GoogleFonts.manrope(
                                      color: _kText,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5)),
                              if ((med['indicaciones'] ?? '').isNotEmpty)
                                Text(med['indicaciones']!,
                                    style: GoogleFonts.manrope(
                                        color: _kMuted, fontSize: 12)),
                            ],
                          ),
                        ),
                        GestureDetector(
                          onTap: () =>
                              setState(() => _medicamentos.removeAt(i)),
                          child: Container(
                            width: 30,
                            height: 30,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Colors.redAccent.withOpacity(0.10),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(PhosphorIconsRegular.trash,
                                color: Colors.redAccent, size: 15),
                          ),
                        ),
                      ]),
                    );
                  }).toList(),
                ),
              ),

            const SizedBox(height: 20),

            // ── Emit button ────────────────────────────────────────────
            _GradientButton(
              icon: PhosphorIconsRegular.paperPlaneTilt,
              label: _saving ? 'Emitiendo receta...' : 'Emitir receta',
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
  final String eyebrow;
  final IconData icon;
  final Color accentColor;

  const _PatientHeader({
    required this.paciente,
    required this.eyebrow,
    required this.icon,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    final initial =
        paciente.fullName.isEmpty ? 'P' : paciente.fullName[0].toUpperCase();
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
              Text(eyebrow.toUpperCase(),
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
              Text(paciente.shortDocument,
                  style:
                      GoogleFonts.manrope(color: t.textMuted, fontSize: 12.5)),
            ],
          ),
        ),
        Icon(icon, color: accentColor, size: 20),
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
