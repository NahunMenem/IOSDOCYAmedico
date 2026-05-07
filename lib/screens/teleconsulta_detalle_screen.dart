import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../globals.dart';
import '../services/consulta_navigation.dart';
import '../widgets/docya_snackbar.dart';
import '../widgets/pro_ui.dart';
import 'teleconsulta_room_screen.dart';

class TeleconsultaDetalleScreen extends StatefulWidget {
  final Map<String, dynamic> consulta;
  final int medicoId;

  const TeleconsultaDetalleScreen({
    super.key,
    required this.consulta,
    required this.medicoId,
  });

  @override
  State<TeleconsultaDetalleScreen> createState() =>
      _TeleconsultaDetalleScreenState();
}

class _TeleconsultaDetalleScreenState extends State<TeleconsultaDetalleScreen> {
  bool _aceptando = false;
  Map<String, dynamic>? _detalle;

  Map<String, dynamic> get _data => _detalle ?? widget.consulta;

  bool get _esDomicilio =>
      (_data['canal_atencion'] ?? '').toString() == 'domicilio';

  String _ubicacion(Map<String, dynamic> data) {
    final direccion = (data['direccion'] ?? '').toString().trim();
    if (direccion.isNotEmpty) return direccion;
    return '${data['localidad'] ?? '-'}, ${data['provincia'] ?? '-'}';
  }

  Future<void> _aceptar() async {
    setState(() => _aceptando = true);
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token_medico') ?? '';
    final res = await http.post(
      Uri.parse(_esDomicilio
          ? '$API_URL/consultas/${widget.consulta['id']}/aceptar'
          : '$API_URL/teleconsultas/${widget.consulta['id']}/aceptar'),
      headers: {
        'Content-Type': 'application/json',
        if (token.isNotEmpty) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'medico_id': widget.medicoId}),
    );
    if (!mounted) return;
    setState(() => _aceptando = false);

    if (res.statusCode != 200) {
      final detail = res.body.isNotEmpty
          ? (jsonDecode(res.body)['detail'] ?? 'No se pudo aceptar la consulta')
              .toString()
          : 'No se pudo aceptar la consulta';
      DocYaSnackbar.show(
        context,
        title: _esDomicilio
            ? 'Consulta no disponible'
            : 'Teleconsulta no disponible',
        message: detail,
        type: SnackType.warning,
      );
      return;
    }

    if (_esDomicilio) {
      final data = {
        ...widget.consulta,
        'estado': 'aceptada',
        'medico_id': widget.medicoId,
      };
      Navigator.of(context).pushReplacement(
        buildConsultaRoute(
          data: data,
          profesionalId: widget.medicoId.toString(),
        ),
      );
      return;
    }

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    setState(() => _detalle = data);
    _entrar(data);
  }

  void _entrar(Map<String, dynamic> data) {
    final url = (data['daily_room_url'] ?? data['video_url'] ?? '').toString();
    if (url.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TeleconsultaRoomScreen(
          consultaId: data['id'],
          medicoId: widget.medicoId,
          roomUrl: url,
          pacienteUuid: (data['paciente_uuid'] ?? '').toString(),
          pacienteNombre: (data['paciente_nombre'] ?? 'Paciente').toString(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final asignada =
        data['estado'] == 'asignada' || data['estado'] == 'en_videollamada';

    return Scaffold(
      backgroundColor: ProPalette.bgBase,
      body: ProBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(PhosphorIconsRegular.arrowLeft,
                        color: ProPalette.textMain),
                  ),
                  Expanded(
                    child: Text(
                      'Teleconsulta #${data['id']}',
                      style: GoogleFonts.manrope(
                        color: ProPalette.textMain,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ProHeroCard(
                icon: _esDomicilio
                    ? PhosphorIconsRegular.houseLine
                    : PhosphorIconsFill.videoCamera,
                eyebrow:
                    _esDomicilio ? 'Atencion a domicilio' : 'Atencion online',
                title: _ubicacion(data),
                subtitle: asignada
                    ? 'La sala Daily ya esta lista para ingresar.'
                    : _esDomicilio
                        ? 'Acepta solo si podes salir hacia el domicilio ahora.'
                        : 'Revisa el motivo y acepta si podes atender ahora.',
              ),
              const SizedBox(height: 14),
              ProGlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionTitle('Motivo de consulta'),
                    const SizedBox(height: 8),
                    Text(
                      (data['motivo'] ?? '-').toString(),
                      style: GoogleFonts.manrope(
                        color: ProPalette.textMain,
                        fontSize: 15,
                        height: 1.45,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _infoRow(
                      icon: PhosphorIconsRegular.fileText,
                      label: 'Certificado',
                      value: data['necesita_certificado'] == true
                          ? 'Sí requiere'
                          : 'No requiere',
                    ),
                    _infoRow(
                      icon: PhosphorIconsRegular.pulse,
                      label: 'Estado',
                      value: (data['estado'] ?? '-').toString(),
                    ),
                    if (asignada)
                      _infoRow(
                        icon: PhosphorIconsRegular.identificationCard,
                        label: 'Paciente',
                        value: (data['paciente_uuid'] ?? '-').toString(),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              ProPrimaryButton(
                icon: asignada
                    ? PhosphorIconsRegular.videoCamera
                    : PhosphorIconsRegular.checkCircle,
                label: asignada
                    ? 'Entrar a videollamada'
                    : _esDomicilio
                        ? 'Aceptar consulta'
                        : 'Aceptar teleconsulta',
                busy: _aceptando,
                onTap: _aceptando
                    ? null
                    : asignada
                        ? () => _entrar(data)
                        : _aceptar,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Text(
      text,
      style: GoogleFonts.manrope(
        color: ProPalette.primary,
        fontSize: 12,
        fontWeight: FontWeight.w900,
      ),
    );
  }

  Widget _infoRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.045),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Row(
        children: [
          Icon(icon, color: ProPalette.primary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.manrope(
                color: ProPalette.textMuted,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.manrope(
                color: ProPalette.textMain,
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
