import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../services/recetario_service.dart';
import '../widgets/docya_snackbar.dart';
import '../widgets/pro_ui.dart';
import 'recetario_certificado_screen.dart';
import 'recetario_receta_screen.dart';

enum RecetarioPacientesMode { browse, receta, certificado }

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
      DocYaSnackbar.show(
        context,
        title: 'Pacientes',
        message: e.toString().replaceFirst('Exception: ', ''),
        type: SnackType.error,
      );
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
      query: _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(),
    );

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
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => RecetarioRecetaScreen(paciente: paciente),
        ),
      );
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RecetarioCertificadoScreen(paciente: paciente),
      ),
    );
  }

  String _title() {
    switch (widget.mode) {
      case RecetarioPacientesMode.receta:
        return 'Elegi paciente';
      case RecetarioPacientesMode.certificado:
        return 'Paciente para certificado';
      case RecetarioPacientesMode.browse:
        return 'Mis pacientes';
    }
  }

  String _subtitle() {
    switch (widget.mode) {
      case RecetarioPacientesMode.receta:
        return 'Selecciona un paciente para emitir una nueva receta.';
      case RecetarioPacientesMode.certificado:
        return 'Selecciona un paciente para emitir un certificado.';
      case RecetarioPacientesMode.browse:
        return 'Gestiona tu base de pacientes del recetario desde la app.';
    }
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
          _title(),
          style: GoogleFonts.manrope(fontWeight: FontWeight.w800),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: ProPalette.secondary,
        foregroundColor: const Color(0xFF032229),
        onPressed: _openForm,
        icon: const Icon(PhosphorIconsRegular.plus),
        label: Text(
          widget.mode == RecetarioPacientesMode.certificado
              ? 'Agregar paciente'
              : 'Nuevo paciente',
        ),
      ),
      body: ProBackground(
        child: SafeArea(
          child: RefreshIndicator(
            color: ProPalette.primary,
            backgroundColor: ProPalette.bgSurface,
            onRefresh: () => _loadPacientes(
              query: _searchCtrl.text.trim().isEmpty
                  ? null
                  : _searchCtrl.text.trim(),
            ),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
              children: [
                ProHeroCard(
                  icon: PhosphorIconsRegular.usersThree,
                  eyebrow: 'Recetario',
                  title: _title(),
                  subtitle: _subtitle(),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: _searchCtrl,
                  onChanged: _onSearchChanged,
                  style: GoogleFonts.manrope(color: ProPalette.textMain),
                  decoration: InputDecoration(
                    hintText: 'Buscar por nombre o documento',
                    hintStyle: GoogleFonts.manrope(
                      color: ProPalette.textMuted.withValues(alpha: 0.72),
                    ),
                    prefixIcon: const Icon(
                      PhosphorIconsRegular.magnifyingGlass,
                      color: ProPalette.textMuted,
                    ),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.05),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: const BorderSide(color: ProPalette.primary),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 72),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: ProPalette.primary,
                      ),
                    ),
                  )
                else if (_pacientes.isEmpty)
                  const ProEmptyState(
                    icon: PhosphorIconsRegular.userCircleDashed,
                    title: 'Todavia no hay pacientes',
                    subtitle:
                        'Crea tu primer paciente para comenzar a emitir recetas y certificados desde la app.',
                  )
                else
                  ..._pacientes.map(
                    (paciente) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _PacienteCard(
                        paciente: paciente,
                        mode: widget.mode,
                        onTap: () => _handlePacienteTap(paciente),
                        onEdit: widget.mode == RecetarioPacientesMode.browse
                            ? () => _openForm(paciente)
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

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
    final actionLabel = switch (mode) {
      RecetarioPacientesMode.browse => 'Editar',
      RecetarioPacientesMode.receta => 'Nueva receta',
      RecetarioPacientesMode.certificado => 'Certificado',
    };

    return ProGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 46,
                width: 46,
                decoration: BoxDecoration(
                  color: ProPalette.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: Text(
                  paciente.fullName.isEmpty
                      ? 'P'
                      : paciente.fullName[0].toUpperCase(),
                  style: GoogleFonts.manrope(
                    color: ProPalette.primary,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      paciente.fullName,
                      style: GoogleFonts.manrope(
                        color: ProPalette.textMain,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      paciente.shortDocument,
                      style: GoogleFonts.manrope(
                        color: ProPalette.textMuted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              if (onEdit != null)
                IconButton(
                  onPressed: onEdit,
                  icon: const Icon(
                    PhosphorIconsRegular.pencilSimple,
                    color: ProPalette.textMuted,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _InfoChip(label: paciente.sexo),
              if ((paciente.fechaNacimiento ?? '').isNotEmpty)
                _InfoChip(label: 'Nac. ${paciente.fechaNacimiento!}'),
              if ((paciente.cuil ?? '').isNotEmpty)
                _InfoChip(label: 'CUIL ${paciente.cuil!}'),
              if ((paciente.obraSocial ?? '').isNotEmpty)
                _InfoChip(label: paciente.obraSocial!),
              if ((paciente.telefono ?? '').isNotEmpty)
                _InfoChip(label: paciente.telefono!),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onTap,
              icon: const Icon(PhosphorIconsRegular.arrowRight),
              label: Text(actionLabel),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final String label;

  const _InfoChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Text(
        label,
        style: GoogleFonts.manrope(
          color: ProPalette.textMuted,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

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
  String _sexo = 'X';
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
    _fechaNacimientoCtrl =
        TextEditingController(text: p?.fechaNacimiento ?? '');
    _observacionesCtrl = TextEditingController(text: p?.observaciones ?? '');
    _tipoDocumento = p?.tipoDocumento ?? 'DNI';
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
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      late final RecetarioPaciente saved;
      if (widget.paciente == null) {
        saved = await RecetarioService.instance.crearPaciente(
          nombre: _nombreCtrl.text.trim(),
          apellido: _apellidoCtrl.text.trim(),
          tipoDocumento: _tipoDocumento,
          nroDocumento: _documentoCtrl.text.trim(),
          sexo: _sexo,
          telefono: _telefonoCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
          obraSocial: _obraCtrl.text.trim(),
          plan: _planCtrl.text.trim(),
          nroCredencial: _credencialCtrl.text.trim(),
          cuil: _cuilCtrl.text.trim(),
          fechaNacimiento: _fechaNacimientoCtrl.text.trim(),
          observaciones: _observacionesCtrl.text.trim(),
        );
      } else {
        saved = await RecetarioService.instance.actualizarPaciente(
          id: widget.paciente!.id,
          nombre: _nombreCtrl.text.trim(),
          apellido: _apellidoCtrl.text.trim(),
          tipoDocumento: _tipoDocumento,
          nroDocumento: _documentoCtrl.text.trim(),
          sexo: _sexo,
          telefono: _telefonoCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
          obraSocial: _obraCtrl.text.trim(),
          plan: _planCtrl.text.trim(),
          nroCredencial: _credencialCtrl.text.trim(),
          cuil: _cuilCtrl.text.trim(),
          fechaNacimiento: _fechaNacimientoCtrl.text.trim(),
          observaciones: _observacionesCtrl.text.trim(),
          pacienteUuid: widget.paciente?.pacienteUuid,
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      DocYaSnackbar.show(
        context,
        title: 'Paciente',
        message: e.toString().replaceFirst('Exception: ', ''),
        type: SnackType.error,
      );
    }
  }

  InputDecoration _input(String label) {
    return InputDecoration(labelText: label);
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 24, 16, viewInsets + 16),
      child: ProGlassCard(
        borderRadius: BorderRadius.circular(28),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.paciente == null
                      ? 'Nuevo paciente'
                      : 'Editar paciente',
                  style: GoogleFonts.manrope(
                    color: ProPalette.textMain,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _nombreCtrl,
                  decoration: _input('Nombre'),
                  validator: (value) =>
                      (value ?? '').trim().isEmpty ? 'Ingresa el nombre' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _apellidoCtrl,
                  decoration: _input('Apellido'),
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? 'Ingresa el apellido'
                      : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _tipoDocumento,
                        dropdownColor: ProPalette.bgSurface,
                        decoration: _input('Tipo doc.'),
                        items: const ['DNI', 'CI', 'Pasaporte', 'LC', 'LE']
                            .map(
                              (item) => DropdownMenuItem(
                                value: item,
                                child: Text(item),
                              ),
                            )
                            .toList(),
                        onChanged: (value) =>
                            setState(() => _tipoDocumento = value ?? 'DNI'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _documentoCtrl,
                        decoration: _input('Numero'),
                        validator: (value) => (value ?? '').trim().isEmpty
                            ? 'Ingresa el documento'
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _cuilCtrl,
                  decoration: _input('CUIL'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _fechaNacimientoCtrl,
                  decoration: _input('Fecha de nac. (YYYY-MM-DD)'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _sexo,
                  dropdownColor: ProPalette.bgSurface,
                  decoration: _input('Sexo'),
                  items: const ['M', 'F', 'X']
                      .map(
                        (item) =>
                            DropdownMenuItem(value: item, child: Text(item)),
                      )
                      .toList(),
                  onChanged: (value) => setState(() => _sexo = value ?? 'X'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _telefonoCtrl,
                  decoration: _input('Telefono'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _emailCtrl,
                  decoration: _input('Email'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _obraCtrl,
                  decoration: _input('Obra social'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _planCtrl,
                        decoration: _input('Plan'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _credencialCtrl,
                        decoration: _input('Credencial'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _observacionesCtrl,
                  maxLines: 3,
                  decoration: _input('Observaciones'),
                ),
                const SizedBox(height: 20),
                ProPrimaryButton(
                  icon: PhosphorIconsRegular.floppyDisk,
                  label: _saving ? 'Guardando...' : 'Guardar paciente',
                  busy: _saving,
                  onTap: _saving ? null : _save,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
