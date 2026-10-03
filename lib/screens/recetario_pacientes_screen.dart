import 'dart:async';

import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../services/recetario_service.dart';
import '../theme/docya_theme.dart';
import '../widgets/docya_snackbar.dart';
import 'recetario_certificado_screen.dart';
import 'recetario_orden_screen.dart';
import 'recetario_receta_screen.dart';

enum RecetarioPacientesMode { browse, receta, certificado, orden }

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
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Colors.redAccent),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Colors.redAccent),
    ),
  );
}

class RecetarioPacientesScreen extends StatefulWidget {
  final RecetarioPacientesMode mode;

  const RecetarioPacientesScreen({
    super.key,
    this.mode = RecetarioPacientesMode.browse,
  });

  @override
  State<RecetarioPacientesScreen> createState() =>
      _RecetarioPacientesScreenState();
}

class _RecetarioPacientesScreenState extends State<RecetarioPacientesScreen> {
  final _searchCtrl = TextEditingController();
  Timer? _debounce;

  bool _loading = true;
  List<RecetarioPaciente> _pacientes = [];

  @override
  void initState() {
    super.initState();
    _loadPacientes();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPacientes({String? query}) async {
    setState(() => _loading = true);
    try {
      final items =
          await RecetarioService.instance.listarPacientes(query: query);
      if (!mounted) return;
      setState(() {
        _pacientes = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      DocYaSnackbar.show(context,
          title: 'Pacientes',
          message: e.toString().replaceFirst('Exception: ', ''),
          type: SnackType.error);
    }
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 280), () {
      _loadPacientes(query: value.trim().isEmpty ? null : value.trim());
    });
  }

  Future<void> _openForm([RecetarioPaciente? paciente]) async {
    final saved = await showModalBottomSheet<RecetarioPaciente>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PacienteFormSheet(paciente: paciente),
    );

    if (!mounted || saved == null) return;

    await _loadPacientes(
        query:
            _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim());

    if (widget.mode != RecetarioPacientesMode.browse) {
      await _handlePacienteTap(saved);
    }
  }

  Future<void> _handlePacienteTap(RecetarioPaciente paciente) async {
    if (widget.mode == RecetarioPacientesMode.browse) {
      await _openForm(paciente);
      return;
    }

    if (widget.mode == RecetarioPacientesMode.receta) {
      await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => RecetarioRecetaScreen(paciente: paciente)));
      return;
    }

    if (widget.mode == RecetarioPacientesMode.certificado) {
      await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => RecetarioCertificadoScreen(paciente: paciente)));
      return;
    }

    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => RecetarioOrdenScreen(paciente: paciente)));
  }

  String _title() => switch (widget.mode) {
        RecetarioPacientesMode.receta => 'Elegí paciente',
        RecetarioPacientesMode.certificado => 'Paciente para certificado',
        RecetarioPacientesMode.orden => 'Paciente para orden',
        RecetarioPacientesMode.browse => 'Mis pacientes',
      };

  String _subtitle() => switch (widget.mode) {
        RecetarioPacientesMode.receta =>
          'Selecciona un paciente para emitir una receta.',
        RecetarioPacientesMode.certificado =>
          'Selecciona un paciente para emitir un certificado.',
        RecetarioPacientesMode.orden =>
          'Selecciona un paciente para generar una orden medica.',
        RecetarioPacientesMode.browse =>
          'Gestiona tu base de pacientes del recetario.',
      };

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
    final _kText = DocYaColors(isDark).textMain;
    final _kMuted = DocYaColors(isDark).textMuted;
    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: _kText,
        title: Text(_title(),
            style: GoogleFonts.manrope(fontWeight: FontWeight.w800)),
      ),
      floatingActionButton: _GradientFab(
        icon: PhosphorIconsRegular.plus,
        label: widget.mode == RecetarioPacientesMode.certificado
            ? 'Agregar paciente'
            : 'Nuevo paciente',
        onTap: _openForm,
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: _kTeal,
          backgroundColor: _kSurface,
          onRefresh: () => _loadPacientes(
              query: _searchCtrl.text.trim().isEmpty
                  ? null
                  : _searchCtrl.text.trim()),
          child: ListView(
            physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics()),
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 110),
            children: [
              // ── Header ────────────────────────────────────────────────
              _SectionHeader(
                icon: PhosphorIconsRegular.usersThree,
                iconColor: _kTeal,
                eyebrow: 'Recetario',
                title: _title(),
                subtitle: _subtitle(),
              ),
              const SizedBox(height: 16),

              // ── Search bar ────────────────────────────────────────────
              TextField(
                controller: _searchCtrl,
                onChanged: _onSearchChanged,
                style: GoogleFonts.manrope(color: _kText),
                decoration: _inp(
                  'Buscar por nombre o documento',
                ).copyWith(
                  prefixIcon: Icon(PhosphorIconsRegular.magnifyingGlass,
                      color: _kMuted, size: 20),
                  filled: true,
                  fillColor: _kInput,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: DocYaColors(isDark).border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: DocYaColors(isDark).border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: const BorderRadius.all(Radius.circular(16)),
                    borderSide: BorderSide(color: _kTeal),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // ── Content ───────────────────────────────────────────────
              if (_loading)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 72),
                  child:
                      Center(child: CircularProgressIndicator(color: _kTeal)),
                )
              else if (_pacientes.isEmpty)
                _EmptyState(
                  icon: PhosphorIconsRegular.userCircleDashed,
                  title: 'Todavía no hay pacientes',
                  subtitle:
                      'Crea tu primer paciente para comenzar a emitir recetas y certificados.',
                )
              else
                ..._pacientes.map((p) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _PacienteCard(
                        paciente: p,
                        mode: widget.mode,
                        onTap: () => _handlePacienteTap(p),
                        onEdit: widget.mode == RecetarioPacientesMode.browse
                            ? () => _openForm(p)
                            : null,
                      ),
                    )),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Patient card ─────────────────────────────────────────────────────────────
class _PacienteCard extends StatelessWidget {
  final RecetarioPaciente paciente;
  final RecetarioPacientesMode mode;
  final VoidCallback onTap;
  final VoidCallback? onEdit;

  const _PacienteCard({
    required this.paciente,
    required this.mode,
    required this.onTap,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    final _kSurface = t.surface;
    final _kTeal = t.teal;
    final _kText = t.textMain;
    final _kMuted = t.textMuted;
    final actionLabel = switch (mode) {
      RecetarioPacientesMode.browse => 'Editar paciente',
      RecetarioPacientesMode.receta => 'Nueva receta',
      RecetarioPacientesMode.certificado => 'Emitir certificado',
      RecetarioPacientesMode.orden => 'Generar orden',
    };
    final actionColor = switch (mode) {
      RecetarioPacientesMode.browse => _kMuted,
      RecetarioPacientesMode.receta => _kTeal,
      RecetarioPacientesMode.certificado => const Color(0xFF34D399),
      RecetarioPacientesMode.orden => const Color(0xFF60A5FA),
    };
    final initial =
        paciente.fullName.isEmpty ? 'P' : paciente.fullName[0].toUpperCase();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: _kSurface, borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [Color(0xFF00D4A8), Color(0xFF0091FF)]),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(initial,
                  style: GoogleFonts.manrope(
                      color: const Color(0xFF032229),
                      fontWeight: FontWeight.w800,
                      fontSize: 18)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(paciente.fullName,
                      style: GoogleFonts.manrope(
                          color: _kText,
                          fontSize: 15,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text(paciente.shortDocument,
                      style:
                          GoogleFonts.manrope(color: _kMuted, fontSize: 12.5)),
                ],
              ),
            ),
            if (onEdit != null)
              GestureDetector(
                onTap: onEdit,
                child: Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(PhosphorIconsRegular.pencilSimple,
                      color: _kMuted, size: 17),
                ),
              ),
          ]),
          if ([
            paciente.sexo,
            paciente.fechaNacimiento,
            paciente.cuil,
            paciente.obraSocial,
            paciente.telefono,
          ].any((v) => (v ?? '').isNotEmpty)) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 6, runSpacing: 6, children: [
              _Chip(label: paciente.sexo),
              if ((paciente.fechaNacimiento ?? '').isNotEmpty)
                _Chip(label: 'Nac. ${paciente.fechaNacimiento!}'),
              if ((paciente.cuil ?? '').isNotEmpty)
                _Chip(label: 'CUIL ${paciente.cuil!}'),
              if ((paciente.obraSocial ?? '').isNotEmpty)
                _Chip(label: paciente.obraSocial!),
              if ((paciente.telefono ?? '').isNotEmpty)
                _Chip(label: paciente.telefono!),
            ]),
          ],
          const SizedBox(height: 14),
          GestureDetector(
            onTap: onTap,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: actionColor.withOpacity(0.10),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: actionColor.withOpacity(0.25)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(PhosphorIconsRegular.arrowRight,
                      color: actionColor, size: 15),
                  const SizedBox(width: 8),
                  Text(actionLabel,
                      style: GoogleFonts.manrope(
                          color: actionColor,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Patient form bottom sheet ────────────────────────────────────────────────
class _PacienteFormSheet extends StatefulWidget {
  final RecetarioPaciente? paciente;

  const _PacienteFormSheet({this.paciente});

  @override
  State<_PacienteFormSheet> createState() => _PacienteFormSheetState();
}

class _PacienteFormSheetState extends State<_PacienteFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombreCtrl;
  late final TextEditingController _apellidoCtrl;
  late final TextEditingController _documentoCtrl;
  late final TextEditingController _telefonoCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _obraCtrl;
  late final TextEditingController _planCtrl;
  late final TextEditingController _credencialCtrl;
  late final TextEditingController _cuilCtrl;
  late final TextEditingController _fechaNacimientoCtrl;
  late final TextEditingController _observacionesCtrl;

  String _tipoDocumento = 'DNI';
  String? _pais;
  String _sexo = 'X';
  DateTime? _fechaNacimiento;
  String _fechaNacimientoSinParsear = '';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.paciente;
    _nombreCtrl = TextEditingController(text: p?.nombre ?? '');
    _apellidoCtrl = TextEditingController(text: p?.apellido ?? '');
    _documentoCtrl = TextEditingController(text: p?.nroDocumento ?? '');
    _telefonoCtrl = TextEditingController(text: p?.telefono ?? '');
    _emailCtrl = TextEditingController(text: p?.email ?? '');
    _obraCtrl = TextEditingController(text: p?.obraSocial ?? '');
    _planCtrl = TextEditingController(text: p?.plan ?? '');
    _credencialCtrl = TextEditingController(text: p?.nroCredencial ?? '');
    _cuilCtrl = TextEditingController(text: p?.cuil ?? '');
    _fechaNacimiento = _parseFechaNacimiento(p?.fechaNacimiento);
    _fechaNacimientoSinParsear =
        _fechaNacimiento == null ? (p?.fechaNacimiento ?? '') : '';
    _fechaNacimientoCtrl = TextEditingController(
      text: _fechaNacimiento == null
          ? _fechaNacimientoSinParsear
          : _fechaVisible(_fechaNacimiento!),
    );
    _observacionesCtrl = TextEditingController(text: p?.observaciones ?? '');
    _tipoDocumento = p?.tipoDocumento ?? 'DNI';
    _pais = p?.pais;
    _sexo = p?.sexo ?? 'X';
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _apellidoCtrl.dispose();
    _documentoCtrl.dispose();
    _telefonoCtrl.dispose();
    _emailCtrl.dispose();
    _obraCtrl.dispose();
    _planCtrl.dispose();
    _credencialCtrl.dispose();
    _cuilCtrl.dispose();
    _fechaNacimientoCtrl.dispose();
    _observacionesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_tipoDocumento.toLowerCase() == 'pasaporte' &&
        (_pais == null || _pais!.trim().isEmpty)) {
      DocYaSnackbar.show(
        context,
        title: 'País requerido',
        message: 'Seleccioná el país del paciente para emitir la receta.',
        type: SnackType.warning,
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      late final RecetarioPaciente saved;
      if (widget.paciente == null) {
        saved = await RecetarioService.instance.crearPaciente(
          nombre: _nombreCtrl.text.trim(),
          apellido: _apellidoCtrl.text.trim(),
          tipoDocumento: _tipoDocumento,
          pais: _pais?.trim(),
          nroDocumento: _documentoCtrl.text.trim(),
          sexo: _sexo,
          telefono: _telefonoCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
          obraSocial: _obraCtrl.text.trim(),
          plan: _planCtrl.text.trim(),
          nroCredencial: _credencialCtrl.text.trim(),
          cuil: _cuilCtrl.text.trim(),
          fechaNacimiento: _fechaParaApi,
          observaciones: _observacionesCtrl.text.trim(),
        );
      } else {
        saved = await RecetarioService.instance.actualizarPaciente(
          id: widget.paciente!.id,
          nombre: _nombreCtrl.text.trim(),
          apellido: _apellidoCtrl.text.trim(),
          tipoDocumento: _tipoDocumento,
          pais: _pais?.trim(),
          nroDocumento: _documentoCtrl.text.trim(),
          sexo: _sexo,
          telefono: _telefonoCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
          obraSocial: _obraCtrl.text.trim(),
          plan: _planCtrl.text.trim(),
          nroCredencial: _credencialCtrl.text.trim(),
          cuil: _cuilCtrl.text.trim(),
          fechaNacimiento: _fechaParaApi,
          observaciones: _observacionesCtrl.text.trim(),
          pacienteUuid: widget.paciente?.pacienteUuid,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      DocYaSnackbar.show(context,
          title: 'Paciente',
          message: e.toString().replaceFirst('Exception: ', ''),
          type: SnackType.error);
    }
  }

  DateTime? _parseFechaNacimiento(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    final iso = DateTime.tryParse(text);
    if (iso != null) return DateTime(iso.year, iso.month, iso.day);
    final parts = text.split('/');
    if (parts.length == 3) {
      final day = int.tryParse(parts[0]);
      final month = int.tryParse(parts[1]);
      final year = int.tryParse(parts[2]);
      if (day != null && month != null && year != null) {
        final parsed = DateTime(year, month, day);
        if (parsed.year == year && parsed.month == month && parsed.day == day) {
          return parsed;
        }
      }
    }
    return null;
  }

  String _twoDigits(int value) => value.toString().padLeft(2, '0');
  String _fechaVisible(DateTime value) =>
      '${_twoDigits(value.day)}/${_twoDigits(value.month)}/${value.year}';
  String get _fechaParaApi => _fechaNacimiento == null
      ? _fechaNacimientoSinParsear
      : '${_fechaNacimiento!.year}-${_twoDigits(_fechaNacimiento!.month)}-${_twoDigits(_fechaNacimiento!.day)}';

  Future<void> _seleccionarFechaNacimiento() async {
    final today = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _fechaNacimiento ?? DateTime(today.year - 30),
      firstDate: DateTime(1900),
      lastDate: today,
      helpText: 'Seleccionar fecha de nacimiento',
      cancelText: 'Cancelar',
      confirmText: 'Confirmar',
    );
    if (selected == null || !mounted) return;
    setState(() {
      _fechaNacimiento = selected;
      _fechaNacimientoSinParsear = '';
      _fechaNacimientoCtrl.text = _fechaVisible(selected);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    final _kSurface = t.surface;
    final _kTeal = t.teal;
    final _kText = t.textMain;
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      margin: EdgeInsets.fromLTRB(12, 0, 12, viewInsets + 12),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: t.border),
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Handle
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              Text(
                widget.paciente == null ? 'Nuevo paciente' : 'Editar paciente',
                style: GoogleFonts.manrope(
                    color: _kText, fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 18),

              TextFormField(
                controller: _nombreCtrl,
                style: GoogleFonts.manrope(color: _kText),
                decoration: _inp('Nombre'),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Ingresa el nombre' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _apellidoCtrl,
                style: GoogleFonts.manrope(color: _kText),
                decoration: _inp('Apellido'),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Ingresa el apellido' : null,
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _tipoDocumento,
                    dropdownColor: _kSurface,
                    style: GoogleFonts.manrope(color: _kText),
                    decoration: _inp('Tipo doc.'),
                    items: const ['DNI', 'CI', 'Pasaporte', 'LC', 'LE']
                        .map((item) =>
                            DropdownMenuItem(value: item, child: Text(item)))
                        .toList(),
                    onChanged: (v) => setState(() {
                      _tipoDocumento = v ?? 'DNI';
                      if (_tipoDocumento.toLowerCase() != 'pasaporte') {
                        _pais = null;
                      }
                    }),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _documentoCtrl,
                    style: GoogleFonts.manrope(color: _kText),
                    decoration: _inp('Número'),
                    validator: (v) => (v ?? '').trim().isEmpty
                        ? 'Ingresa el documento'
                        : null,
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              if (_tipoDocumento.toLowerCase() == 'pasaporte') ...[
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => showCountryPicker(
                    context: context,
                    showPhoneCode: false,
                    onSelect: (country) => setState(() => _pais = country.name),
                  ),
                  child: InputDecorator(
                    decoration: _inp('País del paciente').copyWith(
                      prefixIcon: Icon(Icons.public_rounded, color: _kTeal),
                      suffixIcon: Icon(Icons.keyboard_arrow_down_rounded,
                          color: _kTeal),
                    ),
                    child: Text(
                      _pais?.isNotEmpty == true ? _pais! : 'Seleccionar país',
                      style: GoogleFonts.manrope(
                        color: _pais?.isNotEmpty == true ? _kText : t.textMuted,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _cuilCtrl,
                style: GoogleFonts.manrope(color: _kText),
                decoration: _inp('CUIL'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _fechaNacimientoCtrl,
                readOnly: true,
                onTap: _seleccionarFechaNacimiento,
                style: GoogleFonts.manrope(color: _kText),
                decoration:
                    _inp('Fecha de nacimiento', hint: 'Seleccionar fecha')
                        .copyWith(
                  suffixIcon: Icon(Icons.calendar_month_rounded, color: _kTeal),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _sexo,
                dropdownColor: _kSurface,
                style: GoogleFonts.manrope(color: _kText),
                decoration: _inp('Sexo'),
                items: const ['M', 'F', 'X']
                    .map((item) =>
                        DropdownMenuItem(value: item, child: Text(item)))
                    .toList(),
                onChanged: (v) => setState(() => _sexo = v ?? 'X'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _telefonoCtrl,
                style: GoogleFonts.manrope(color: _kText),
                decoration: _inp('Teléfono'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _emailCtrl,
                style: GoogleFonts.manrope(color: _kText),
                decoration: _inp('Email'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _obraCtrl,
                style: GoogleFonts.manrope(color: _kText),
                decoration: _inp('Obra social'),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: TextFormField(
                    controller: _planCtrl,
                    style: GoogleFonts.manrope(color: _kText),
                    decoration: _inp('Plan'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _credencialCtrl,
                    style: GoogleFonts.manrope(color: _kText),
                    decoration: _inp('Credencial'),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              TextFormField(
                controller: _observacionesCtrl,
                style: GoogleFonts.manrope(color: _kText),
                maxLines: 3,
                decoration: _inp('Observaciones'),
              ),
              const SizedBox(height: 22),
              _GradientButton(
                icon: PhosphorIconsRegular.floppyDisk,
                label: _saving ? 'Guardando...' : 'Guardar paciente',
                busy: _saving,
                onTap: _saving ? null : _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Shared widgets ───────────────────────────────────────────────────────────
class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String eyebrow;
  final String title;
  final String subtitle;

  const _SectionHeader({
    required this.icon,
    required this.iconColor,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    final _kSurface = t.surface;
    final _kMuted = t.textMuted;
    final _kText = t.textMain;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
          color: _kSurface, borderRadius: BorderRadius.circular(20)),
      child: Row(children: [
        Container(
          width: 46,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: iconColor.withOpacity(0.13),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: iconColor, size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(eyebrow.toUpperCase(),
                  style: GoogleFonts.manrope(
                      color: _kMuted,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1)),
              const SizedBox(height: 4),
              Text(title,
                  style: GoogleFonts.manrope(
                      color: _kText,
                      fontSize: 15,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(subtitle,
                  style: GoogleFonts.manrope(color: _kMuted, fontSize: 12)),
            ],
          ),
        ),
      ]),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;

  const _Chip({required this.label});

  @override
  Widget build(BuildContext context) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: t.textMuted.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: t.border),
      ),
      child: Text(label,
          style: GoogleFonts.manrope(
              color: t.textMuted, fontSize: 11.5, fontWeight: FontWeight.w600)),
    );
  }
}

class _GradientFab extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _GradientFab(
      {required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [Color(0xFF00D4A8), Color(0xFF0091FF)]),
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF00D4A8).withOpacity(0.28),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: const Color(0xFF032229), size: 18),
          const SizedBox(width: 8),
          Text(label,
              style: GoogleFonts.manrope(
                  color: const Color(0xFF032229),
                  fontSize: 14,
                  fontWeight: FontWeight.w800)),
        ]),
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

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _EmptyState(
      {required this.icon, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(children: [
        Icon(icon, size: 48, color: t.textMuted.withValues(alpha: 0.5)),
        const SizedBox(height: 16),
        Text(title,
            style: GoogleFonts.manrope(
                color: t.textMain, fontSize: 16, fontWeight: FontWeight.w700),
            textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(subtitle,
            style: GoogleFonts.manrope(
                color: t.textMuted, fontSize: 13, height: 1.5),
            textAlign: TextAlign.center),
      ]),
    );
  }
}
