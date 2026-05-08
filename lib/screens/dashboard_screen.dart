import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../globals.dart';
import '../widgets/pro_ui.dart';

class DashboardScreen extends StatefulWidget {
  final String medicoId;

  const DashboardScreen({
    super.key,
    required this.medicoId,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool cargando = true;

  String tipo = 'medico';
  String periodo = '';

  int consultasTotales = 0;
  int consultasDiurnasEfectivo = 0;
  int consultasNocturnasEfectivo = 0;
  int consultasDiurnasTarjeta = 0;
  int consultasNocturnasTarjeta = 0;
  int teleconsultasTotales = 0;
  double teleconsultasNeto = 0;

  double saldo = 0;
  double cobradoEfectivo = 0;
  double porCobrar = 0;
  double comisionPendiente = 0;

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  Future<void> _cargarDatos() async {
    if (mounted) setState(() => cargando = true);

    try {
      final statsRes = await http
          .get(Uri.parse('$API_URL/auth/medico/${widget.medicoId}/stats'));
      final saldoRes = await http
          .get(Uri.parse('$API_URL/medicos/${widget.medicoId}/saldo'));
      final teleRes = await http
          .get(Uri.parse('$API_URL/medicos/${widget.medicoId}/teleconsulta-stats'));

      if (statsRes.statusCode == 200) {
        final data = jsonDecode(statsRes.body) as Map<String, dynamic>;
        final tipoApi =
            (data['tipo'] ?? 'medico').toString().toLowerCase().trim();

        tipo = (tipoApi == 'enfermero') ? 'enfermero' : 'medico';
        periodo = (data['periodo'] ?? '').toString();
        consultasTotales = (data['consultas'] ?? 0) as int;
        consultasDiurnasEfectivo =
            (data['consultas_diurnas_efectivo'] ?? 0) as int;
        consultasNocturnasEfectivo =
            (data['consultas_nocturnas_efectivo'] ?? 0) as int;
        consultasDiurnasTarjeta =
            (data['consultas_diurnas_tarjeta'] ?? 0) as int;
        consultasNocturnasTarjeta =
            (data['consultas_nocturnas_tarjeta'] ?? 0) as int;
      }

      if (saldoRes.statusCode == 200) {
        final saldoData = jsonDecode(saldoRes.body) as Map<String, dynamic>;
        saldo = double.tryParse('${saldoData['saldo']}') ?? 0;
      } else {
        saldo = 0;
      }

      if (teleRes.statusCode == 200) {
        final teleData = jsonDecode(teleRes.body) as Map<String, dynamic>;
        teleconsultasTotales = (teleData['total'] ?? 0) as int;
        teleconsultasNeto    = double.tryParse('${teleData['neto_estimado']}') ?? 0;
      }

      cobradoEfectivo = _calcularCobradoEfectivo();
      porCobrar = saldo > 0 ? saldo : 0;
      comisionPendiente = saldo < 0 ? saldo.abs() : 0;
    } catch (e) {
      debugPrint('Error cargando dashboard simple: $e');
    }

    if (!mounted) return;
    setState(() => cargando = false);
  }

  double _calcularCobradoEfectivo() {
    final tarifaDiurna = tipo == 'medico' ? 30000 : 20000;
    final tarifaNocturna = tipo == 'medico' ? 40000 : 30000;

    final total = (consultasDiurnasEfectivo * tarifaDiurna) +
        (consultasNocturnasEfectivo * tarifaNocturna);
    return total.toDouble();
  }

  int get _consultasEfectivo =>
      consultasDiurnasEfectivo + consultasNocturnasEfectivo;

  int get _consultasDigitales =>
      consultasDiurnasTarjeta + consultasNocturnasTarjeta;

  String _money(double value) => '\$${value.toStringAsFixed(0)}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ProBackground(
        child: cargando
            ? const Center(
                child: CircularProgressIndicator(color: ProPalette.primary),
              )
            : SafeArea(
                child: RefreshIndicator(
                  color: ProPalette.primary,
                  backgroundColor: ProPalette.bgSurface,
                  onRefresh: _cargarDatos,
                  child: ListView(
                    physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                    children: [
                      _buildTopBar(),
                      const SizedBox(height: 14),
                      _buildHero(),
                      const SizedBox(height: 16),
                      _buildMiniStatsStrip(),
                      const SizedBox(height: 18),
                      _buildSummaryCards(),
                      const SizedBox(height: 18),
                      _buildExplicacionCard(),
                      const SizedBox(height: 18),
                      _buildDetalleCard(),
                      const SizedBox(height: 22),
                      ProPrimaryButton(
                        icon: PhosphorIconsRegular.arrowClockwise,
                        label: 'Actualizar resumen',
                        onTap: _cargarDatos,
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Row(
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.04),
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withOpacity(0.08),
            ),
          ),
          child: IconButton(
            onPressed: () {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              }
            },
            icon: Icon(
              PhosphorIconsRegular.arrowLeft,
              color: ProPalette.textMain,
            ),
          ),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white.withOpacity(0.08)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                PhosphorIconsRegular.calendarDots,
                size: 15,
                color: ProPalette.accent,
              ),
              const SizedBox(width: 8),
              Text(
                periodo.isEmpty ? 'Resumen actual' : periodo,
                style: GoogleFonts.manrope(
                  color: ProPalette.textMain,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    ).animate().fadeIn(duration: 260.ms);
  }

  Widget _buildHero() {
    return ProGlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 56,
                width: 56,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: LinearGradient(
                    colors: [
                      ProPalette.accent.withOpacity(0.95),
                      ProPalette.secondary.withOpacity(0.82),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: const Icon(
                  PhosphorIconsRegular.wallet,
                  color: Color(0xFF032229),
                  size: 28,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ProEyebrow(text: 'Liquidacion clara'),
                    const SizedBox(height: 6),
                    Text(
                      'Lo importante de esta semana',
                      style: GoogleFonts.manrope(
                        color: ProPalette.textMain,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            periodo.isEmpty
                ? 'Un resumen simple para saber que cobraste, que te deben y que debes.'
                : 'Periodo informado: $periodo',
            style: GoogleFonts.manrope(
              color: ProPalette.textMuted,
              fontSize: 14,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _heroMetric(
                  label: 'Saldo DocYa',
                  value: _money(saldo),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _heroMetric(
                  label: 'Consultas',
                  value: '$consultasTotales',
                ),
              ),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(duration: 320.ms).slideY(begin: 0.08);
  }

  Widget _heroMetric({required String label, required String value}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.manrope(
              color: ProPalette.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: GoogleFonts.manrope(
              color: ProPalette.textMain,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniStatsStrip() {
    return Row(
      children: [
        Expanded(
          child: _miniStatCard(
            label: 'Efectivo',
            value: '$_consultasEfectivo',
            icon: PhosphorIconsRegular.money,
            accent: ProPalette.primary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _miniStatCard(
            label: 'App',
            value: '$_consultasDigitales',
            icon: PhosphorIconsRegular.creditCard,
            accent: const Color(0xFF7DD3FC),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _miniStatCard(
            label: 'Rol',
            value: tipo == 'medico' ? 'Medico' : 'Enfermero',
            icon: PhosphorIconsRegular.stethoscope,
            accent: const Color(0xFFF5B971),
          ),
        ),
        if (tipo == 'medico') ...[
          const SizedBox(width: 12),
          Expanded(
            child: _miniStatCard(
              label: 'Teleconsultas',
              value: '$teleconsultasTotales',
              icon: PhosphorIconsRegular.videoCamera,
              accent: const Color(0xFFA78BFA),
            ),
          ),
        ],
      ],
    ).animate().fadeIn(duration: 320.ms, delay: 40.ms).slideY(begin: 0.08);
  }

  Widget _miniStatCard({
    required String label,
    required String value,
    required IconData icon,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent, size: 18),
          const SizedBox(height: 14),
          Text(
            label,
            style: GoogleFonts.manrope(
              color: ProPalette.textMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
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

  Widget _buildSummaryCards() {
    return Column(
      children: [
        _moneyCard(
          title: 'Cobrado en efectivo',
          amount: cobradoEfectivo,
          helper:
              'Es lo que recibiste directamente de los pacientes en consultas en efectivo.',
          icon: PhosphorIconsRegular.money,
          accent: const Color(0xFF14B8A6),
        ),
        const SizedBox(height: 14),
        _moneyCard(
          title: 'Tenes por cobrar',
          amount: porCobrar,
          helper: 'Es lo que DocYa todavia tiene que pagarte.',
          icon: PhosphorIconsRegular.bank,
          accent: const Color(0xFF71F8E4),
        ),
        const SizedBox(height: 14),
        _moneyCard(
          title: 'Comision pendiente',
          amount: comisionPendiente,
          helper:
              'Es lo que quedo pendiente de tus consultas cobradas en efectivo.',
          icon: PhosphorIconsRegular.warningCircle,
          accent: const Color(0xFFFF7B72),
          danger: true,
        ),
      ],
    );
  }

  Widget _buildExplicacionCard() {
    return ProGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ProEyebrow(text: 'Como leer este resumen'),
          const SizedBox(height: 10),
          Text(
            'Si cobraste en efectivo, ese dinero ya lo tenes vos. Si el saldo te da positivo, DocYa te debe pagar. Si te da negativo, tenes comision pendiente con DocYa.',
            style: GoogleFonts.manrope(
              color: ProPalette.textMain,
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 320.ms, delay: 60.ms).slideY(begin: 0.08);
  }

  Widget _buildDetalleCard() {
    return ProGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ProEyebrow(text: 'Detalle rapido'),
          const SizedBox(height: 12),
          _detailRow(
            'Consultas totales',
            '$consultasTotales',
            PhosphorIconsRegular.calendarCheck,
          ),
          const SizedBox(height: 10),
          _detailRow(
            'Consultas cobradas en efectivo',
            '$_consultasEfectivo',
            PhosphorIconsRegular.money,
          ),
          const SizedBox(height: 10),
          _detailRow(
            'Consultas cobradas por la app',
            '$_consultasDigitales',
            PhosphorIconsRegular.creditCard,
          ),
          const SizedBox(height: 10),
          _detailRow(
            'Rol',
            tipo == 'medico' ? 'Medico' : 'Enfermero',
            PhosphorIconsRegular.stethoscope,
          ),
          if (tipo == 'medico') ...[
            const SizedBox(height: 10),
            _detailRow(
              'Teleconsultas esta semana',
              '$teleconsultasTotales',
              PhosphorIconsRegular.videoCamera,
            ),
            if (teleconsultasTotales > 0) ...[
              const SizedBox(height: 10),
              _detailRow(
                'Neto estimado teleconsultas',
                _money(teleconsultasNeto),
                PhosphorIconsRegular.wallet,
              ),
            ],
          ],
        ],
      ),
    ).animate().fadeIn(duration: 320.ms, delay: 100.ms).slideY(begin: 0.08);
  }

  Widget _moneyCard({
    required String title,
    required double amount,
    required String helper,
    required IconData icon,
    required Color accent,
    bool danger = false,
  }) {
    return ProGlassCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: accent.withOpacity(0.14),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(icon, color: accent, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: accent.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: accent.withOpacity(0.20)),
                  ),
                  child: Text(
                    danger ? 'Pendiente' : 'Actualizado',
                    style: GoogleFonts.manrope(
                      color: accent,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  style: GoogleFonts.manrope(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _money(amount),
                  style: GoogleFonts.manrope(
                    color: danger ? accent : Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  helper,
                  style: GoogleFonts.manrope(
                    color: ProPalette.textMuted,
                    fontSize: 12.8,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: ProPalette.primary.withOpacity(0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: ProPalette.primary, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.manrope(
                color: ProPalette.textMuted,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            style: GoogleFonts.manrope(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
