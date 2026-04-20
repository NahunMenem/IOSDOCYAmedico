import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/recetario_service.dart';
import '../widgets/docya_snackbar.dart';
import '../widgets/pro_ui.dart';

class RecetarioRecetaScreen extends StatefulWidget {
  final RecetarioPaciente paciente;

  const RecetarioRecetaScreen({
    super.key,
    required this.paciente,
  });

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

  final List<Map<String, String>> _medicamentos = [];
  final List<RecetarioMedicamento> _sugerencias = [];
  Timer? _debounce;

  bool _saving = false;
  bool _searching = false;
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
    _diagnosticoCtrl.dispose();
    _obraCtrl.dispose();
    _planCtrl.dispose();
    _credencialCtrl.dispose();
    _medCtrl.dispose();
    _indicacionesCtrl.dispose();
    _cantidadCtrl.dispose();
    _medFocus.dispose();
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
        DocYaSnackbar.show(
          context,
          title: 'Medicamentos',
          message: e.toString().replaceFirst('Exception: ', ''),
          type: SnackType.error,
        );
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

  void _addMedication() {
    if (_medCtrl.text.trim().isEmpty || _indicacionesCtrl.text.trim().isEmpty) {
      DocYaSnackbar.show(
        context,
        title: 'Receta',
        message: 'Completa medicamento e indicaciones.',
        type: SnackType.warning,
      );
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
      DocYaSnackbar.show(
        context,
        title: 'Receta',
        message: 'Agrega al menos un medicamento.',
        type: SnackType.warning,
      );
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

      final ok = await launchUrl(
        Uri.parse(result.htmlUrl),
        mode: LaunchMode.externalApplication,
      );
      if (!ok) {
        throw Exception('No se pudo abrir la receta generada.');
      }

      if (!mounted) return;
      setState(() => _saving = false);
      DocYaSnackbar.show(
        context,
        title: 'Receta emitida',
        message: 'La receta ya esta disponible para revisar.',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      DocYaSnackbar.show(
        context,
        title: 'Receta',
        message: e.toString().replaceFirst('Exception: ', ''),
        type: SnackType.error,
      );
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
          'Nueva Receta',
          style: GoogleFonts.manrope(fontWeight: FontWeight.w800),
        ),
      ),
      body: ProBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 34),
            children: [
              ProHeroCard(
                icon: PhosphorIconsRegular.prescription,
                eyebrow: 'Paciente',
                title: widget.paciente.fullName,
                subtitle:
                    'Documento ${widget.paciente.shortDocument}. Completa diagnostico y medicamentos para emitir la receta.',
              ),
              const SizedBox(height: 18),
              ProGlassCard(
                child: Column(
                  children: [
                    TextField(
                      controller: _diagnosticoCtrl,
                      style: GoogleFonts.manrope(color: ProPalette.textMain),
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Diagnostico',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _obraCtrl,
                            style: GoogleFonts.manrope(
                              color: ProPalette.textMain,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Obra social',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _planCtrl,
                            style: GoogleFonts.manrope(
                              color: ProPalette.textMain,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Plan',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _credencialCtrl,
                      style: GoogleFonts.manrope(color: ProPalette.textMain),
                      decoration: const InputDecoration(
                        labelText: 'Nro. credencial',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              ProGlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Agregar medicamento',
                      style: GoogleFonts.manrope(
                        color: ProPalette.textMain,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _medCtrl,
                      focusNode: _medFocus,
                      onChanged: _searchMedication,
                      style: GoogleFonts.manrope(color: ProPalette.textMain),
                      decoration: InputDecoration(
                        labelText: 'Medicamento',
                        suffixIcon: _searching
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: ProPalette.primary,
                                  ),
                                ),
                              )
                            : null,
                      ),
                    ),
                    if (_sugerencias.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      ..._sugerencias.take(4).map(
                            (item) => ListTile(
                              onTap: () => _pickMedication(item),
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                item.nombreComercial,
                                style: GoogleFonts.manrope(
                                  color: ProPalette.textMain,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                item.principioActivo,
                                style: GoogleFonts.manrope(
                                  color: ProPalette.textMuted,
                                ),
                              ),
                            ),
                          ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        SizedBox(
                          width: 90,
                          child: TextField(
                            controller: _cantidadCtrl,
                            keyboardType: TextInputType.number,
                            style:
                                GoogleFonts.manrope(color: ProPalette.textMain),
                            decoration: const InputDecoration(
                              labelText: 'Cant.',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _indicacionesCtrl,
                            maxLines: 2,
                            style: GoogleFonts.manrope(
                              color: ProPalette.textMain,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Indicaciones',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _addMedication,
                        icon: const Icon(PhosphorIconsRegular.plus),
                        label: const Text('Agregar a la receta'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (_medicamentos.isNotEmpty)
                ProGlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Medicacion cargada',
                        style: GoogleFonts.manrope(
                          color: ProPalette.textMain,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ..._medicamentos.asMap().entries.map((entry) {
                        final index = entry.key;
                        final med = entry.value;
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            med['nombre'] ?? '-',
                            style: GoogleFonts.manrope(
                              color: ProPalette.textMain,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            med['indicaciones'] ?? '',
                            style: GoogleFonts.manrope(
                              color: ProPalette.textMuted,
                            ),
                          ),
                          trailing: IconButton(
                            onPressed: () {
                              setState(() => _medicamentos.removeAt(index));
                            },
                            icon: const Icon(
                              PhosphorIconsRegular.trash,
                              color: Colors.redAccent,
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              const SizedBox(height: 18),
              ProPrimaryButton(
                icon: PhosphorIconsRegular.paperPlaneTilt,
                label: _saving ? 'Emitiendo receta...' : 'Emitir receta',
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
