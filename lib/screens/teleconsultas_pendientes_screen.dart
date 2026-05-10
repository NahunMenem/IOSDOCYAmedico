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

    // Teleconsultas: solo para médicos (enfermeros no tienen)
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

    // Consultas a domicilio: para todos (médicos y enfermeros)
    final domicilioRes = await http.get(
      Uri.parse('$API_URL/consultas/disponibles/${widget.medicoId}'),
      headers: {if (token.isNotEmpty) 'Authorization': 'Bearer $token'},
    );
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

  String _restante(dynamic raw) {
    final exp = _parseBackendDateTimeArgentina(raw);
    if (exp == null) return '-';
    final diff = exp.difference(DateTime.now());
    if (diff.isNegative) return 'Expirada';
    return '${diff.inMinutes}:${diff.inSeconds.remainder(60).toString().padLeft(2, '0')}';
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
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 110),
              children: [
                Text(
                  'Disponibles',
                  style: GoogleFonts.manrope(
                    color: ProPalette.textMain,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Teleconsultas y consultas cercanas para aceptar ahora.',
                  style: GoogleFonts.manrope(
                    color: ProPalette.textMuted,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                ProHeroCard(
                  icon: PhosphorIconsFill.stethoscope,
                  eyebrow: 'Oportunidades activas',
                  title: '${_items.length} disponibles',
                  subtitle:
                      'Gana el primer profesional que acepta. Si nadie toma una consulta, desaparece al vencer.',
                ),
                const SizedBox(height: 16),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.only(top: 80),
                    child: Center(
                        child: CircularProgressIndicator(
                            color: ProPalette.primary)),
                  )
                else if (_items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 18),
                    child: ProEmptyState(
                      icon: PhosphorIconsRegular.videoCameraSlash,
                      title: 'No hay consultas disponibles',
                      subtitle:
                          'Cuando un paciente solicite atencion online o a domicilio cerca tuyo, va a aparecer aca.',
                    ),
                  )
                else
                  ..._items.map((raw) {
                    final c = raw as Map<String, dynamic>;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _TeleconsultaCard(
                        consulta: c,
                        restante: _restante(c['expires_at'] ?? c['expira_en']),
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
                  }),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TeleconsultaCard extends StatelessWidget {
  final Map<String, dynamic> consulta;
  final String restante;
  final String ubicacion;
  final VoidCallback onTap;

  const _TeleconsultaCard({
    required this.consulta,
    required this.restante,
    required this.ubicacion,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final esDomicilio =
        (consulta['canal_atencion'] ?? '').toString() == 'domicilio';
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: ProGlassCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: ProPalette.primary.withOpacity(0.13),
                    border:
                        Border.all(color: ProPalette.primary.withOpacity(0.26)),
                  ),
                  child: Icon(
                    esDomicilio
                        ? PhosphorIconsRegular.houseLine
                        : PhosphorIconsRegular.videoCamera,
                    color: ProPalette.primary,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${esDomicilio ? 'Domicilio' : 'Teleconsulta'} #${consulta['id']}',
                        style: GoogleFonts.manrope(
                          color: ProPalette.textMain,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        ubicacion,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.manrope(
                            color: ProPalette.textMuted, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: ProPalette.primary.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(999),
                    border:
                        Border.all(color: ProPalette.primary.withOpacity(0.22)),
                  ),
                  child: Text(
                    restante,
                    style: GoogleFonts.manrope(
                      color: ProPalette.primary,
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              (consulta['motivo'] ?? '-').toString(),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.manrope(
                color: ProPalette.textMain.withOpacity(0.94),
                fontSize: 14,
                height: 1.35,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  esDomicilio
                      ? PhosphorIconsRegular.mapPin
                      : consulta['necesita_certificado'] == true
                          ? PhosphorIconsRegular.fileText
                          : PhosphorIconsRegular.fileDashed,
                  color: ProPalette.textMuted,
                  size: 16,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    esDomicilio
                        ? "A ${consulta['distancia_km'] ?? '-'} km de tu ubicacion"
                        : consulta['necesita_certificado'] == true
                            ? 'Requiere certificado medico'
                            : 'No requiere certificado',
                    style: GoogleFonts.manrope(
                        color: ProPalette.textMuted, fontSize: 12.5),
                  ),
                ),
                const Icon(PhosphorIconsRegular.caretRight,
                    color: ProPalette.primary, size: 18),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
