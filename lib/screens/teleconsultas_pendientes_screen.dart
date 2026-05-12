import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../globals.dart';
import '../widgets/pro_ui.dart';
import 'teleconsulta_detalle_screen.dart';

DateTime? _parseBackendDateTimeArgentina(dynamic raw) {
  if (raw == null) return null;
  final text = raw.toString().trim();
  if (text.isEmpty) return null;
  final normalized = text.replaceFirst(' ', 'T');
  final hasTimezone = RegExp(r'(Z|[+-]\d{2}:?\d{2})$').hasMatch(normalized);
  return DateTime.tryParse(hasTimezone ? normalized : '$normalized-03:00');
}

class TeleconsultasPendientesScreen extends StatefulWidget {
  final int medicoId;
  const TeleconsultasPendientesScreen({super.key, required this.medicoId});

  @override
  State<TeleconsultasPendientesScreen> createState() =>
      _TeleconsultasPendientesScreenState();
}

class _TeleconsultasPendientesScreenState
    extends State<TeleconsultasPendientesScreen> {
  Timer? _timer;
  Timer? _tickTimer;
  bool _loading = true;
  List<dynamic> _items = [];

  @override
  void initState() {
    super.initState();
    _fetch();
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => _fetch());
    // Tick each second to update countdowns
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _tickTimer?.cancel();
    super.dispose();
  }

  Future<void> _fetch() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token_medico') ?? '';
    final tipo =
        (prefs.getString('medico_tipo') ?? 'medico').toLowerCase().trim();
    final esEnfermero = tipo == 'enfermero';

    final items = <dynamic>[];

    if (!esEnfermero) {
      final teleRes = await http.get(
        Uri.parse('$API_URL/teleconsultas/pendientes'),
        headers: {if (token.isNotEmpty) 'Authorization': 'Bearer $token'},
      );
      if (teleRes.statusCode == 200) {
        items.addAll((jsonDecode(teleRes.body) as List<dynamic>).map((item) {
          final data = Map<String, dynamic>.from(item as Map);
          data['canal_atencion'] ??= 'teleconsulta';
          return data;
        }));
      }
    }

    final domicilioRes = await http.get(
      Uri.parse('$API_URL/consultas/disponibles/${widget.medicoId}'),
      headers: {if (token.isNotEmpty) 'Authorization': 'Bearer $token'},
    );
    if (!mounted) return;
    if (domicilioRes.statusCode == 200) {
      items.addAll(
          (jsonDecode(domicilioRes.body) as List<dynamic>).map((item) {
        final data = Map<String, dynamic>.from(item as Map);
        data['canal_atencion'] = 'domicilio';
        return data;
      }));
    }

    if (!mounted) return;
    setState(() {
      _loading = false;
      _items = items;
    });
  }

  Duration? _restanteDuration(dynamic raw) {
    final exp = _parseBackendDateTimeArgentina(raw);
    if (exp == null) return null;
    final diff = exp.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  String _ubicacion(Map<String, dynamic> consulta) {
    final direccion = (consulta['direccion'] ?? '').toString().trim();
    if (direccion.isNotEmpty) return direccion;
    return '${consulta['localidad'] ?? '-'}, ${consulta['provincia'] ?? '-'}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ProPalette.bgBase,
      body: ProBackground(
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: _fetch,
            color: ProPalette.primary,
            backgroundColor: ProPalette.bgSurface,
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Consultas',
                                style: GoogleFonts.manrope(
                                  color: ProPalette.textMain,
                                  fontSize: 30,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            if (!_loading)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: ProPalette.primary.withOpacity(0.14),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: ProPalette.primary.withOpacity(0.3),
                                  ),
                                ),
                                child: Text(
                                  '${_items.length} disponibles',
                                  style: GoogleFonts.manrope(
                                    color: ProPalette.primary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'El primero en aceptar se queda con la consulta.',
                          style: GoogleFonts.manrope(
                            color: ProPalette.textMuted,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
                if (_loading)
                  const SliverFillRemaining(
                    child: Center(
                      child: CircularProgressIndicator(color: ProPalette.primary),
                    ),
                  )
                else if (_items.isEmpty)
                  SliverFillRemaining(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              color: ProPalette.primary.withOpacity(0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              PhosphorIconsRegular.clockCounterClockwise,
                              color: ProPalette.primary.withOpacity(0.8),
                              size: 36,
                            ),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            'Sin consultas por ahora',
                            style: GoogleFonts.manrope(
                              color: ProPalette.textMain,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Cuando un paciente solicite atención online o a domicilio cerca tuyo, aparece acá.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.manrope(
                              color: ProPalette.textMuted,
                              fontSize: 13.5,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 110),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final c = _items[index] as Map<String, dynamic>;
                          final dur = _restanteDuration(
                              c['expires_at'] ?? c['expira_en']);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: _ConsultaCard(
                              consulta: c,
                              restante: dur,
                              ubicacion: _ubicacion(c),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => TeleconsultaDetalleScreen(
                                    consulta: c,
                                    medicoId: widget.medicoId,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                        childCount: _items.length,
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

class _ConsultaCard extends StatelessWidget {
  final Map<String, dynamic> consulta;
  final Duration? restante;
  final String ubicacion;
  final VoidCallback onTap;

  const _ConsultaCard({
    required this.consulta,
    required this.restante,
    required this.ubicacion,
    required this.onTap,
  });

  bool get _esDomicilio =>
      (consulta['canal_atencion'] ?? '').toString() == 'domicilio';

  bool get _esEnfermero =>
      (consulta['tipo'] ?? consulta['profesional_tipo'] ?? '').toString().toLowerCase().contains('enfer');

  Widget? _recordatorioEnfermero(String motivo) {
    if (!_esEnfermero) return null;
    final m = motivo.toLowerCase();
    final esInyectable = m.contains('inyec') || m.contains('im/sc') || m.contains('ampol') || m.contains('intramuscul');
    final esCuracion = m.contains('curac') || m.contains('herida') || m.contains('aposito') || m.contains('apósito');
    if (!esInyectable && !esCuracion) return null;

    final texto = esInyectable
        ? 'Llevá: jeringa, aguja, alcohol, guantes y bolsa patológica'
        : 'Llevá: gasas, suero, cinta adhesiva y guantes';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3C7).withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFDE68A).withOpacity(0.35)),
      ),
      child: Row(
        children: [
          const Icon(PhosphorIconsRegular.firstAidKit,
              color: Color(0xFFFBBF24), size: 14),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              texto,
              style: GoogleFonts.manrope(
                color: const Color(0xFFFDE68A),
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color get _accentColor =>
      _esDomicilio ? ProPalette.primary : const Color(0xFF818CF8);

  Color _timerColor() {
    if (restante == null) return ProPalette.textMuted;
    final secs = restante!.inSeconds;
    if (secs > 20) return const Color(0xFF22C55E);
    if (secs > 10) return const Color(0xFFF59E0B);
    return const Color(0xFFEF4444);
  }

  String _timerText() {
    if (restante == null) return '--:--';
    if (restante == Duration.zero) return 'Vencida';
    final m = restante!.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = restante!.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final motivo = (consulta['motivo'] ?? '-').toString();
    final esTele = !_esDomicilio;
    final accent = _accentColor;
    final timerColor = _timerColor();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          decoration: BoxDecoration(
            color: const Color(0xFF0C2330),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: accent.withOpacity(0.22),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.25),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Barra lateral de color
                Container(
                  width: 4,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [accent, accent.withOpacity(0.3)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(22),
                      bottomLeft: Radius.circular(22),
                    ),
                  ),
                ),
                // Contenido
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header: badge de tipo + timer
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: accent.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                    color: accent.withOpacity(0.35)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _esDomicilio
                                        ? PhosphorIconsRegular.houseLine
                                        : PhosphorIconsRegular.videoCamera,
                                    color: accent,
                                    size: 13,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    _esDomicilio
                                        ? 'DOMICILIO'
                                        : 'TELECONSULTA',
                                    style: GoogleFonts.manrope(
                                      color: accent,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            // Timer
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: timerColor.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                    color: timerColor.withOpacity(0.3)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(PhosphorIconsRegular.timer,
                                      color: timerColor, size: 12),
                                  const SizedBox(width: 4),
                                  Text(
                                    _timerText(),
                                    style: GoogleFonts.manrope(
                                      color: timerColor,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        // Ubicación
                        Row(
                          children: [
                            Icon(
                              _esDomicilio
                                  ? PhosphorIconsRegular.mapPin
                                  : PhosphorIconsRegular.globeSimple,
                              color: ProPalette.textMuted,
                              size: 13,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                ubicacion,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.manrope(
                                  color: ProPalette.textMuted,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        // Motivo
                        Text(
                          motivo,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.manrope(
                            color: ProPalette.textMain,
                            fontSize: 14.5,
                            height: 1.35,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        // Recordatorio descartables para enfermero
                        if (_recordatorioEnfermero(motivo) != null) ...[
                          const SizedBox(height: 10),
                          _recordatorioEnfermero(motivo)!,
                        ],
                        const SizedBox(height: 12),
                        // Footer: info + ver detalle
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.06),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _esDomicilio
                                        ? PhosphorIconsRegular.car
                                        : esTele &&
                                                consulta[
                                                        'necesita_certificado'] ==
                                                    true
                                            ? PhosphorIconsRegular.fileText
                                            : PhosphorIconsRegular.fileDashed,
                                    color: ProPalette.textMuted,
                                    size: 12,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    _esDomicilio
                                        ? '${consulta['distancia_km'] ?? '-'} km'
                                        : consulta['necesita_certificado'] ==
                                                true
                                            ? 'Requiere certificado'
                                            : 'Sin certificado',
                                    style: GoogleFonts.manrope(
                                      color: ProPalette.textMuted,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            Text(
                              'Ver detalle',
                              style: GoogleFonts.manrope(
                                color: accent,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 3),
                            Icon(PhosphorIconsRegular.caretRight,
                                color: accent, size: 14),
                          ],
                        ),
                      ],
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
