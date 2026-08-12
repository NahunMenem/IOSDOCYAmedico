import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../globals.dart';
import '../services/consulta_navigation.dart';
import '../services/expired_session_handler.dart';
import '../widgets/active_consultation_home_card.dart';
import '../widgets/pro_ui.dart';
import 'teleconsulta_detalle_screen.dart';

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
  bool _loading = true;
  List<dynamic> _items = [];

  @override
  void initState() {
    super.initState();
    _fetch();
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => _fetch());
  }

  @override
  void dispose() {
    _timer?.cancel();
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
      if (teleRes.statusCode == 401) {
        _timer?.cancel();
        if (mounted) await handleExpiredMedicalSession(context);
        return;
      }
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
    if (domicilioRes.statusCode == 401) {
      _timer?.cancel();
      if (mounted) await handleExpiredMedicalSession(context);
      return;
    }
    if (!mounted) return;
    if (domicilioRes.statusCode == 200) {
      items.addAll((jsonDecode(domicilioRes.body) as List<dynamic>).map((item) {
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
                        ActiveConsultationHomeCard(
                          onReingresar: (info) async {
                            final prefs = await SharedPreferences.getInstance();
                            final medicoId = prefs.getString('medico_id') ??
                                widget.medicoId.toString();
                            if (!mounted) return;
                            Navigator.of(context).push(
                              buildActiveConsultationRoute(
                                info,
                                medicoId: medicoId,
                              ),
                            );
                          },
                        ),
                        Text(
                          'Disponibles',
                          style: GoogleFonts.manrope(
                            color: ProPalette.textMain,
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Teleconsultas y consultas cercanas para aceptar ahora.',
                          style: GoogleFonts.manrope(
                            color: ProPalette.textMuted,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 18),
                        // Tarjeta contador teal
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                ProPalette.primary.withOpacity(0.85),
                                const Color(0xFF0D7A70),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(22),
                            boxShadow: [
                              BoxShadow(
                                color: ProPalette.primary.withOpacity(0.25),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.15),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  PhosphorIconsRegular.stethoscope,
                                  color: Colors.white,
                                  size: 28,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'OPORTUNIDADES ACTIVAS',
                                      style: GoogleFonts.manrope(
                                        color: Colors.white.withOpacity(0.75),
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _loading
                                          ? '...'
                                          : '${_items.length} disponibles',
                                      style: GoogleFonts.manrope(
                                        color: Colors.white,
                                        fontSize: 22,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Gana el primer profesional que acepta. Si nadie toma una consulta, desaparece al vencer.',
                                      style: GoogleFonts.manrope(
                                        color: Colors.white.withOpacity(0.78),
                                        fontSize: 12,
                                        height: 1.35,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
                if (_loading)
                  const SliverFillRemaining(
                    child: Center(
                      child:
                          CircularProgressIndicator(color: ProPalette.primary),
                    ),
                  )
                else if (_items.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            vertical: 40, horizontal: 24),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0C1C24),
                          borderRadius: BorderRadius.circular(22),
                          border:
                              Border.all(color: Colors.white.withOpacity(0.07)),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              PhosphorIconsRegular.videoCameraSlash,
                              color: ProPalette.textMuted.withOpacity(0.5),
                              size: 38,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No hay consultas disponibles',
                              style: GoogleFonts.manrope(
                                color: ProPalette.textMain,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Cuando un paciente solicite atencion online o a domicilio cerca tuyo, va a aparecer aca.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.manrope(
                                color: ProPalette.textMuted,
                                fontSize: 13,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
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
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: _ConsultaCard(
                              consulta: c,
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
  final String ubicacion;
  final VoidCallback onTap;

  const _ConsultaCard({
    required this.consulta,
    required this.ubicacion,
    required this.onTap,
  });

  bool get _esDomicilio =>
      (consulta['canal_atencion'] ?? '').toString() == 'domicilio';

  bool get _esEnfermero =>
      (consulta['tipo'] ?? consulta['profesional_tipo'] ?? '')
          .toString()
          .toLowerCase()
          .contains('enfer');

  Widget? _recordatorioEnfermero(String motivo) {
    if (!_esEnfermero) return null;
    final m = motivo.toLowerCase();
    final esInyectable = m.contains('inyec') ||
        m.contains('im/sc') ||
        m.contains('ampol') ||
        m.contains('intramuscul');
    final esCuracion = m.contains('curac') ||
        m.contains('herida') ||
        m.contains('aposito') ||
        m.contains('apósito');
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

  @override
  Widget build(BuildContext context) {
    final motivo = (consulta['motivo'] ?? '-').toString();
    final esTele = !_esDomicilio;
    final accent = _accentColor;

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
                        // Header: badge de tipo. La lista no vence consultas;
                        // el tiempo solo se muestra en el modal entrante.
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: accent.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(999),
                                border:
                                    Border.all(color: accent.withOpacity(0.35)),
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
                                    _esDomicilio ? 'DOMICILIO' : 'TELECONSULTA',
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
