import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/recetario_service.dart';
import '../widgets/docya_snackbar.dart';

class RecetaScreen extends StatefulWidget {
  final int consultaId;
  final int medicoId;
  final String pacienteUuid;
  final String pacienteNombre;
  final String pacienteDetalle;

  const RecetaScreen({
    super.key,
    required this.consultaId,
    required this.medicoId,
    required this.pacienteUuid,
    required this.pacienteNombre,
    this.pacienteDetalle = '',
  });

  @override
  State<RecetaScreen> createState() => _RecetaScreenState();
}

class _RecetaScreenState extends State<RecetaScreen> {
  final _diagnosticoCtrl = TextEditingController();
  final _obraSocialCtrl = TextEditingController();
  final _planCtrl = TextEditingController();
  final _credencialCtrl = TextEditingController();
  final _nombreCtrl = TextEditingController();
  final _dosisCtrl = TextEditingController();
  final _frecuenciaCtrl = TextEditingController();
  final _duracionCtrl = TextEditingController();
  final _nombreFocusNode = FocusNode();
  final _diagnosticoFocusNode = FocusNode();

  final List<Map<String, String>> _medicamentos = [];
  final List<RecetarioMedicamento> _sugerenciasMedicamentos = [];
  final List<RecetarioDiagnostico> _sugerenciasDiagnosticos = [];
  bool _generando = false;
  bool _cargandoPaciente = true;
  bool _buscandoMedicamentos = false;
  bool _buscandoDiagnosticos = false;
  String _pacienteDetalle = '';
  String _pacienteNombre = '';
  Timer? _busquedaDebounce;
  Timer? _diagnosticoDebounce;
  RecetarioMedicamento? _medicamentoSeleccionado;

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
    _precargarPaciente();
  }

  @override
  void dispose() {
    _diagnosticoCtrl.dispose();
    _obraSocialCtrl.dispose();
    _planCtrl.dispose();
    _credencialCtrl.dispose();
    _nombreCtrl.dispose();
    _dosisCtrl.dispose();
    _frecuenciaCtrl.dispose();
    _duracionCtrl.dispose();
    _nombreFocusNode.dispose();
    _diagnosticoFocusNode.dispose();
    _busquedaDebounce?.cancel();
    _diagnosticoDebounce?.cancel();
    super.dispose();
  }

  Future<void> _precargarPaciente() async {
    try {
      final perfil = await RecetarioService.instance
          .getPacienteDesdeConsulta(widget.pacienteUuid);
      if (!mounted) return;
      setState(() {
        _pacienteNombre = widget.pacienteNombre.trim().isNotEmpty
            ? widget.pacienteNombre.trim()
            : [perfil.nombre, perfil.apellido]
                .where((part) => part.trim().isNotEmpty)
                .join(' ')
                .trim();
        if (_obraSocialCtrl.text.trim().isEmpty &&
            (perfil.obraSocial ?? '').trim().isNotEmpty) {
          _obraSocialCtrl.text = perfil.obraSocial!.trim();
        }
        if (_planCtrl.text.trim().isEmpty &&
            (perfil.plan ?? '').trim().isNotEmpty) {
          _planCtrl.text = perfil.plan!.trim();
        }
        if (_credencialCtrl.text.trim().isEmpty &&
            (perfil.nroCredencial ?? '').trim().isNotEmpty) {
          _credencialCtrl.text = perfil.nroCredencial!.trim();
        }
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

  void _buscarMedicamentos(String query) {
    _busquedaDebounce?.cancel();
    final cleaned = query.trim();
    final sigueSiendoElMismo = _medicamentoSeleccionado != null &&
        cleaned.toLowerCase() ==
            _medicamentoSeleccionado!.nombreComercial.toLowerCase();
    if (!sigueSiendoElMismo) {
      _medicamentoSeleccionado = null;
    }

    if (cleaned.length < 2) {
      setState(() {
        _buscandoMedicamentos = false;
        _sugerenciasMedicamentos.clear();
      });
      return;
    }

    _busquedaDebounce = Timer(const Duration(milliseconds: 320), () async {
      if (!mounted) return;
      setState(() => _buscandoMedicamentos = true);
      try {
        final resultados =
            await RecetarioService.instance.buscarMedicamentos(cleaned);
        if (!mounted || _nombreCtrl.text.trim() != cleaned) return;
        setState(() {
          _sugerenciasMedicamentos
            ..clear()
            ..addAll(resultados);
        });
      } catch (e) {
        if (!mounted) return;
        _showSnack(
          'Vademecum no disponible',
          e.toString(),
          SnackType.warning,
        );
      } finally {
        if (mounted) {
          setState(() => _buscandoMedicamentos = false);
        }
      }
    });
  }

  void _seleccionarMedicamento(RecetarioMedicamento medicamento) {
    setState(() {
      _medicamentoSeleccionado = medicamento;
      _nombreCtrl.text = medicamento.nombreComercial;
      _sugerenciasMedicamentos.clear();
    });
    _nombreCtrl.selection =
        TextSelection.collapsed(offset: _nombreCtrl.text.length);
    _nombreFocusNode.unfocus();
  }

  void _buscarDiagnosticos(String query) {
    _diagnosticoDebounce?.cancel();
    final cleaned = query.trim();
    if (cleaned.length < 3) {
      setState(() {
        _buscandoDiagnosticos = false;
        _sugerenciasDiagnosticos.clear();
      });
      return;
    }

    _diagnosticoDebounce = Timer(const Duration(milliseconds: 300), () async {
      if (!mounted) return;
      setState(() => _buscandoDiagnosticos = true);
      try {
        final resultados =
            await RecetarioService.instance.buscarDiagnosticos(cleaned);
        if (!mounted || _diagnosticoCtrl.text.trim() != cleaned) return;
        setState(() {
          _sugerenciasDiagnosticos
            ..clear()
            ..addAll(resultados);
        });
      } catch (e) {
        if (!mounted) return;
        _showSnack(
          'Diagnosticos RCTA',
          e.toString(),
          SnackType.warning,
        );
      } finally {
        if (mounted) {
          setState(() => _buscandoDiagnosticos = false);
        }
      }
    });
  }

  void _seleccionarDiagnostico(RecetarioDiagnostico diagnostico) {
    setState(() {
      _diagnosticoCtrl.text = diagnostico.display;
      _sugerenciasDiagnosticos.clear();
    });
    _diagnosticoCtrl.selection =
        TextSelection.collapsed(offset: _diagnosticoCtrl.text.length);
    _diagnosticoFocusNode.unfocus();
  }

  void _agregarMedicamento() {
    if (_nombreCtrl.text.isEmpty ||
        _dosisCtrl.text.isEmpty ||
        _frecuenciaCtrl.text.isEmpty ||
        _duracionCtrl.text.isEmpty) {
      _showSnack(
        'Campos incompletos',
        'Completa todos los datos del medicamento antes de agregarlo.',
        SnackType.warning,
      );
      return;
    }

    setState(() {
      _medicamentos.add({
        'nombre': _nombreCtrl.text.trim(),
        'dosis': _dosisCtrl.text.trim(),
        'frecuencia': _frecuenciaCtrl.text.trim(),
        'duracion': _duracionCtrl.text.trim(),
        'principio_activo': _medicamentoSeleccionado?.principioActivo ?? '',
        'concentracion': _medicamentoSeleccionado?.concentracion ?? '',
        'presentacion': _medicamentoSeleccionado?.presentacion ?? '',
        'laboratorio': _medicamentoSeleccionado?.laboratorio ?? '',
        'categoria': _medicamentoSeleccionado?.categoria ?? '',
        'codigo_alfabeta': _medicamentoSeleccionado?.codigoAlfabeta ?? '',
        'regNo': _medicamentoSeleccionado?.regNo ?? '',
        'nombre_comercial': _medicamentoSeleccionado?.nombreComercial ?? '',
        'nombreProducto': _medicamentoSeleccionado?.nombreProducto ?? '',
        'nombreDroga': _medicamentoSeleccionado?.nombreDroga ?? '',
        'forma_farmaceutica': _medicamentoSeleccionado?.forma ?? '',
        'requiereDuplicado':
            (_medicamentoSeleccionado?.requiereDuplicado ?? false).toString(),
        'requiere_receta':
            (_medicamentoSeleccionado?.requiereReceta ?? true).toString(),
        'cobertura_pct':
            _medicamentoSeleccionado?.coberturaPct?.toStringAsFixed(0) ?? '',
        'importe_afiliado':
            _medicamentoSeleccionado?.importeAfiliado?.toStringAsFixed(0) ?? '',
        'alertas': (_medicamentoSeleccionado?.alertas ?? const []).join(' | '),
      });
      _nombreCtrl.clear();
      _dosisCtrl.clear();
      _frecuenciaCtrl.clear();
      _duracionCtrl.clear();
      _medicamentoSeleccionado = null;
      _sugerenciasMedicamentos.clear();
    });
  }

  Future<void> _abrirRecetaDigital() async {
    if (_diagnosticoCtrl.text.trim().isEmpty || _medicamentos.isEmpty) {
      _showSnack(
        'Falta informacion',
        'Agrega un diagnostico y al menos un medicamento.',
        SnackType.warning,
      );
      return;
    }

    setState(() => _generando = true);

    try {
      final resultado =
          await RecetarioService.instance.emitirRecetaDesdeConsulta(
        pacienteUuid: widget.pacienteUuid,
        consultaId: widget.consultaId,
        diagnostico: _diagnosticoCtrl.text.trim(),
        obraSocial: _obraSocialCtrl.text.trim(),
        plan: _planCtrl.text.trim(),
        nroCredencial: _credencialCtrl.text.trim(),
        medicamentos: _medicamentos,
      );

      if (mounted) {
        _showSnack(
          'Receta generada',
          'La receta digital ya esta lista para abrir.',
          SnackType.success,
        );
      }

      await Future<void>.delayed(const Duration(milliseconds: 450));

      final uri = Uri.parse(resultado.htmlUrl);
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened) {
        throw Exception('No se pudo abrir la receta digital.');
      }
    } catch (e) {
      if (mounted) {
        _showSnack(
          'Error',
          'Hubo un problema al generar la receta: $e',
          SnackType.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _generando = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          'Receta Medica',
          style: GoogleFonts.manrope(fontWeight: FontWeight.w700),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: _textMain,
      ),
      body: Container(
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
              top: -80,
              right: -30,
              child: _ambientGlow(_primary.withOpacity(0.16), 220),
            ),
            Positioned(
              bottom: -120,
              left: -60,
              child: _ambientGlow(_accent.withOpacity(0.10), 260),
            ),
            SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _heroCard()
                        .animate()
                        .fadeIn(duration: 350.ms)
                        .slideY(begin: 0.08),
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
                                ? 'Completa la cobertura y el diagnostico antes de emitir la receta.'
                                : 'Completa la cobertura y el diagnostico antes de emitir la receta. $_pacienteDetalle.',
                          ),
                          const SizedBox(height: 18),
                          _inputField(
                            _obraSocialCtrl,
                            'Obra social',
                            'Ej: OSDE / Swiss Medical / PAMI',
                          ),
                          const SizedBox(height: 12),
                          _inputField(
                            _planCtrl,
                            'Plan',
                            'Ej: 210 / PMO / Oro',
                          ),
                          const SizedBox(height: 12),
                          _inputField(
                            _credencialCtrl,
                            'Numero de credencial',
                            'Ej: 456789123',
                          ),
                          const SizedBox(height: 12),
                          _inputField(
                            _diagnosticoCtrl,
                            'Diagnostico',
                            'Ej: Faringitis aguda',
                            maxLines: 3,
                            focusNode: _diagnosticoFocusNode,
                            onChanged: _buscarDiagnosticos,
                            suffixIcon: _buscandoDiagnosticos
                                ? Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: SizedBox(
                                      height: 18,
                                      width: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: _primary,
                                      ),
                                    ),
                                  )
                                : null,
                          ),
                          if (_sugerenciasDiagnosticos.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            _diagnosticosCard(),
                          ],
                        ],
                      ),
                    ).animate().fadeIn(duration: 420.ms).slideY(begin: 0.1),
                    const SizedBox(height: 18),
                    _glassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _sectionHeader(
                                  icon: PhosphorIconsRegular.pill,
                                  eyebrow: 'Farmacia',
                                  title: 'Medicacion indicada',
                                  subtitle:
                                      'Busca por marca o principio activo en el catalogo oficial QBI2.',
                                ),
                              ),
                              const SizedBox(width: 10),
                              _statusPill(),
                            ],
                          ),
                          const SizedBox(height: 18),
                          _inputField(
                            _nombreCtrl,
                            'Medicamento',
                            'Ej: Amoxicilina, Tafirol, Losartan',
                            focusNode: _nombreFocusNode,
                            onChanged: _buscarMedicamentos,
                            suffixIcon: _buscandoMedicamentos
                                ? Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: SizedBox(
                                      height: 18,
                                      width: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: _primary,
                                      ),
                                    ),
                                  )
                                : (_nombreCtrl.text.isNotEmpty
                                    ? IconButton(
                                        onPressed: () {
                                          setState(() {
                                            _nombreCtrl.clear();
                                            _medicamentoSeleccionado = null;
                                            _sugerenciasMedicamentos.clear();
                                          });
                                        },
                                        icon: Icon(
                                          PhosphorIconsRegular.xCircle,
                                          color: _textMuted,
                                          size: 18,
                                        ),
                                      )
                                    : null),
                          ),
                          if (_medicamentoSeleccionado != null) ...[
                            const SizedBox(height: 10),
                            _medicamentoSeleccionadoCard(
                                _medicamentoSeleccionado!),
                          ],
                          if (_sugerenciasMedicamentos.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            _sugerenciasCard(),
                          ],
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _inputField(
                                  _dosisCtrl,
                                  'Dosis',
                                  '1 comprimido',
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _inputField(
                                  _frecuenciaCtrl,
                                  'Frecuencia',
                                  'Cada 8 hs',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _inputField(
                            _duracionCtrl,
                            'Duracion',
                            'Ej: Por 7 dias',
                          ),
                          const SizedBox(height: 14),
                          _ghostActionButton(
                            icon: PhosphorIconsRegular.plusCircle,
                            label: 'Agregar medicamento',
                            expand: true,
                            onTap: _agregarMedicamento,
                          ),
                          const SizedBox(height: 16),
                          if (_medicamentos.isEmpty)
                            _emptyState(
                              icon: PhosphorIconsRegular.firstAidKit,
                              title: 'Todavia no hay medicacion cargada',
                              subtitle:
                                  'Cada item agregado aparecera aca con acceso rapido para editar el plan.',
                            )
                          else
                            ..._medicamentos.map(_medicamentoTile),
                        ],
                      ),
                    ).animate().fadeIn(duration: 500.ms).slideY(begin: 0.12),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(18, 10, 18, 18),
        child: _footerAction(),
      ),
    );
  }

  Widget _heroCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          colors: [
            _secondary.withOpacity(0.85),
            const Color(0xFF0A232D),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.24),
            blurRadius: 24,
            offset: const Offset(0, 14),
          ),
        ],
        border: Border.all(color: Colors.white.withOpacity(0.10)),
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
            child: const Icon(
              PhosphorIconsRegular.notePencil,
              color: Color(0xFF032229),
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
                  'Indicacion farmacologica',
                  style: GoogleFonts.manrope(
                    color: _textMain,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Diseñada con el mismo lenguaje visual de la atencion en domicilio.',
                  style: GoogleFonts.manrope(
                    color: _textMuted.withOpacity(0.92),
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

  Widget _footerAction() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.07),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(0.10)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'La receta se emitira con los datos cargados en esta pantalla.',
                style: GoogleFonts.manrope(
                  color: _textMuted,
                  fontSize: 12.8,
                ),
              ),
              const SizedBox(height: 12),
              _primaryButton(
                icon: PhosphorIconsRegular.arrowSquareOut,
                label: (_generando || _cargandoPaciente)
                    ? 'Generando receta...'
                    : 'Ver receta digital',
                busy: _generando || _cargandoPaciente,
                onTap: (_generando || _cargandoPaciente)
                    ? null
                    : _abrirRecetaDigital,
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
            color: _primary.withOpacity(0.14),
            border: Border.all(color: _primary.withOpacity(0.24)),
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
    FocusNode? focusNode,
    ValueChanged<String>? onChanged,
    Widget? suffixIcon,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      style: GoogleFonts.manrope(color: _textMain),
      cursorColor: _accent,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        hintStyle: GoogleFonts.manrope(color: _textMuted.withOpacity(0.55)),
        labelStyle: GoogleFonts.manrope(color: _textMuted),
        filled: true,
        fillColor: Colors.white.withOpacity(0.05),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.08)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: _primary, width: 1.6),
        ),
        suffixIcon: suffixIcon,
      ),
      focusNode: focusNode,
      onChanged: onChanged,
    );
  }

  Widget _statusPill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: _primary.withOpacity(0.08),
        border: Border.all(color: _primary.withOpacity(0.20)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _buscandoMedicamentos
                ? PhosphorIconsRegular.spinnerGap
                : PhosphorIconsRegular.firstAidKit,
            color: _primary,
            size: 16,
          ),
          const SizedBox(width: 8),
          Text(
            _buscandoMedicamentos ? 'Buscando...' : 'Vademecum',
            style: GoogleFonts.manrope(
              color: _primary,
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
            ),
          ),
        ],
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
            color: Colors.white.withOpacity(0.07),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withOpacity(0.10)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.14),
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

  Widget _medicamentoTile(Map<String, String> m) {
    final metadata = [
      m['principio_activo'],
      m['concentracion'],
      m['presentacion'],
      m['laboratorio'],
    ].where((item) => (item ?? '').trim().isNotEmpty).join(' · ');

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.045),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 42,
            width: 42,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: _secondary.withOpacity(0.12),
            ),
            child: Icon(
              PhosphorIconsRegular.pill,
              color: _primary,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m['nombre'] ?? '',
                  style: GoogleFonts.manrope(
                    color: _textMain,
                    fontWeight: FontWeight.w700,
                    fontSize: 15.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${m['dosis']}, ${m['frecuencia']}, ${m['duracion']}',
                  style: GoogleFonts.manrope(
                    color: _textMuted,
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
                if (metadata.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    metadata,
                    style: GoogleFonts.manrope(
                      color: _textMuted.withOpacity(0.86),
                      fontSize: 12,
                      height: 1.3,
                    ),
                  ),
                ],
                if ((m['alertas'] ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _infoChip(
                        PhosphorIconsRegular.warningCircle,
                        'Alertas',
                        tone: const Color(0xFFF59E0B),
                      ),
                    ],
                  ),
                ] else if ((m['requiere_receta'] ?? 'true') == 'false' ||
                    (m['cobertura_pct'] ?? '').isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if ((m['requiere_receta'] ?? 'true') == 'false')
                        _infoChip(
                          PhosphorIconsRegular.sealCheck,
                          'OTC',
                          tone: const Color(0xFF34D399),
                        ),
                      if ((m['cobertura_pct'] ?? '').isNotEmpty)
                        _infoChip(
                          PhosphorIconsRegular.percent,
                          '${m['cobertura_pct']}% cobertura',
                          tone: _primary,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            onPressed: () => setState(() => _medicamentos.remove(m)),
            icon: const Icon(
              PhosphorIconsRegular.trash,
              color: Colors.redAccent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sugerenciasCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        children: _sugerenciasMedicamentos.map((medicamento) {
          final detalle = [
            medicamento.principioActivo,
            medicamento.forma,
            medicamento.concentracion,
            medicamento.presentacion,
            medicamento.laboratorio,
          ].where((item) => (item ?? '').trim().isNotEmpty).join(' · ');

          return InkWell(
            onTap: () => _seleccionarMedicamento(medicamento),
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 38,
                    width: 38,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: _primary.withOpacity(0.12),
                    ),
                    child: Icon(
                      PhosphorIconsRegular.pill,
                      color: _primary,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          medicamento.nombreComercial,
                          style: GoogleFonts.manrope(
                            color: _textMain,
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                          ),
                        ),
                        if (detalle.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            detalle,
                            style: GoogleFonts.manrope(
                              color: _textMuted,
                              fontSize: 12.4,
                              height: 1.3,
                            ),
                          ),
                        ],
                        if (medicamento.regNo != null ||
                            medicamento.tieneCobertura ||
                            medicamento.requiereAprobacion ||
                            (medicamento.descuento ?? 0) > 0 ||
                            medicamento.alertas.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (medicamento.regNo != null)
                                _infoChip(
                                  PhosphorIconsRegular.sealCheck,
                                  'QBI2 · Reg. N° ${medicamento.regNo}',
                                  tone: _primary,
                                ),
                              if (medicamento.tieneCobertura)
                                _infoChip(
                                  PhosphorIconsRegular.shieldCheck,
                                  'Cobertura',
                                  tone: const Color(0xFF34D399),
                                ),
                              if ((medicamento.descuento ?? 0) > 0)
                                _infoChip(
                                  PhosphorIconsRegular.percent,
                                  'Descuento ${medicamento.descuento!.toStringAsFixed(0)}%',
                                  tone: const Color(0xFF34D399),
                                ),
                              if (medicamento.requiereAprobacion)
                                _infoChip(
                                  PhosphorIconsRegular.warningCircle,
                                  'Requiere aprobacion',
                                  tone: const Color(0xFFF59E0B),
                                ),
                              if (medicamento.alertas.isNotEmpty)
                                _infoChip(
                                  PhosphorIconsRegular.warningCircle,
                                  medicamento.alertas.join(' · '),
                                  tone: const Color(0xFFF59E0B),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _diagnosticosCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        children: _sugerenciasDiagnosticos.map((diagnostico) {
          return InkWell(
            onTap: () => _seleccionarDiagnostico(diagnostico),
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 38,
                    width: 38,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: _primary.withOpacity(0.12),
                    ),
                    child: Icon(
                      PhosphorIconsRegular.stethoscope,
                      color: _primary,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (diagnostico.codigo.isNotEmpty)
                          Text(
                            diagnostico.codigo,
                            style: GoogleFonts.manrope(
                              color: _primary,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        Text(
                          diagnostico.descripcion,
                          style: GoogleFonts.manrope(
                            color: _textMain,
                            fontWeight: FontWeight.w700,
                            fontSize: 14.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _medicamentoSeleccionadoCard(RecetarioMedicamento medicamento) {
    final detalle = [
      medicamento.principioActivo,
      medicamento.forma,
      medicamento.concentracion,
      medicamento.presentacion,
      medicamento.laboratorio,
    ].where((item) => (item ?? '').trim().isNotEmpty).join(' · ');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: _primary.withOpacity(0.08),
        border: Border.all(color: _primary.withOpacity(0.20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                PhosphorIconsRegular.checkCircle,
                color: _primary,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Medicamento seleccionado del vademecum',
                  style: GoogleFonts.manrope(
                    color: _textMain,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ],
          ),
          if (detalle.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              detalle,
              style: GoogleFonts.manrope(
                color: _textMuted,
                fontSize: 12.6,
                height: 1.35,
              ),
            ),
          ],
          if (medicamento.regNo != null ||
              medicamento.tieneCobertura ||
              medicamento.requiereAprobacion ||
              (medicamento.descuento ?? 0) > 0 ||
              medicamento.alertas.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (medicamento.regNo != null)
                  _infoChip(
                    PhosphorIconsRegular.sealCheck,
                    'QBI2 · Reg. N° ${medicamento.regNo}',
                    tone: _primary,
                  ),
                if (medicamento.tieneCobertura)
                  _infoChip(
                    PhosphorIconsRegular.shieldCheck,
                    'Cobertura',
                    tone: const Color(0xFF34D399),
                  ),
                if ((medicamento.descuento ?? 0) > 0)
                  _infoChip(
                    PhosphorIconsRegular.percent,
                    'Descuento ${medicamento.descuento!.toStringAsFixed(0)}%',
                    tone: const Color(0xFF34D399),
                  ),
                if (medicamento.requiereAprobacion)
                  _infoChip(
                    PhosphorIconsRegular.warningCircle,
                    'Requiere aprobacion',
                    tone: const Color(0xFFF59E0B),
                  ),
                if (medicamento.alertas.isNotEmpty)
                  _infoChip(
                    PhosphorIconsRegular.warningCircle,
                    medicamento.alertas.join(' · '),
                    tone: const Color(0xFFF59E0B),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _infoChip(IconData icon, String label, {required Color tone}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: tone.withOpacity(0.12),
        border: Border.all(color: tone.withOpacity(0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: tone),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.manrope(
              color: tone,
              fontSize: 11.6,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _ghostActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool expand = false,
  }) {
    final child = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: Colors.white.withOpacity(0.04),
          border: Border.all(color: _primary.withOpacity(0.22)),
        ),
        child: Row(
          mainAxisAlignment:
              expand ? MainAxisAlignment.center : MainAxisAlignment.start,
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          children: [
            Icon(icon, color: _primary, size: 19),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.manrope(
                  color: _primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return expand ? SizedBox(width: double.infinity, child: child) : child;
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
                    Colors.white.withOpacity(0.10),
                    Colors.white.withOpacity(0.05),
                  ]
                : [_secondary, const Color(0xFF08303B)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: onTap == null
              ? null
              : [
                  BoxShadow(
                    color: _secondary.withOpacity(0.24),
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

  Widget _emptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Colors.white.withOpacity(0.035),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        children: [
          Icon(icon, color: _primary.withOpacity(0.90), size: 26),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.manrope(
              color: _textMain,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: GoogleFonts.manrope(
              color: _textMuted,
              fontSize: 12.8,
              height: 1.35,
            ),
          ),
        ],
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
