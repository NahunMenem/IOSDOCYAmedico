import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../globals.dart';
import '../widgets/docya_snackbar.dart';
import '../widgets/pro_ui.dart';
import 'ConsultaDetalleScreen.dart';

class HistorialScreen extends StatefulWidget {
  final int medicoId;

  const HistorialScreen({super.key, required this.medicoId});

  @override
  State<HistorialScreen> createState() => _HistorialScreenState();
}

class _HistorialScreenState extends State<HistorialScreen> {
  List<dynamic> _consultas = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _cargarHistorial();
  }

  Future<void> _cargarHistorial() async {
    try {
      final res = await http.get(
        Uri.parse('$API_URL/consultas/historial_medico/${widget.medicoId}'),
      );

      if (res.statusCode != 200) {
        throw Exception('Error ${res.statusCode}');
      }

      if (!mounted) return;
      setState(() {
        _consultas = jsonDecode(res.body) as List<dynamic>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      DocYaSnackbar.show(
        context,
        title: 'Error',
        message: 'No se pudo cargar el historial: $e',
        type: SnackType.error,
      );
    }
  }

  Color _estadoColor(String estado) {
    switch (estado) {
      case 'finalizada':
        return const Color(0xFF22C55E);
      case 'rechazada':
        return const Color(0xFFEF4444);
      case 'en_camino':
        return const Color(0xFFF97316);
      case 'en_domicilio':
        return const Color(0xFF3B82F6);
      case 'aceptada':
        return ProPalette.secondary;
      default:
        return Colors.grey.shade500;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          'Historial de Consultas',
          style: GoogleFonts.manrope(fontWeight: FontWeight.w700),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: ProPalette.textMain,
      ),
      body: ProBackground(
        child: SafeArea(
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: ProPalette.primary),
                )
              : _consultas.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
                      children: const [
                        ProHeroCard(
                          icon: PhosphorIconsRegular.clockCounterClockwise,
                          eyebrow: 'Historial',
                          title: 'Aun no hay registros',
                          subtitle:
                              'Las consultas finalizadas y rechazadas iran apareciendo aqui con su detalle.',
                        ),
                        SizedBox(height: 18),
                        ProEmptyState(
                          icon: PhosphorIconsRegular.files,
                          title: 'Sin consultas registradas',
                          subtitle:
                              'Cuando completes atenciones, este historial te permitira revisarlas rapidamente.',
                        ),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
                      itemCount: _consultas.length + 1,
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          return const Padding(
                            padding: EdgeInsets.only(bottom: 18),
                            child: ProHeroCard(
                              icon: PhosphorIconsRegular.clockCounterClockwise,
                              eyebrow: 'Seguimiento',
                              title: 'Tu trazabilidad clinica',
                              subtitle:
                                  'Revisa motivo, direccion, paciente y estado de cada consulta atendida.',
                            ),
                          )
                              .animate()
                              .fadeIn(duration: 350.ms)
                              .slideY(begin: 0.08);
                        }

                        final c = _consultas[index - 1] as Map<String, dynamic>;
                        final estado =
                            (c['estado'] ?? 'desconocido').toString();
                        final color = _estadoColor(estado);

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: _consultaCard(c, estado, color),
                        )
                            .animate()
                            .fadeIn(duration: 380.ms, delay: (index * 35).ms)
                            .slideY(begin: 0.08);
                      },
                    ),
        ),
      ),
    );
  }

  Widget _consultaCard(Map<String, dynamic> c, String estado, Color color) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ConsultaDetalleScreen(
              consulta: c,
              medicoId: widget.medicoId,
            ),
          ),
        );
      },
      child: ProGlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  height: 42,
                  width: 42,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: color.withOpacity(0.14),
                    border: Border.all(color: color.withOpacity(0.22)),
                  ),
                  child: Icon(
                    PhosphorIconsRegular.stethoscope,
                    color: color,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ProEyebrow(text: 'Consulta #${c['id']}'),
                      const SizedBox(height: 4),
                      Text(
                        (c['motivo'] ?? 'Sin motivo especificado').toString(),
                        style: GoogleFonts.manrope(
                          color: ProPalette.textMain,
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      ),
                    ],
                  ),
                ),
                _statusPill(estado, color),
              ],
            ),
            const SizedBox(height: 16),
            _detailRow(
              PhosphorIconsRegular.user,
              (c['paciente_nombre'] ?? 'Sin paciente').toString(),
            ),
            const SizedBox(height: 10),
            _detailRow(
              PhosphorIconsRegular.mapPin,
              (c['direccion'] ?? 'Sin direccion').toString(),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(
                  PhosphorIconsRegular.calendarBlank,
                  color: ProPalette.textMuted.withOpacity(0.72),
                  size: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    (c['creado_en'] ?? '').toString(),
                    style: GoogleFonts.manrope(
                      color: ProPalette.textMuted,
                      fontSize: 13,
                    ),
                  ),
                ),
                Icon(
                  PhosphorIconsRegular.caretRight,
                  color: ProPalette.textMuted.withOpacity(0.72),
                  size: 16,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusPill(String estado, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(0.30)),
      ),
      child: Text(
        estado.replaceAll('_', ' ').toUpperCase(),
        style: GoogleFonts.manrope(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: ProPalette.textMuted.withOpacity(0.78), size: 18),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.manrope(
              color: ProPalette.textMuted,
              fontSize: 14.2,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }
}
