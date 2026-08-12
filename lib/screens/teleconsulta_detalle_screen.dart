import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../globals.dart';
import '../services/consulta_navigation.dart';
import '../services/expired_session_handler.dart';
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
    final d = (data['direccion'] ?? '').toString().trim();
    if (d.isNotEmpty) return d;
    return '${data['localidad'] ?? '-'}, ${data['provincia'] ?? '-'}';
  }

  Color get _accent =>
      _esDomicilio ? ProPalette.primary : const Color(0xFF818CF8);

  bool _esPediatrica(Map<String, dynamic> data) =>
      (data['categoria_consulta'] ?? '').toString() == 'pediatria';

  String _menorDetalle(Map<String, dynamic> data) {
    final partes = [
      if ((data['paciente_menor_dni'] ?? '').toString().trim().isNotEmpty)
        'DNI ${data['paciente_menor_dni']}',
      if ((data['paciente_menor_fecha_nacimiento'] ?? '')
          .toString()
          .trim()
          .isNotEmpty)
        'Nac. ${data['paciente_menor_fecha_nacimiento']}',
      if ((data['paciente_menor_sexo'] ?? '').toString().trim().isNotEmpty)
        'Sexo ${data['paciente_menor_sexo']}',
    ];
    return partes.join(' - ');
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

    if (res.statusCode == 401) {
      await handleExpiredMedicalSession(context);
      return;
    }

    if (res.statusCode != 200) {
      final detail = res.body.isNotEmpty
          ? (jsonDecode(res.body)['detail'] ?? 'No se pudo aceptar').toString()
          : 'No se pudo aceptar la consulta';
      DocYaSnackbar.show(
        context,
        title: 'No disponible',
        message: detail,
        type: SnackType.warning,
      );
      return;
    }

    if (_esDomicilio) {
      Navigator.of(context).pushReplacement(
        buildConsultaRoute(
          data: {
            ...widget.consulta,
            'estado': 'aceptada',
            'medico_id': widget.medicoId,
          },
          profesionalId: widget.medicoId.toString(),
        ),
      );
      return;
    }

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    setState(() => _detalle = data);
    await _entrar(data);
  }

  Future<void> _entrar(Map<String, dynamic> data) async {
    final url = (data['daily_room_url'] ?? data['video_url'] ?? '').toString();
    if (url.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('consulta_activa_id', data['id'].toString());
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TeleconsultaRoomScreen(
          consultaId: data['id'],
          medicoId: widget.medicoId,
          roomUrl: url,
          pacienteUuid: (data['paciente_uuid'] ?? '').toString(),
          pacienteNombre: (data['paciente_nombre'] ?? 'Paciente').toString(),
          pacienteMenorNombre: (data['paciente_menor_nombre'] ?? '').toString(),
          pacienteMenorDni: (data['paciente_menor_dni'] ?? '').toString(),
          pacienteMenorFechaNacimiento:
              (data['paciente_menor_fecha_nacimiento'] ?? '').toString(),
          pacienteMenorSexo: (data['paciente_menor_sexo'] ?? '').toString(),
          responsableVinculo: (data['responsable_vinculo'] ?? '').toString(),
          categoriaConsulta: (data['categoria_consulta'] ?? '').toString(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final asignada =
        data['estado'] == 'asignada' || data['estado'] == 'en_videollamada';
    final accent = _accent;
    final motivo = (data['motivo'] ?? '-').toString();

    return Scaffold(
      backgroundColor: ProPalette.bgBase,
      body: ProBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(PhosphorIconsRegular.arrowLeft,
                          color: ProPalette.textMain),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: accent.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: accent.withOpacity(0.35)),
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
                          const SizedBox(width: 6),
                          Text(
                            _esDomicilio ? 'DOMICILIO' : 'TELECONSULTA',
                            style: GoogleFonts.manrope(
                              color: accent,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '#${data['id']}',
                      style: GoogleFonts.manrope(
                        color: ProPalette.textMuted,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              // Contenido scrollable
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
                  children: [
                    // Card de ubicación/tipo
                    ProGlassCard(
                      child: Row(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: accent.withOpacity(0.14),
                              shape: BoxShape.circle,
                              border:
                                  Border.all(color: accent.withOpacity(0.3)),
                            ),
                            child: Icon(
                              _esDomicilio
                                  ? PhosphorIconsFill.houseLine
                                  : PhosphorIconsFill.videoCamera,
                              color: accent,
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  asignada
                                      ? 'Sala lista para ingresar'
                                      : _esDomicilio
                                          ? 'Consulta a domicilio'
                                          : 'Consulta online',
                                  style: GoogleFonts.manrope(
                                    color: ProPalette.textMuted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  _ubicacion(data),
                                  style: GoogleFonts.manrope(
                                    color: ProPalette.textMain,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    height: 1.25,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Motivo
                    ProGlassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(PhosphorIconsRegular.heartbeat,
                                  color: accent, size: 16),
                              const SizedBox(width: 6),
                              Text(
                                'MOTIVO DE CONSULTA',
                                style: GoogleFonts.manrope(
                                  color: accent,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            motivo,
                            style: GoogleFonts.manrope(
                              color: ProPalette.textMain,
                              fontSize: 15.5,
                              height: 1.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (_esPediatrica(data) &&
                        (data['paciente_menor_nombre'] ?? '')
                            .toString()
                            .trim()
                            .isNotEmpty) ...[
                      ProGlassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(PhosphorIconsRegular.babyCarriage,
                                    color: accent, size: 16),
                                const SizedBox(width: 6),
                                Text(
                                  'PACIENTE PEDIATRICO',
                                  style: GoogleFonts.manrope(
                                    color: accent,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              (data['paciente_menor_nombre'] ?? '').toString(),
                              style: GoogleFonts.manrope(
                                color: ProPalette.textMain,
                                fontSize: 16,
                                height: 1.35,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            if (_menorDetalle(data).isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                _menorDetalle(data),
                                style: GoogleFonts.manrope(
                                  color: ProPalette.textMuted,
                                  fontSize: 13,
                                  height: 1.35,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                            const SizedBox(height: 6),
                            Text(
                              'Responsable: ${data['paciente_nombre'] ?? 'Paciente'}'
                              '${(data['responsable_vinculo'] ?? '').toString().trim().isEmpty ? '' : ' - ${data['responsable_vinculo']}'}',
                              style: GoogleFonts.manrope(
                                color: ProPalette.textMuted,
                                fontSize: 12.5,
                                height: 1.35,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    // Info rows
                    ProGlassCard(
                      child: Column(
                        children: [
                          _infoRow(
                            icon: PhosphorIconsRegular.fileText,
                            label: 'Certificado',
                            value: data['necesita_certificado'] == true
                                ? 'Sí requiere'
                                : 'No requiere',
                            valueColor: data['necesita_certificado'] == true
                                ? const Color(0xFFF59E0B)
                                : ProPalette.textMuted,
                          ),
                          _divider(),
                          _infoRow(
                            icon: PhosphorIconsRegular.pulse,
                            label: 'Estado',
                            value: _estadoLabel(
                                (data['estado'] ?? '-').toString()),
                          ),
                          if (_esDomicilio && data['distancia_km'] != null) ...[
                            _divider(),
                            _infoRow(
                              icon: PhosphorIconsRegular.car,
                              label: 'Distancia',
                              value: '${data['distancia_km']} km',
                            ),
                          ],
                          if (!_esDomicilio) ...[
                            _divider(),
                            _infoRow(
                              icon: PhosphorIconsRegular.globe,
                              label: 'Modalidad',
                              value: 'Video online',
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],
                ),
              ),
              // Botón aceptar fijo abajo
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
                  child: _BotonAceptar(
                    asignada: asignada,
                    esDomicilio: _esDomicilio,
                    aceptando: _aceptando,
                    accent: accent,
                    onTap: _aceptando
                        ? null
                        : asignada
                            ? () => _entrar(data)
                            : _aceptar,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _divider() => Divider(
        color: Colors.white.withOpacity(0.07),
        height: 1,
        thickness: 1,
      );

  Widget _infoRow({
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Icon(icon, color: ProPalette.primary.withOpacity(0.8), size: 18),
          const SizedBox(width: 10),
          Text(
            label,
            style: GoogleFonts.manrope(
              color: ProPalette.textMuted,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: GoogleFonts.manrope(
              color: valueColor ?? ProPalette.textMain,
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  String _estadoLabel(String estado) {
    switch (estado) {
      case 'buscando_medico':
        return 'Buscando profesional';
      case 'asignada':
        return 'Asignada';
      case 'en_videollamada':
        return 'En videollamada';
      case 'pendiente':
        return 'Pendiente';
      default:
        return estado;
    }
  }
}

class _BotonAceptar extends StatelessWidget {
  final bool asignada;
  final bool esDomicilio;
  final bool aceptando;
  final Color accent;
  final VoidCallback? onTap;

  const _BotonAceptar({
    required this.asignada,
    required this.esDomicilio,
    required this.aceptando,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final label = asignada
        ? 'Entrar a videollamada'
        : esDomicilio
            ? 'Aceptar y salir al domicilio'
            : 'Aceptar teleconsulta';

    final icon = asignada
        ? PhosphorIconsFill.videoCamera
        : PhosphorIconsFill.checkCircle;

    final List<Color> gradientColors = asignada
        ? [const Color(0xFF818CF8), const Color(0xFF6366F1)]
        : esDomicilio
            ? [ProPalette.primary, const Color(0xFF0EA5E9)]
            : [const Color(0xFF818CF8), ProPalette.primary];

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          height: 60,
          decoration: BoxDecoration(
            gradient: onTap == null
                ? null
                : LinearGradient(
                    colors: gradientColors,
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
            color: onTap == null ? Colors.white12 : null,
            borderRadius: BorderRadius.circular(22),
            boxShadow: onTap == null
                ? null
                : [
                    BoxShadow(
                      color: gradientColors.first.withOpacity(0.35),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
          ),
          child: Center(
            child: aceptando
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, color: Colors.white, size: 22),
                      const SizedBox(width: 10),
                      Text(
                        label,
                        style: GoogleFonts.manrope(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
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
