import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../globals.dart';
import '../widgets/docya_snackbar.dart';
import '../widgets/patient_avatar.dart';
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
  String _filtro = 'todas';
  bool _mostrarBusqueda = false;
  final TextEditingController _busquedaController = TextEditingController();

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

  @override
  void dispose() {
    _busquedaController.dispose();
    super.dispose();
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

  List<Map<String, dynamic>> get _consultasVisibles {
    final query = _busquedaController.text.trim().toLowerCase();
    return _consultas.cast<Map<String, dynamic>>().where((consulta) {
      final canal = (consulta['canal_atencion'] ?? '').toString();
      final coincideFiltro = _filtro == 'todas' ||
          (_filtro == 'teleconsulta' && canal == 'teleconsulta') ||
          (_filtro == 'domicilio' && canal != 'teleconsulta');
      if (!coincideFiltro) return false;
      if (query.isEmpty) return true;
      return [
        consulta['paciente_nombre'],
        consulta['motivo'],
        consulta['id'],
      ].any((value) => value.toString().toLowerCase().contains(query));
    }).toList();
  }

  String _grupoFecha(Map<String, dynamic> consulta) {
    final parsed = DateTime.tryParse((consulta['creado_en'] ?? '').toString());
    if (parsed == null) return 'Consultas anteriores';
    final date = parsed.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final itemDay = DateTime(date.year, date.month, date.day);
    if (itemDay == today) return 'Hoy';
    if (itemDay == today.subtract(const Duration(days: 1))) return 'Ayer';
    return DateFormat("d 'de' MMMM", 'es_AR').format(date);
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
                  : _historialContenido(),
        ),
      ),
    );
  }

  Widget _historialContenido() {
    final consultas = _consultasVisibles;
    final grupos = <String, List<Map<String, dynamic>>>{};
    for (final consulta in consultas) {
      grupos.putIfAbsent(_grupoFecha(consulta), () => []).add(consulta);
    }

    return RefreshIndicator(
      color: ProPalette.primary,
      onRefresh: _cargarHistorial,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
        children: [
          Text(
            'Tu trazabilidad clínica, siempre disponible.',
            style: GoogleFonts.manrope(
              color: ProPalette.textMuted,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 18),
          _summaryStrip(),
          const SizedBox(height: 18),
          _filtrosBar(),
          if (_mostrarBusqueda) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _busquedaController,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              style: GoogleFonts.manrope(color: ProPalette.textMain),
              decoration: InputDecoration(
                hintText: 'Buscar paciente, motivo o consulta',
                prefixIcon: const Icon(PhosphorIconsRegular.magnifyingGlass),
                filled: true,
                fillColor: Colors.white.withValues(alpha: .05),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(
                    color: Colors.white.withValues(alpha: .12),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          if (consultas.isEmpty)
            const ProEmptyState(
              icon: PhosphorIconsRegular.magnifyingGlass,
              title: 'No hay consultas para este filtro',
              subtitle: 'Probá con otro tipo de atención o borrá la búsqueda.',
            )
          else
            for (final entry in grupos.entries) ...[
              _dateHeader(entry.key),
              const SizedBox(height: 10),
              for (final c in entry.value) ...[
                _consultaCard(
                  c,
                  (c['estado'] ?? 'desconocido').toString(),
                  _estadoColor((c['estado'] ?? 'desconocido').toString()),
                ),
                const SizedBox(height: 12),
              ],
            ],
          if (_hasMore) _loadMoreButton(),
        ],
      ),
    );
  }

  Widget _filtrosBar() => Row(
        children: [
          for (final item in const [
            ('todas', 'Todas'),
            ('teleconsulta', 'Teleconsulta'),
            ('domicilio', 'Domicilio'),
          ]) ...[
            _filterChip(item.$1, item.$2),
            const SizedBox(width: 8),
          ],
          IconButton(
            tooltip: 'Buscar',
            onPressed: () =>
                setState(() => _mostrarBusqueda = !_mostrarBusqueda),
            icon: Icon(
              _mostrarBusqueda
                  ? PhosphorIconsRegular.x
                  : PhosphorIconsRegular.magnifyingGlass,
            ),
            color: ProPalette.textMain,
          ),
        ],
      );

  Widget _filterChip(String value, String label) {
    final selected = _filtro == value;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _filtro = value),
        borderRadius: BorderRadius.circular(999),
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: selected
                ? ProPalette.primary.withValues(alpha: .18)
                : Colors.white.withValues(alpha: .04),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? ProPalette.primary
                  : Colors.white.withValues(alpha: .12),
            ),
          ),
          child: Text(
            label,
            style: GoogleFonts.manrope(
              color: selected ? ProPalette.primary : ProPalette.textMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }

  Widget _dateHeader(String label) => Text(
        label,
        style: GoogleFonts.manrope(
          color: ProPalette.textMain,
          fontSize: 14,
          fontWeight: FontWeight.w800,
        ),
      );

  Widget _loadMoreButton() => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: OutlinedButton.icon(
          onPressed: _loadingMore ? null : () => _cargarHistorial(append: true),
          icon: _loadingMore
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(PhosphorIconsRegular.plusCircle),
          label: Text(_loadingMore ? 'Cargando...' : 'Cargar 10 consultas más'),
        ),
      );

  Widget _summaryStrip() {
    final total = _consultas.length;
    final finalizadas = _consultas
        .where((item) => (item['estado'] ?? '').toString() == 'finalizada')
        .length;
    final enCurso = _consultas
        .where((item) => {
              'aceptada',
              'asignada',
              'en_camino',
              'en_domicilio',
              'en_videollamada',
            }.contains((item['estado'] ?? '').toString()))
        .length;
    final canceladas = _consultas
        .where((item) => {
              'rechazada',
              'cancelada_paciente',
              'cancelada_sin_medico',
              'expirada',
            }.contains((item['estado'] ?? '').toString()))
        .length;

    return Row(
      children: [
        Expanded(
          child: _summaryCard(
            label: 'Totales',
            value: '$total',
            icon: PhosphorIconsRegular.files,
            accent: ProPalette.textMain,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: _summaryCard(
            label: 'Finalizadas',
            value: '$finalizadas',
            icon: PhosphorIconsRegular.checkCircle,
            accent: const Color(0xFF22C55E),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: _summaryCard(
            label: 'En curso',
            value: '$enCurso',
            icon: PhosphorIconsRegular.heartbeat,
            accent: const Color(0xFFFACC15),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: _summaryCard(
            label: 'Canceladas',
            value: '$canceladas',
            icon: PhosphorIconsRegular.xCircle,
            accent: const Color(0xFFFB7185),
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
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent, size: 15),
          const SizedBox(height: 7),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.manrope(
              color: ProPalette.textMuted,
              fontSize: 8.2,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: GoogleFonts.manrope(
              color: ProPalette.textMain,
              fontSize: 16,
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
    final documento = (c['paciente_documento_numero'] ?? '').toString().trim();
    final tipoDocumento = switch (c['paciente_documento_tipo']) {
      'dni' => 'DNI',
      'pasaporte' => 'Pasaporte',
      _ => 'Documento',
    };
    final fecha = _fechaLegible(c['creado_en']);
    final esTele = _esTeleconsulta(c);
    final esOtraPersona = c['family_member_id'] != null ||
        (c['paciente_menor_nombre'] ?? '').toString().trim().isNotEmpty;
    // La foto pertenece al usuario de la cuenta. No se debe usar para un
    // familiar, porque podría ser la foto del solicitante y no del atendido.
    final fotoPaciente =
        esOtraPersona ? null : (c['paciente_foto_perfil'] ?? '').toString();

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
        borderRadius: BorderRadius.circular(20),
        child: ProGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PatientAvatar(
                    imageUrl: fotoPaciente,
                    name: paciente,
                    size: 44,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _canalBadge(esTele),
                            const SizedBox(width: 8),
                            Text(
                              '#${c['id']}',
                              style: GoogleFonts.manrope(
                                color: ProPalette.textMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          paciente,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.manrope(
                            color: ProPalette.textMain,
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            height: 1.3,
                          ),
                        ),
                        if (documento.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            '$tipoDocumento $documento',
                            style: GoogleFonts.manrope(
                              color: ProPalette.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  _statusPill(estado, color),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                motivo,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.manrope(
                  color: ProPalette.textMuted,
                  fontSize: 13.5,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    PhosphorIconsRegular.calendarBlank,
                    color: ProPalette.textMuted.withOpacity(0.6),
                    size: 14,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                      child: Text(fecha,
                          style: GoogleFonts.manrope(
                              color: ProPalette.textMuted.withOpacity(0.7),
                              fontSize: 12.5))),
                  Icon(PhosphorIconsRegular.caretRight,
                      color: ProPalette.textMuted, size: 16),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _canalBadge(bool esTele) {
    final color = esTele ? const Color(0xFF60A5FA) : const Color(0xFFA78BFA);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        esTele ? 'TELECONSULTA' : 'DOMICILIO',
        style: GoogleFonts.manrope(
            color: color, fontSize: 9, fontWeight: FontWeight.w800),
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
}
