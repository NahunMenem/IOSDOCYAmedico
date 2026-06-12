import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../globals.dart';

class HistoriaClinicaScreen extends StatefulWidget {
  final int consultaId;
  final int medicoId;
  final String pacienteUuid;
  final String pacienteNombreAtendido;
  final String pacienteDetalleAtendido;
  final String responsableNombre;
  final String responsableVinculo;
  final bool esPediatrica;

  const HistoriaClinicaScreen({
    super.key,
    required this.consultaId,
    required this.medicoId,
    required this.pacienteUuid,
    this.pacienteNombreAtendido = '',
    this.pacienteDetalleAtendido = '',
    this.responsableNombre = '',
    this.responsableVinculo = '',
    this.esPediatrica = false,
  });

  @override
  State<HistoriaClinicaScreen> createState() => _HistoriaClinicaScreenState();
}

class _HistoriaClinicaScreenState extends State<HistoriaClinicaScreen> {
  final _motivoCtrl = TextEditingController();
  final _taCtrl = TextEditingController();
  final _satCtrl = TextEditingController();
  final _tempCtrl = TextEditingController();
  final _fcCtrl = TextEditingController();
  final _respiratorioCtrl = TextEditingController();
  final _cardioCtrl = TextEditingController();
  final _abdomenCtrl = TextEditingController();
  final _sncCtrl = TextEditingController();
  final _observacionCtrl = TextEditingController();
  final _diagnosticoCtrl = TextEditingController();

  bool _guardando = false;

  final Color _bgBase = const Color(0xFF04151C);
  final Color _bgSurface = const Color(0xFF0D1E25);
  final Color _primary = const Color(0xFF4FDBC8);
  final Color _secondary = const Color(0xFF14B8A6);
  final Color _accent = const Color(0xFF71F8E4);
  final Color _textMain = const Color(0xFFD3E5EF);
  final Color _textMuted = const Color(0xFFBBCAC6);

  @override
  void dispose() {
    _motivoCtrl.dispose();
    _taCtrl.dispose();
    _satCtrl.dispose();
    _tempCtrl.dispose();
    _fcCtrl.dispose();
    _respiratorioCtrl.dispose();
    _cardioCtrl.dispose();
    _abdomenCtrl.dispose();
    _sncCtrl.dispose();
    _observacionCtrl.dispose();
    _diagnosticoCtrl.dispose();
    super.dispose();
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor:
            isError ? const Color(0xFFB91C1C) : const Color(0xFF0F766E),
        content: Text(message),
      ),
    );
  }

  Future<void> _guardarHistoria() async {
    FocusScope.of(context).unfocus();

    if (_motivoCtrl.text.trim().isEmpty ||
        _diagnosticoCtrl.text.trim().isEmpty) {
      _showSnack('Completá motivo de consulta y diagnóstico.', isError: true);
      return;
    }

    final pacienteAtendido = widget.pacienteNombreAtendido.trim();
    final pacienteDetalle = widget.pacienteDetalleAtendido.trim();
    final responsableNombre = widget.responsableNombre.trim();
    final responsableVinculo = widget.responsableVinculo.trim();

    setState(() => _guardando = true);
    try {
      final resp = await http.post(
        Uri.parse('$API_URL/consultas/${widget.consultaId}/nota'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'medico_id': widget.medicoId,
          'paciente_uuid': widget.pacienteUuid,
          'contenido': jsonEncode({
            'motivo': _motivoCtrl.text.trim(),
            'signos_vitales': {
              'ta': _taCtrl.text.trim(),
              'sat': _satCtrl.text.trim(),
              'temp': _tempCtrl.text.trim(),
              'fc': _fcCtrl.text.trim(),
            },
            'respiratorio': _respiratorioCtrl.text.trim(),
            'cardio': _cardioCtrl.text.trim(),
            'abdomen': _abdomenCtrl.text.trim(),
            'snc': _sncCtrl.text.trim(),
            'observacion': _observacionCtrl.text.trim(),
            'diagnostico': _diagnosticoCtrl.text.trim(),
            if (widget.esPediatrica && pacienteAtendido.isNotEmpty)
              'paciente_atendido': {
                'tipo': 'pediatrico',
                'nombre': pacienteAtendido,
                if (pacienteDetalle.isNotEmpty) 'detalle': pacienteDetalle,
                if (responsableNombre.isNotEmpty)
                  'responsable': responsableNombre,
                if (responsableVinculo.isNotEmpty)
                  'vinculo_responsable': responsableVinculo,
              },
          }),
        }),
      );

      if (!mounted) return;

      if (resp.statusCode == 200) {
        _showSnack('Historia clínica guardada correctamente.');
        Navigator.pop(context);
      } else {
        _showSnack('No se pudo guardar la historia clínica.', isError: true);
      }
    } catch (_) {
      _showSnack('Hubo un problema de conexión al guardar la historia clínica.',
          isError: true);
    } finally {
      if (mounted) {
        setState(() => _guardando = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          'Historia Clínica',
          style: GoogleFonts.manrope(fontWeight: FontWeight.w800),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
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
                top: -100,
                left: -50,
                child: _ambientGlow(_secondary.withValues(alpha: 0.16), 220),
              ),
              Positioned(
                bottom: -120,
                right: -60,
                child: _ambientGlow(_accent.withValues(alpha: 0.10), 250),
              ),
              SafeArea(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 120),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _heroCard()
                          .animate()
                          .fadeIn(duration: 320.ms)
                          .slideY(begin: 0.08),
                      if (widget.esPediatrica &&
                          widget.pacienteNombreAtendido.trim().isNotEmpty) ...[
                        const SizedBox(height: 14),
                        _glassCard(
                          child: _sectionHeader(
                            icon: PhosphorIconsRegular.babyCarriage,
                            eyebrow: 'Paciente pediatrico',
                            title: widget.pacienteNombreAtendido,
                            subtitle: [
                              if (widget.pacienteDetalleAtendido
                                  .trim()
                                  .isNotEmpty)
                                widget.pacienteDetalleAtendido.trim(),
                              if (widget.responsableNombre.trim().isNotEmpty)
                                'Responsable: ${widget.responsableNombre.trim()}',
                              if (widget.responsableVinculo.trim().isNotEmpty)
                                widget.responsableVinculo.trim(),
                            ].join(' - '),
                          ),
                        ).animate().fadeIn(duration: 360.ms),
                      ],
                      const SizedBox(height: 18),
                      _glassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _sectionHeader(
                              icon: PhosphorIconsRegular.clipboardText,
                              eyebrow: 'Consulta',
                              title: 'Motivo y diagnóstico',
                              subtitle:
                                  'Dejá asentado qué motivó la consulta y tu impresión clínica final.',
                            ),
                            const SizedBox(height: 16),
                            _inputField(
                              _motivoCtrl,
                              'Motivo de consulta',
                              'Ej: fiebre de 48 hs, odinofagia y decaimiento general',
                              maxLines: 3,
                            ),
                            const SizedBox(height: 12),
                            _inputField(
                              _diagnosticoCtrl,
                              'Diagnóstico',
                              'Ej: faringoamigdalitis aguda',
                              maxLines: 3,
                            ),
                          ],
                        ),
                      ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.1),
                      const SizedBox(height: 16),
                      _glassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _sectionHeader(
                              icon: PhosphorIconsRegular.heartbeat,
                              eyebrow: 'Control',
                              title: 'Signos vitales',
                              subtitle:
                                  'Cargá sólo lo relevante. Si alguno no aplica, podés dejarlo vacío.',
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child:
                                      _smallInputField(_taCtrl, 'TA', '120/80'),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _smallInputField(
                                      _satCtrl, 'Sat O2', '98%'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: _smallInputField(
                                      _tempCtrl, 'Temperatura', '37.2'),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child:
                                      _smallInputField(_fcCtrl, 'FC', '80 lpm'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ).animate().fadeIn(duration: 470.ms).slideY(begin: 0.12),
                      const SizedBox(height: 16),
                      _glassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _sectionHeader(
                              icon: PhosphorIconsRegular.stethoscope,
                              eyebrow: 'Examen físico',
                              title: 'Resumen por sistemas',
                              subtitle:
                                  'Ordenado para que se lea rápido y quede clínicamente claro.',
                            ),
                            const SizedBox(height: 16),
                            _inputField(
                              _respiratorioCtrl,
                              'Aparato respiratorio',
                              'Ej: MVB+ bilateral, sin ruidos agregados',
                              maxLines: 2,
                            ),
                            const SizedBox(height: 10),
                            _inputField(
                              _cardioCtrl,
                              'Cardiovascular',
                              'Ej: R1 y R2 normofonéticos, sin soplos',
                              maxLines: 2,
                            ),
                            const SizedBox(height: 10),
                            _inputField(
                              _abdomenCtrl,
                              'Abdomen',
                              'Ej: blando, depresible, indoloro, sin defensa',
                              maxLines: 2,
                            ),
                            const SizedBox(height: 10),
                            _inputField(
                              _sncCtrl,
                              'Sistema nervioso',
                              'Ej: lúcido, orientado, sin foco neurológico',
                              maxLines: 2,
                            ),
                          ],
                        ),
                      ).animate().fadeIn(duration: 540.ms).slideY(begin: 0.14),
                      const SizedBox(height: 16),
                      _glassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _sectionHeader(
                              icon: PhosphorIconsRegular.notePencil,
                              eyebrow: 'Cierre',
                              title: 'Observaciones',
                              subtitle:
                                  'Indicaciones, evolución, conducta o cualquier dato adicional.',
                            ),
                            const SizedBox(height: 16),
                            _inputField(
                              _observacionCtrl,
                              'Observaciones clínicas',
                              'Ej: se indican signos de alarma y control médico si persiste la fiebre',
                              maxLines: 5,
                            ),
                          ],
                        ),
                      ).animate().fadeIn(duration: 610.ms).slideY(begin: 0.16),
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
          child: _footerAction(),
        ),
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
          colors: [_secondary.withValues(alpha: 0.88), const Color(0xFF0A232D)],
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
            child: const Icon(
              PhosphorIconsRegular.fileText,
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
                  'Registro clínico claro',
                  style: GoogleFonts.manrope(
                    color: _textMain,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Organizado para cargar rápido durante la visita y que después se lea bien.',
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

  Widget _footerAction() {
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
                'La nota queda asociada a la consulta actual y luego se puede revisar en el historial.',
                style: GoogleFonts.manrope(
                  color: _textMuted,
                  fontSize: 12.8,
                ),
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: _guardando ? null : _guardarHistoria,
                borderRadius: BorderRadius.circular(20),
                child: Ink(
                  height: 56,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: LinearGradient(
                      colors: _guardando
                          ? [
                              Colors.white.withValues(alpha: 0.10),
                              Colors.white.withValues(alpha: 0.05),
                            ]
                          : [_secondary, const Color(0xFF08303B)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: _guardando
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
                    child: _guardando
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
                              const Icon(
                                PhosphorIconsRegular.floppyDisk,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'Guardar historia clínica',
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
  }) {
    return TextField(
      controller: controller,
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

  Widget _smallInputField(
    TextEditingController controller,
    String label,
    String hint,
  ) {
    return _inputField(controller, label, hint);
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

  Widget _ambientGlow(Color color, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color, Colors.transparent],
        ),
      ),
    );
  }
}
