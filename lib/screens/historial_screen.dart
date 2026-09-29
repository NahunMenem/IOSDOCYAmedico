import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../globals.dart';
import '../widgets/docya_snackbar.dart';
import '../widgets/pro_ui.dart';
import 'ConsultaDetalleScreen.dart';

class HistorialScreen extends StatefulWidget {
  final int medicoId;
  final int refreshRevision;

  const HistorialScreen({
    super.key,
    required this.medicoId,
    this.refreshRevision = 0,
  });

  @override
  State<HistorialScreen> createState() => _HistorialScreenState();
}

class _HistorialScreenState extends State<HistorialScreen> {
  static const int _pageSize = 10;
  List<dynamic> _consultas = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;

  @override
  void initState() {
    super.initState();
    _cargarHistorial();
  }

  @override
  void didUpdateWidget(covariant HistorialScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshRevision != widget.refreshRevision) {
      _cargarHistorial();
    }
  }

  Future<void> _cargarHistorial({bool append = false}) async {
    if (append && (_loadingMore || !_hasMore)) return;
    if (append) {
      setState(() => _loadingMore = true);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = (prefs.getString('auth_token_medico') ?? '').trim();
      if (token.isEmpty) throw Exception('Tu sesión venció');
      final uri = Uri.parse(
        '$API_URL/clinical-records/medicos/${widget.medicoId}/consultas',
      ).replace(queryParameters: {
        'limit': '$_pageSize',
        if (append && _consultas.isNotEmpty)
          'before_id': '${(_consultas.last as Map<String, dynamic>)['id']}',
      });
      final res = await http.get(
        uri,
        headers: {'Authorization': 'Bearer $token'},
      );

      if (res.statusCode != 200) {
        throw Exception('Error ${res.statusCode}');
      }

      if (!mounted) return;
      final nuevos = jsonDecode(res.body) as List<dynamic>;
      setState(() {
        if (append) {
          final ids = _consultas
              .map((item) => (item as Map<String, dynamic>)['id'])
              .toSet();
          _consultas.addAll(
            nuevos.where(
              (item) => !ids.contains((item as Map<String, dynamic>)['id']),
            ),
          );
        } else {
          _consultas = nuevos;
        }
        _hasMore = nuevos.length == _pageSize;
        _loading = false;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
      });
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
      case 'asignada':
        return ProPalette.secondary;
      case 'en_videollamada':
        return const Color(0xFF818CF8);
      case 'cancelada_paciente':
      case 'cancelada_sin_medico':
      case 'expirada':
        return const Color(0xFF6B7280);
      default:
        return Colors.grey.shade500;
    }
  }

  bool _esTeleconsulta(Map<String, dynamic> c) =>
      (c['canal_atencion'] ?? '').toString() == 'teleconsulta';

  String _fechaLegible(dynamic rawValue) {
    final raw = (rawValue ?? '').toString().trim();
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return raw.isEmpty ? 'Fecha no disponible' : raw;
    return DateFormat('d MMM · HH:mm', 'es_AR').format(parsed.toLocal());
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
        actions: [
          IconButton(
            tooltip: 'Actualizar historial',
            onPressed: _loading ? null : () => _cargarHistorial(),
            icon: const Icon(PhosphorIconsRegular.arrowsClockwise),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ProBackground(
        child: SafeArea(
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: ProPalette.primary),
                )
              : _consultas.isEmpty
                  ? RefreshIndicator(
                      color: ProPalette.primary,
                      onRefresh: _cargarHistorial,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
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
                      ),
                    )
                  : RefreshIndicator(
                      color: ProPalette.primary,
                      onRefresh: _cargarHistorial,
                      child: ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
                        itemCount: _consultas.length + 2 + (_hasMore ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            return const Padding(
                              padding: EdgeInsets.only(bottom: 18),
                              child: ProHeroCard(
                                icon:
                                    PhosphorIconsRegular.clockCounterClockwise,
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

                          if (index == 1) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 18),
                              child: _summaryStrip(),
                            )
                                .animate()
                                .fadeIn(duration: 360.ms, delay: 30.ms)
                                .slideY(begin: 0.08);
                          }

                          if (index == _consultas.length + 2) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: OutlinedButton.icon(
                                onPressed: _loadingMore
                                    ? null
                                    : () => _cargarHistorial(append: true),
                                icon: _loadingMore
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: ProPalette.primary,
                                        ),
                                      )
                                    : const Icon(
                                        PhosphorIconsRegular.plusCircle,
                                      ),
                                label: Text(
                                  _loadingMore
                                      ? 'Cargando...'
                                      : 'Cargar 10 consultas mas',
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: ProPalette.primary,
                                  minimumSize: const Size.fromHeight(50),
                                  side: BorderSide(
                                    color: ProPalette.primary.withValues(
                                      alpha: 0.45,
                                    ),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                              ),
                            );
                          }

                          final c =
                              _consultas[index - 2] as Map<String, dynamic>;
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
      ),
    );
  }

  Widget _summaryStrip() {
    final finalizadas = _consultas
        .where((item) => (item['estado'] ?? '').toString() == 'finalizada')
        .length;
    final tele = _consultas
        .where((item) =>
            (item['canal_atencion'] ?? '').toString() == 'teleconsulta')
        .length;
    final domicilio = _consultas.length - tele;

    return Row(
      children: [
        Expanded(
          child: _summaryCard(
            label: 'Domicilio',
            value: '$domicilio',
            icon: PhosphorIconsRegular.house,
            accent: const Color(0xFF22C55E),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _summaryCard(
            label: 'Teleconsultas',
            value: '$tele',
            icon: PhosphorIconsRegular.videoCamera,
            accent: const Color(0xFF818CF8),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _summaryCard(
            label: 'Finalizadas',
            value: '$finalizadas',
            icon: PhosphorIconsRegular.checkCircle,
            accent: ProPalette.secondary,
          ),
        ),
      ],
    );
  }

  Widget _summaryCard({
    required String label,
    required String value,
    required IconData icon,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent, size: 16),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.manrope(
              color: ProPalette.textMuted,
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: GoogleFonts.manrope(
              color: ProPalette.textMain,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _consultaCard(Map<String, dynamic> c, String estado, Color color) {
    final motivo = (c['motivo'] ?? 'Sin motivo especificado').toString();
    final paciente = (c['paciente_nombre'] ?? 'Sin paciente').toString();
    final fecha = _fechaLegible(c['creado_en']);
    final esTele = _esTeleconsulta(c);
    final direccion = esTele
        ? 'Videollamada DocYa'
        : (c['direccion'] ?? 'Sin dirección').toString();
    final precio = c['precio_final'];

    return Material(
      color: Colors.transparent,
      child: InkWell(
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
        borderRadius: BorderRadius.circular(24),
        child: ProGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header ──────────────────────────────────────────────
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 44,
                    width: 44,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      color: color.withOpacity(0.14),
                      border: Border.all(color: color.withOpacity(0.28)),
                    ),
                    child: Icon(
                      esTele
                          ? PhosphorIconsRegular.videoCamera
                          : PhosphorIconsRegular.stethoscope,
                      color: color,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ProEyebrow(
                          text: esTele
                              ? 'Teleconsulta #${c['id']}'
                              : 'Consulta #${c['id']}',
                        ),
                        const SizedBox(height: 5),
                        Text(
                          motivo,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.manrope(
                            color: ProPalette.textMain,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  _statusPill(estado, color),
                ],
              ),

              // ── Divider ─────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child:
                    Divider(height: 1, color: Colors.white.withOpacity(0.07)),
              ),

              // ── Info rows ───────────────────────────────────────────
              _detailRow(PhosphorIconsRegular.user, paciente),
              const SizedBox(height: 10),
              _detailRow(
                esTele
                    ? PhosphorIconsRegular.videoCamera
                    : PhosphorIconsRegular.mapPin,
                direccion,
              ),
              if (precio != null) ...[
                const SizedBox(height: 10),
                _detailRow(
                  PhosphorIconsRegular.currencyDollar,
                  '\$${precio.toString()}',
                ),
              ],

              // ── Footer ──────────────────────────────────────────────
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(
                    PhosphorIconsRegular.calendarBlank,
                    color: ProPalette.textMuted.withOpacity(0.6),
                    size: 14,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      fecha,
                      style: GoogleFonts.manrope(
                        color: ProPalette.textMuted.withOpacity(0.7),
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Ver detalle',
                        style: GoogleFonts.manrope(
                          color: ProPalette.primary.withOpacity(0.8),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        PhosphorIconsRegular.arrowRight,
                        color: ProPalette.primary.withOpacity(0.8),
                        size: 13,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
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
