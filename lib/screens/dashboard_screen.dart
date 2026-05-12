import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../globals.dart';
import 'regularizar_saldo_screen.dart';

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
  static const _ink = Color(0xFF071827);
  static const _muted = Color(0xFF64748B);
  static const _primary = Color(0xFF0F9F95);
  static const _primaryDark = Color(0xFF047B76);
  static const _surface = Color(0xFFF7FBFA);
  static const _line = Color(0xFFE2E8F0);

  bool cargando = true;
  List<dynamic> _actividades = [];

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

  bool get _esEnfermero => tipo == 'enfermero';
  String get _consultaSingular => _esEnfermero ? 'servicio' : 'consulta';
  String get _consultaPlural => _esEnfermero ? 'servicios' : 'consultas';
  IconData get _rolIcon => _esEnfermero
      ? PhosphorIconsRegular.firstAidKit
      : PhosphorIconsRegular.stethoscope;

  int get _consultasEfectivo =>
      consultasDiurnasEfectivo + consultasNocturnasEfectivo;

  double get _efectivoProfesional => cobradoEfectivo * 0.80;
  double get _comisionEfectivoEstimada => cobradoEfectivo * 0.20;
  double get _comisionDocYaEfectivo =>
      comisionPendiente > 0 ? comisionPendiente : _comisionEfectivoEstimada;
  double get _gananciaProfesional =>
      _efectivoProfesional + porCobrar + (_esEnfermero ? 0 : teleconsultasNeto);
  double get _limiteSaldoPendiente => 40000;
  double get _usoLimite => _limiteSaldoPendiente <= 0
      ? 0
      : (_comisionDocYaEfectivo / _limiteSaldoPendiente).clamp(0, 1);
  DateTime get _proximoPago {
    final now = DateTime.now();
    final daysUntilMonday = (DateTime.monday - now.weekday + 7) % 7;
    return DateTime(now.year, now.month, now.day)
        .add(Duration(days: daysUntilMonday == 0 ? 7 : daysUntilMonday));
  }

  Future<void> _cargarDatos() async {
    if (mounted) setState(() => cargando = true);

    try {
      final statsRes = await http.get(
        Uri.parse('$API_URL/auth/medico/${widget.medicoId}/stats'),
      );
      final saldoRes = await http.get(
        Uri.parse('$API_URL/medicos/${widget.medicoId}/saldo'),
      );
      final teleRes = await http.get(
        Uri.parse('$API_URL/medicos/${widget.medicoId}/teleconsulta-stats'),
      );

      if (statsRes.statusCode == 200) {
        final data = jsonDecode(statsRes.body) as Map<String, dynamic>;
        final tipoApi =
            (data['tipo'] ?? 'medico').toString().toLowerCase().trim();

        tipo = tipoApi == 'enfermero' ? 'enfermero' : 'medico';
        periodo = (data['periodo'] ?? '').toString();
        consultasTotales = _toInt(data['consultas']);
        consultasDiurnasEfectivo = _toInt(data['consultas_diurnas_efectivo']);
        consultasNocturnasEfectivo =
            _toInt(data['consultas_nocturnas_efectivo']);
        consultasDiurnasTarjeta = _toInt(data['consultas_diurnas_tarjeta']);
        consultasNocturnasTarjeta = _toInt(data['consultas_nocturnas_tarjeta']);
      }

      if (saldoRes.statusCode == 200) {
        final saldoData = jsonDecode(saldoRes.body) as Map<String, dynamic>;
        saldo = _toDouble(saldoData['saldo']);
      } else {
        saldo = 0;
      }

      if (teleRes.statusCode == 200) {
        final teleData = jsonDecode(teleRes.body) as Map<String, dynamic>;
        teleconsultasTotales = _toInt(teleData['total']);
        teleconsultasNeto = _toDouble(teleData['neto_estimado']);
      }

      cobradoEfectivo = _calcularCobradoEfectivo();
      porCobrar = saldo > 0 ? saldo : 0;
      comisionPendiente = saldo < 0 ? saldo.abs() : 0;

      // Cargar últimas 3 consultas para actividad reciente
      try {
        final actRes = await http.get(
          Uri.parse('$API_URL/consultas/historial_medico/${widget.medicoId}'),
        );
        if (actRes.statusCode == 200) {
          final lista = jsonDecode(actRes.body) as List<dynamic>;
          _actividades = lista.take(3).toList();
        }
      } catch (_) {}
    } catch (e) {
      debugPrint('Error cargando dashboard: $e');
    }

    if (!mounted) return;
    setState(() => cargando = false);
  }

  int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? 0;
  }

  double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse('$value') ?? 0;
  }

  double _calcularCobradoEfectivo() {
    final tarifaDiurna = tipo == 'medico' ? 30000 : 20000;
    final tarifaNocturna = tipo == 'medico' ? 40000 : 30000;

    final total = (consultasDiurnasEfectivo * tarifaDiurna) +
        (consultasNocturnasEfectivo * tarifaNocturna);
    return total.toDouble();
  }

  String _money(double value) {
    final rounded = value.round();
    final sign = rounded < 0 ? '-' : '';
    final digits = rounded.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final remaining = digits.length - i;
      buffer.write(digits[i]);
      if (remaining > 1 && remaining % 3 == 1) buffer.write('.');
    }
    return '$sign\$${buffer.toString()}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _surface,
      body: SafeArea(
        child: cargando
            ? const Center(
                child: CircularProgressIndicator(color: _primary),
              )
            : RefreshIndicator(
                color: _primary,
                onRefresh: _cargarDatos,
                child: ListView(
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
                  children: [
                    _dashboardHeader(),
                    const SizedBox(height: 16),
                    _greetingRow(),
                    const SizedBox(height: 16),
                    _paymentHero(),
                    const SizedBox(height: 16),
                    _quickGrid(),
                    if (_comisionDocYaEfectivo > 0) ...[
                      const SizedBox(height: 16),
                      _pendingBalanceCard(),
                    ],
                    const SizedBox(height: 16),
                    _activityCard(),
                    const SizedBox(height: 16),
                    _whyPendingCard(),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
      ),
    );
  }

  String _monthName(int month) {
    const names = [
      'enero',
      'febrero',
      'marzo',
      'abril',
      'mayo',
      'junio',
      'julio',
      'agosto',
      'septiembre',
      'octubre',
      'noviembre',
      'diciembre',
    ];
    return names[month - 1];
  }

  String _weekdayName(int weekday) {
    const names = [
      'Lunes',
      'Martes',
      'Miercoles',
      'Jueves',
      'Viernes',
      'Sabado',
      'Domingo',
    ];
    return names[weekday - 1];
  }

  String _formatLongDate(DateTime date) =>
      '${_weekdayName(date.weekday)} ${date.day} de ${_monthName(date.month)}';

  Widget _dashboardHeader() {
    return Row(
      children: [
        _roundButton(
          icon: PhosphorIconsRegular.arrowLeft,
          onTap: () {
            if (Navigator.of(context).canPop()) Navigator.of(context).pop();
          },
        ),
        const SizedBox(width: 14),
        Expanded(child: _docYaLogo()),
        _roundButton(
          icon: PhosphorIconsRegular.bell,
          onTap: _cargarDatos,
        ),
        const SizedBox(width: 12),
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFE9F4F2),
                border: Border.all(color: Colors.white, width: 4),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Icon(_rolIcon, color: _primaryDark, size: 32),
            ),
            Positioned(
              right: 2,
              bottom: 4,
              child: Container(
                width: 17,
                height: 17,
                decoration: BoxDecoration(
                  color: const Color(0xFF1AC653),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                ),
              ),
            ),
          ],
        ),
      ],
    ).animate().fadeIn(duration: 240.ms);
  }

  Widget _docYaLogo() {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          'Doc',
          style: GoogleFonts.manrope(
            color: const Color(0xFF071B4D),
            fontSize: 35,
            height: 0.95,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          'Ya',
          style: GoogleFonts.manrope(
            color: _primary,
            fontSize: 35,
            height: 0.95,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          margin: const EdgeInsets.only(bottom: 4),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF059B92), Color(0xFF075A63)],
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            'Pro',
            style: GoogleFonts.manrope(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ],
      ),
    );
  }

  Widget _greetingRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _esEnfermero ? 'Hola, profesional' : 'Hola, Dr. 👋',
                style: GoogleFonts.manrope(
                  color: _ink,
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Container(
                    width: 11,
                    height: 11,
                    decoration: const BoxDecoration(
                      color: Color(0xFF0FBF68),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _esEnfermero
                          ? 'Disponible para recibir servicios'
                          : 'Disponible para recibir consultas',
                      style: GoogleFonts.manrope(
                        color: _primaryDark,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        OutlinedButton.icon(
          onPressed: _cargarDatos,
          icon: const Icon(PhosphorIconsRegular.calendarCheck, size: 18),
          label: Text(
            'Editar disponibilidad',
            style: GoogleFonts.manrope(fontWeight: FontWeight.w900),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: _primaryDark,
            side: const BorderSide(color: Color(0xFFC9DCE0)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(999),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
        ),
      ],
    );
  }

  Widget _paymentHero() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          colors: [Color(0xFF078E86), Color(0xFF026B73)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: _primary.withOpacity(0.24),
            blurRadius: 22,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 560;
          final left = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Disponible para cobrar',
                    style: GoogleFonts.manrope(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    PhosphorIconsRegular.info,
                    color: Colors.white,
                    size: 18,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  _money(porCobrar),
                  style: GoogleFonts.manrope(
                    color: Colors.white,
                    fontSize: 46,
                    height: 0.96,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                porCobrar > 0
                    ? 'Se te transferira el ${_formatLongDate(_proximoPago)}'
                    : 'No tenes pagos pendientes por app',
                style: GoogleFonts.manrope(
                  color: Colors.white.withOpacity(0.9),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              _whitePillButton('Ver detalle del pago', _cargarDatos),
            ],
          );

          final right = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        PhosphorIconsRegular.shieldCheck,
                        color: Colors.white,
                        size: 17,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        _comisionDocYaEfectivo > 0
                            ? 'Saldo pendiente'
                            : 'Cuenta al dia',
                        style: GoogleFonts.manrope(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Icon(
                PhosphorIconsRegular.calendar,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(height: 8),
              Text(
                'Proximo pago',
                style: GoogleFonts.manrope(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _formatLongDate(_proximoPago),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.manrope(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'por transferencia bancaria',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.manrope(
                  color: Colors.white.withOpacity(0.9),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          );

          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                left,
                const SizedBox(height: 18),
                Container(height: 1, color: Colors.white.withOpacity(0.24)),
                const SizedBox(height: 18),
                right,
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: left),
              Container(
                width: 1,
                height: 132,
                margin: const EdgeInsets.symmetric(horizontal: 28),
                color: Colors.white.withOpacity(0.24),
              ),
              Expanded(child: right),
            ],
          );
        },
      ),
    );
  }

  Widget _whitePillButton(String text, VoidCallback onTap) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                text,
                style: GoogleFonts.manrope(
                  color: _primaryDark,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                PhosphorIconsRegular.caretRight,
                color: _primaryDark,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _roundButton({required IconData icon, required VoidCallback onTap}) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 4,
      shadowColor: Colors.black.withOpacity(0.08),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(icon, color: _ink, size: 22),
        ),
      ),
    );
  }

  Widget _quickGrid() {
    final items = <Widget>[
      _metricTile(
        icon: PhosphorIconsRegular.money,
        title: 'Cobrado en efectivo',
        amount: _money(cobradoEfectivo),
        subtitle: 'Dinero que recibiste del paciente',
        color: const Color(0xFF58BFA4),
      ),
      _metricTile(
        icon: PhosphorIconsRegular.bank,
        title: 'Cobradas por la app',
        amount: _money(porCobrar),
        subtitle: '${_capitalize(_consultaPlural)} pagadas desde la app',
        color: const Color(0xFF2E86E6),
      ),
      _metricTile(
        icon: PhosphorIconsRegular.arrowsClockwise,
        title: 'Ajustes pendientes',
        amount: '-${_money(_comisionDocYaEfectivo)}',
        subtitle: 'Incluye comisiones de efectivo',
        color: const Color(0xFFF59E0B),
      ),
      _metricTile(
        icon: PhosphorIconsRegular.chartBar,
        title: 'Total esta semana',
        amount: _money(_gananciaProfesional),
        subtitle:
            '$consultasTotales $_consultaPlural${_esEnfermero ? '' : '\n$teleconsultasTotales teleconsultas'}',
        color: const Color(0xFF7C4DDB),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 560;
        return GridView.count(
          crossAxisCount: isWide ? 4 : 2,
          childAspectRatio: isWide ? 0.82 : 0.76,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: items,
        );
      },
    ).animate().fadeIn(duration: 280.ms, delay: 70.ms).slideY(begin: 0.06);
  }

  Widget _metricTile({
    required IconData icon,
    required String title,
    required String amount,
    required String subtitle,
    required Color color,
  }) {
    return _card(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const Spacer(),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.manrope(
              color: _ink,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              amount,
              style: GoogleFonts.manrope(
                color: color,
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.manrope(
              color: _muted,
              fontSize: 11.5,
              height: 1.22,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _pendingBalanceCard() {
    return _card(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: Color(0xFFFFA21A),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  PhosphorIconsRegular.warning,
                  color: Colors.white,
                  size: 25,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tenes un saldo pendiente de regularizar',
                      style: GoogleFonts.manrope(
                        color: _ink,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Cuando cobres por la app, se descontara automaticamente. Si preferis, podes regularizarlo ahora.',
                      style: GoogleFonts.manrope(
                        color: _ink,
                        fontSize: 13,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _outlineAction(
                'Regularizar saldo',
                () => _openRegularizarSaldo(),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Tu limite de saldo pendiente es ${_money(_limiteSaldoPendiente)}',
                  style: GoogleFonts.manrope(
                    color: _ink,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                'Utilizado: ${_money(_comisionDocYaEfectivo)} / ${_money(_limiteSaldoPendiente)}',
                style: GoogleFonts.manrope(
                  color: _muted,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: _usoLimite,
              minHeight: 8,
              backgroundColor: const Color(0xFFE5E7EB),
              valueColor: const AlwaysStoppedAnimation(Color(0xFFF59E0B)),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${(_usoLimite * 100).round()}% usado',
              style: GoogleFonts.manrope(
                color: const Color(0xFFEA7600),
                fontSize: 13,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 280.ms, delay: 90.ms).slideY(begin: 0.06);
  }

  Widget _activityCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Actividad reciente',
            style: GoogleFonts.manrope(
              color: _ink,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          if (_actividades.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  'Sin actividad reciente',
                  style: GoogleFonts.manrope(
                    color: _muted,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            )
          else
            ..._actividades.map((c) {
              final consulta = c as Map<String, dynamic>;
              final canal = (consulta['canal_atencion'] ?? 'domicilio').toString();
              final esTele = canal == 'teleconsulta';
              final motivo = (consulta['motivo'] ?? (esTele ? 'Teleconsulta' : _esEnfermero ? 'Servicio a domicilio' : 'Consulta a domicilio')).toString();
              final dir = (consulta['direccion'] ?? '').toString();
              final metodo = (consulta['metodo_pago'] ?? 'app').toString();
              final fecha = (consulta['creado_en'] ?? consulta['inicio_atencion'] ?? '').toString();
              final monto = _toDouble(consulta['monto'] ?? consulta['tarifa'] ?? 0);
              return _activityRow(
                icon: esTele ? PhosphorIconsRegular.videoCamera : _rolIcon,
                title: motivo,
                amount: monto > 0 ? _money(monto) : '',
                method: metodo == 'efectivo' ? 'Efectivo' : 'App',
                location: esTele ? 'Video' : (dir.isNotEmpty ? dir : '-'),
                fecha: _formatFechaCorta(fecha),
                accent: esTele ? const Color(0xFF7C4DDB) : _primary,
              );
            }),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: _cargarDatos,
              style: TextButton.styleFrom(
                backgroundColor: const Color(0xFFF1F5F9),
                foregroundColor: _ink,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'Ver todas las consultas',
                style: GoogleFonts.manrope(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatFechaCorta(String raw) {
    if (raw.isEmpty) return '';
    try {
      final dt = DateTime.parse(raw.replaceFirst(' ', 'T')).toLocal();
      final now = DateTime.now();
      final esHoy = dt.year == now.year && dt.month == now.month && dt.day == now.day;
      final hora = '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
      if (esHoy) return 'Hoy, $hora hs';
      return '${dt.day}/${dt.month}, $hora hs';
    } catch (_) {
      return raw.length > 10 ? raw.substring(0, 10) : raw;
    }
  }

  Widget _activityRow({
    required IconData icon,
    required String title,
    required String amount,
    required String method,
    required String location,
    String fecha = '',
    Color accent = _primary,
  }) {
    final subtitle = [
      if (fecha.isNotEmpty) fecha,
      if (location.isNotEmpty) location,
    ].join('  •  ');

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: _line)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accent.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: accent, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.manrope(
                          color: _ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _statusPill('Completada'),
                  ],
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.manrope(
                      color: _muted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (amount.isNotEmpty)
                Text(
                  amount,
                  style: GoogleFonts.manrope(
                    color: _ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              Text(
                method,
                style: GoogleFonts.manrope(
                  color:
                      method == 'App' ? const Color(0xFF005CE6) : _primaryDark,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(width: 6),
          const Icon(PhosphorIconsRegular.caretRight, color: _muted, size: 16),
        ],
      ),
    );
  }

  Widget _statusPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFDFF8EF),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: GoogleFonts.manrope(
          color: _primaryDark,
          fontSize: 10.5,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  Widget _whyPendingCard() {
    return _card(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _primary.withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  PhosphorIconsRegular.lockKey,
                  color: _primaryDark,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Por que hay ajustes pendientes?',
                      style: GoogleFonts.manrope(
                        color: _primaryDark,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'DocYa cobra el 20% de cada $_consultaSingular. Cuando el paciente paga en efectivo, ese 20% queda como saldo pendiente.',
                      style: GoogleFonts.manrope(
                        color: _ink,
                        fontSize: 13,
                        height: 1.45,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _outlineAction('Mas informacion', _openRegularizarSaldo),
        ],
      ),
    );
  }

  Widget _outlineAction(String text, VoidCallback onTap) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFFEA7600),
        side: const BorderSide(color: Color(0xFFF6C27B)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            style: GoogleFonts.manrope(
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 8),
          const Icon(PhosphorIconsRegular.caretRight, size: 17),
        ],
      ),
    );
  }

  void _openRegularizarSaldo() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RegularizarSaldoScreen(
          saldoPendiente: _comisionDocYaEfectivo,
          brutoEfectivo: cobradoEfectivo,
          consultasEfectivo: _consultasEfectivo,
          limiteSaldo: _limiteSaldoPendiente,
          tipoProfesional: tipo,
        ),
      ),
    );
  }

  String _capitalize(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1);
  }

  Widget _card({
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(16),
  }) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _line),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.045),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }
}
