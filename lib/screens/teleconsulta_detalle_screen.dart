import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../globals.dart';
import '../services/active_consultation_service.dart';
import '../services/consulta_navigation.dart';
import '../services/expired_session_handler.dart';
import '../widgets/docya_snackbar.dart';
import '../widgets/pro_ui.dart';
import 'chat_medico_screen.dart';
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
  int? _gananciaEstimada;

  Map<String, dynamic> get _data => _detalle ?? widget.consulta;

  bool get _esDomicilio =>
      (_data['canal_atencion'] ?? '').toString() == 'domicilio';

  bool get _muestraImporteDomicilio {
    final metodo = (_data['metodo_pago'] ?? '').toString().toLowerCase();
    return metodo == 'efectivo' || metodo == 'transferencia';
  }

  String _ubicacion(Map<String, dynamic> data) {
    final d = (data['direccion'] ?? '').toString().trim();
    if (d.isNotEmpty) return d;
    return '${data['localidad'] ?? '-'}, ${data['provincia'] ?? '-'}';
  }

  Color get _accent =>
      _esDomicilio ? ProPalette.primary : const Color(0xFF818CF8);

  bool _esPediatrica(Map<String, dynamic> data) =>
      (data['categoria_consulta'] ?? '').toString() == 'pediatria';

  bool _esOtraPersona(Map<String, dynamic> data) =>
      data['family_member_id'] != null ||
      (data['paciente_menor_nombre'] ?? '').toString().trim().isNotEmpty;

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

  String _nombrePaciente(Map<String, dynamic> data) {
    if (_esOtraPersona(data)) {
      final nombre = (data['paciente_menor_nombre'] ?? '').toString().trim();
      if (nombre.isNotEmpty) return nombre;
    }
    return (data['paciente_nombre'] ?? 'Paciente').toString();
  }

  Widget _avatarPaciente(Map<String, dynamic> data) {
    // La foto pertenece al titular de la cuenta. No se reutiliza cuando la
    // atención es para un familiar, porque podría no corresponder al paciente.
    final foto = _esOtraPersona(data)
        ? ''
        : (data['paciente_foto_perfil'] ?? data['foto_perfil'] ?? '')
            .toString()
            .trim();

    return Container(
      width: 52,
      height: 52,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _accent.withOpacity(0.14),
        shape: BoxShape.circle,
        border: Border.all(color: _accent.withOpacity(0.30)),
      ),
      child: foto.isEmpty
          ? Icon(PhosphorIconsRegular.user, color: _accent, size: 25)
          : Image.network(
              foto,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  Icon(PhosphorIconsRegular.user, color: _accent, size: 25),
            ),
    );
  }

  @override
  void initState() {
    super.initState();
    _cargarDetalle();
    if (_esDomicilio) _cargarTarifa();
  }

  Future<void> _cargarDetalle() async {
    try {
      final res = await http.get(
        Uri.parse(_esDomicilio
            ? '$API_URL/consultas/${widget.consulta['id']}'
            : '$API_URL/teleconsultas/${widget.consulta['id']}?medico_id=${widget.medicoId}'),
        headers: {
          'Authorization':
              'Bearer ${(await SharedPreferences.getInstance()).getString('auth_token_medico') ?? ''}',
        },
      );
      if (res.statusCode != 200 || !mounted) return;
      final remoto = jsonDecode(res.body) as Map<String, dynamic>;
      final distanciaLista = double.tryParse(
        (widget.consulta['distancia_km'] ?? '').toString(),
      );
      final distanciaRemota = double.tryParse(
        (remoto['distancia_km'] ?? '').toString(),
      );
      final conservarDistanciaLista =
          (distanciaRemota == null || distanciaRemota <= 0) &&
              distanciaLista != null &&
              distanciaLista > 0;
      setState(
        () => _detalle = {
          ...widget.consulta,
          ...remoto,
          if (conservarDistanciaLista)
            'distancia_km': widget.consulta['distancia_km'],
        },
      );
    } catch (_) {}
  }

  Future<void> _cargarTarifa() async {
    if (_data['monto_profesional'] != null ||
        _data['neto_profesional'] != null) {
      return;
    }
    final tipo = (_data['tipo'] ?? 'medico').toString().toLowerCase();
    final endpoint = tipo == 'enfermero'
        ? '/tarifas/consulta-enfermero'
        : '/tarifas/consulta-medico';
    try {
      final res = await http.get(Uri.parse('$API_URL$endpoint'));
      if (res.statusCode != 200 || !mounted) return;
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      final ganancia = int.tryParse(
        (body['monto_profesional'] ?? body['neto_profesional'] ?? '')
            .toString(),
      );
      if (ganancia != null) setState(() => _gananciaEstimada = ganancia);
    } catch (_) {}
  }

  String _pesos(int monto) {
    final digits = monto.toString();
    final formatted = digits.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
    return '\$$formatted';
  }

  Future<void> _abrirGoogleMaps() async {
    final lat = double.tryParse((_data['lat'] ?? '').toString());
    final lng = double.tryParse((_data['lng'] ?? '').toString());
    final destination =
        lat != null && lng != null ? '$lat,$lng' : _ubicacion(_data);
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${Uri.encodeComponent(destination)}',
    );
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      DocYaSnackbar.show(
        context,
        title: 'No se pudo abrir Maps',
        message: 'Podés copiar la dirección: ${_ubicacion(_data)}',
        type: SnackType.warning,
      );
    }
  }

  Future<void> _aceptar() async {
    if (_aceptando) return;
    setState(() => _aceptando = true);
    final activeService = ActiveConsultationService.instance;
    final permitido = await activeService.reservarAceptacion(
      widget.medicoId.toString(),
      esTeleconsulta: !_esDomicilio,
    );
    if (!permitido) {
      if (!mounted) return;
      setState(() => _aceptando = false);
      DocYaSnackbar.show(
        context,
        title: 'No se puede aceptar otra consulta',
        message: activeService.current != null
            ? 'Finalizá la consulta actual antes de aceptar otra.'
            : 'No pudimos verificar si tenés una consulta activa. Reintentá cuando tengas conexión.',
        type: SnackType.warning,
      );
      return;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token_medico') ?? '';
      final domicilio = activeService.current;
      final paralelo = !_esDomicilio &&
          domicilio?.estado == 'en_camino' &&
          domicilio?.esTeleconsulta == false;
      final res = await http.post(
        Uri.parse(
          _esDomicilio
              ? '$API_URL/consultas/${widget.consulta['id']}/aceptar'
              : '$API_URL/teleconsultas/${widget.consulta['id']}/aceptar',
        ),
        headers: {
          'Content-Type': 'application/json',
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'medico_id': widget.medicoId,
          if (!_esDomicilio) 'admite_teleconsulta_en_camino': true,
        }),
      );
      if (res.statusCode == 200 && paralelo && domicilio != null) {
        await activeService.guardarDomicilioParaRetomar(
          widget.medicoId.toString(),
          domicilio.consultaId,
        );
      }
      if (!mounted) return;
      setState(() => _aceptando = false);

      if (res.statusCode == 401) {
        await handleExpiredMedicalSession(context);
        return;
      }

      if (res.statusCode != 200) {
        final detail = res.body.isNotEmpty
            ? (jsonDecode(res.body)['detail'] ?? 'No se pudo aceptar')
                .toString()
            : 'No se pudo aceptar la consulta';
        DocYaSnackbar.show(
          context,
          title: 'No disponible',
          message: detail,
          type: SnackType.warning,
        );
        return;
      }

      await activeService.refrescar(widget.medicoId.toString());
      if (!mounted) return;
      if (_esDomicilio) {
        Navigator.of(context).pushReplacement(
          buildConsultaRoute(
            data: {
              ..._data,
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
    } catch (_) {
      if (!mounted) return;
      setState(() => _aceptando = false);
      DocYaSnackbar.show(
        context,
        title: 'Error de conexión',
        message: 'No se pudo confirmar la aceptación. Intentá nuevamente.',
        type: SnackType.error,
      );
    } finally {
      activeService.liberarReservaAceptacion();
    }
  }

  Future<void> _entrar(Map<String, dynamic> data) async {
    if (data['medico_id']?.toString() != widget.medicoId.toString()) {
      DocYaSnackbar.show(context,
          title: 'No disponible',
          message: 'Esta teleconsulta fue tomada por otro médico.',
          type: SnackType.warning);
      return;
    }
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
          pacienteTelefono: (data['paciente_telefono'] ?? '').toString(),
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
    final honorarioConfirmado = int.tryParse(
      (data['monto_profesional'] ?? data['neto_profesional'] ?? '').toString(),
    );
    final honorarioOfrecido =
        honorarioConfirmado ?? (_esDomicilio ? _gananciaEstimada : null);
    final importeDomicilio = int.tryParse(
      (data['monto_a_cobrar'] ?? data['precio_final'] ?? '').toString(),
    );
    final asignada =
        (data['estado'] == 'asignada' || data['estado'] == 'en_videollamada') &&
            data['medico_id']?.toString() == widget.medicoId.toString();
    final consultaId = int.tryParse(data['id'].toString());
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
                      icon: const Icon(
                        PhosphorIconsRegular.arrowLeft,
                        color: ProPalette.textMain,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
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
                    ProGlassCard(
                      child: Row(
                        children: [
                          _avatarPaciente(data),
                          const SizedBox(width: 13),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'PACIENTE',
                                  style: GoogleFonts.manrope(
                                    color: accent,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  _nombrePaciente(data),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.manrope(
                                    color: ProPalette.textMain,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                if (data['paciente_edad'] != null &&
                                    data['paciente_edad'].toString().isNotEmpty)
                                  Text(
                                    '${data['paciente_edad']} años',
                                    style: GoogleFonts.manrope(
                                      color: ProPalette.textMuted,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Card de ubicación/tipo
                    ProGlassCard(
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: accent.withOpacity(0.14),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: accent.withOpacity(0.3),
                                  ),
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
                          if (_esDomicilio) ...[
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: _abrirGoogleMaps,
                                icon: const Icon(PhosphorIconsRegular.mapPin),
                                label: const Text(
                                  'Ver ubicación en Google Maps',
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: accent,
                                  side: BorderSide(
                                    color: accent.withOpacity(0.45),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  textStyle: GoogleFonts.manrope(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (_esDomicilio &&
                        (data['indicaciones_domicilio'] ?? '')
                            .toString()
                            .trim()
                            .isNotEmpty) ...[
                      ProGlassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  PhosphorIconsRegular.doorOpen,
                                  color: accent,
                                  size: 17,
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  'INDICACIONES PARA LLEGAR',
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
                              data['indicaciones_domicilio'].toString(),
                              style: GoogleFonts.manrope(
                                color: ProPalette.textMain,
                                fontSize: 15.5,
                                height: 1.45,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    // Motivo
                    ProGlassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                PhosphorIconsRegular.heartbeat,
                                color: accent,
                                size: 16,
                              ),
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
                    if (_esOtraPersona(data) &&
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
                                Icon(
                                  _esPediatrica(data)
                                      ? PhosphorIconsRegular.babyCarriage
                                      : PhosphorIconsRegular.user,
                                  color: accent,
                                  size: 16,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _esPediatrica(data)
                                      ? 'PACIENTE PEDIATRICO'
                                      : 'PACIENTE',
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
                              'Solicitado por: ${data['solicitante_nombre'] ?? data['paciente_nombre'] ?? 'Paciente'}'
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
                              (data['estado'] ?? '-').toString(),
                            ),
                          ),
                          if (data['paciente_edad'] != null &&
                              data['paciente_edad'].toString().isNotEmpty) ...[
                            _divider(),
                            _infoRow(
                              icon: PhosphorIconsRegular.user,
                              label: 'Edad del paciente',
                              value: '${data['paciente_edad']} años',
                            ),
                          ],
                          if (_esDomicilio &&
                              _muestraImporteDomicilio &&
                              importeDomicilio != null) ...[
                            _divider(),
                            _infoRow(
                              icon: PhosphorIconsRegular.currencyDollar,
                              label: (data['metodo_pago'] ?? '')
                                          .toString()
                                          .toLowerCase() ==
                                      'efectivo'
                                  ? 'Total a cobrar en efectivo'
                                  : 'Total de la transferencia',
                              value: _pesos(importeDomicilio),
                              valueColor: const Color(0xFF4ADE80),
                            ),
                          ],
                          if (honorarioOfrecido != null) ...[
                            _divider(),
                            _infoRow(
                              icon: PhosphorIconsRegular.wallet,
                              label: honorarioConfirmado == null
                                  ? 'Tu honorario estimado'
                                  : 'Tu honorario',
                              value: _pesos(honorarioOfrecido),
                              valueColor: accent,
                            ),
                          ],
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
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (asignada && !_esDomicilio && consultaId != null)
                        OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => ChatMedicoScreen(
                                consultaId: consultaId,
                                medicoId: widget.medicoId,
                                nombreMedico: '',
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.chat_outlined),
                          label: const Text('Abrir chat'),
                        ),
                      _BotonAceptar(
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
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _divider() =>
      Divider(color: Colors.white.withOpacity(0.07), height: 1, thickness: 1);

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
