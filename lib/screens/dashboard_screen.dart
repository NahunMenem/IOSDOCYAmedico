import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../globals.dart';
import 'regularizar_saldo_screen.dart';

class _TarifaDocYa {
  final String tipo;
  final double monto;
  final double montoFinal;
  final double cargoGestion;
  final String descripcion;
  final bool activa;

  const _TarifaDocYa({
    required this.tipo,
    required this.monto,
    required this.montoFinal,
    required this.cargoGestion,
    required this.descripcion,
    required this.activa,
  });

  factory _TarifaDocYa.fromJson(Map<String, dynamic> json) {
    double numberValue(dynamic value) =>
        value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
    final parsedMonto = numberValue(json['tarifa_base'] ?? json['monto']);
    final parsedCargo = numberValue(json['cargo_gestion']);
    final parsedFinal = numberValue(json['monto_final']);

    return _TarifaDocYa(
      tipo: (json['tipo'] ?? '').toString(),
      monto: parsedMonto,
      montoFinal: parsedFinal > 0 ? parsedFinal : parsedMonto + parsedCargo,
      cargoGestion: parsedCargo,
      descripcion: (json['descripcion'] ?? '').toString(),
      activa: json['activa'] != false,
    );
  }
}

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
  // Colores DocYa Pro — tema oscuro
  static const _ink = Color(0xFFD3E5EF); // textMain
  static const _muted = Color(0xFFBBCAC6); // textMuted
  static const _primary = Color(0xFF4FDBC8); // primary teal
  static const _primaryDark = Color(0xFF0F9F95);
  static const _surface = Color(0xFF04151C); // bgBase
  static const _cardBg = Color(0xFF0D1E25); // bgSurface
  static const _line = Color(0xFF1A3040); // border dark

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
  double cobradoApp = 0;
  double porCobrar = 0;
  double comisionPendiente = 0;
  double comisionPorcentaje = 20;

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

  double get _factorComision => comisionPorcentaje / 100;
  double get _factorProfesional => 1 - _factorComision;
  String get _comisionLabel => _formatPercent(comisionPorcentaje);
  String get _profesionalLabel => _formatPercent(_factorProfesional * 100);
  double get _efectivoProfesional => cobradoEfectivo * _factorProfesional;
  double get _comisionDocYaEfectivo => comisionPendiente;
  double get _comisionEfectivoGenerada => cobradoEfectivo * _factorComision;
  double get _appBrutoEstimado => _factorProfesional > 0 && cobradoApp > 0
      ? cobradoApp / _factorProfesional
      : 0;
  double get _compensacionAplicada =>
      (_comisionEfectivoGenerada - _comisionDocYaEfectivo)
          .clamp(0, _comisionEfectivoGenerada)
          .toDouble();
  double get _gananciaProfesional =>
      _efectivoProfesional +
      cobradoApp +
      (_esEnfermero ? 0 : teleconsultasNeto);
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
        comisionPorcentaje = _toDouble(data['comision_porcentaje']);
        if (comisionPorcentaje <= 0 || comisionPorcentaje > 100) {
          comisionPorcentaje = 20;
        }
        periodo = (data['periodo'] ?? '').toString();
        consultasTotales = _toInt(data['consultas']);
        consultasDiurnasEfectivo = _toInt(data['consultas_diurnas_efectivo']);
        consultasNocturnasEfectivo =
            _toInt(data['consultas_nocturnas_efectivo']);
        consultasDiurnasTarjeta = _toInt(data['consultas_diurnas_tarjeta']);
        consultasNocturnasTarjeta = _toInt(data['consultas_nocturnas_tarjeta']);
        // Monto real cobrado en efectivo desde la DB
        cobradoEfectivo = _toDouble(data['cobrado_efectivo_real']);
        if (cobradoEfectivo == 0) {
          cobradoEfectivo =
              _montoDesdeDetallePagos(data['detalle_pagos'], 'efectivo');
        }
        cobradoApp = _toDouble(data['cobrado_app_neto_real']);
        if (cobradoApp == 0) {
          cobradoApp = _netoAppDesdeDetallePagos(data['detalle_pagos']);
        }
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

  double _netoAppDesdeDetallePagos(dynamic detalle) {
    if (detalle is! Map) return 0;

    var total = 0.0;
    detalle.forEach((key, value) {
      final metodo = key.toString().toLowerCase().trim();
      if (metodo == 'efectivo') return;

      if (value is Map) {
        total += _toDouble(value['monto']);
      }
    });
    return total;
  }

  double _montoDesdeDetallePagos(dynamic detalle, String metodoBuscado) {
    if (detalle is! Map) return 0;

    final item = detalle[metodoBuscado];
    if (item is Map) {
      return _toDouble(item['monto']);
    }
    return 0;
  }

  Future<List<_TarifaDocYa>> _fetchTarifas() async {
    final res = await http.get(Uri.parse('$API_URL/admin/tarifas'));
    if (res.statusCode != 200) {
      throw Exception('No se pudieron cargar las tarifas');
    }

    final data = jsonDecode(res.body);
    if (data is! List) return [];

    return data
        .whereType<Map>()
        .map((item) => _TarifaDocYa.fromJson(item.cast<String, dynamic>()))
        .where((tarifa) => tarifa.activa && tarifa.monto > 0)
        .toList();
  }

  String _tarifaLabel(String tipo) {
    switch (tipo) {
      case 'diurna':
        return 'Medico a domicilio diurna';
      case 'nocturna':
        return 'Medico a domicilio nocturna';
      case 'diurna_enfermero':
        return 'Enfermeria diurna';
      case 'nocturna_enfermero':
        return 'Enfermeria nocturna';
      case 'teleconsulta_diurna':
        return 'Teleconsulta diurna (07:00 a 23:59)';
      case 'teleconsulta_nocturna':
        return 'Teleconsulta nocturna (00:00 a 06:59)';
      default:
        return tipo.replaceAll('_', ' ');
    }
  }

  int _tarifaOrder(String tipo) {
    const order = {
      'diurna': 0,
      'nocturna': 1,
      'diurna_enfermero': 2,
      'nocturna_enfermero': 3,
      'teleconsulta_diurna': 4,
      'teleconsulta_nocturna': 5,
    };
    return order[tipo] ?? 99;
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

  String _formatPercent(double value) {
    final rounded = value.roundToDouble();
    if ((value - rounded).abs() < 0.01) return rounded.toInt().toString();
    return value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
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
    return SizedBox(
      height: 52,
      child: Stack(
        alignment: Alignment.center,
        children: [
          _docYaLogo(),
          Align(
            alignment: Alignment.centerLeft,
            child: _roundButton(
              icon: PhosphorIconsRegular.arrowLeft,
              onTap: () {
                if (Navigator.of(context).canPop()) Navigator.of(context).pop();
              },
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 240.ms);
  }

  Widget _docYaLogo() {
    return Image.network(
      'https://res.cloudinary.com/dqsacd9ez/image/upload/v1757197807/DOCYAPRO_BLANCO_eerxi3.png',
      height: 40,
      alignment: Alignment.center,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => Text(
        'DocYa Pro',
        style: GoogleFonts.manrope(
          color: _primaryDark,
          fontSize: 22,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  Widget _greetingRow() {
    return Text(
      'Hola, 👋',
      style: GoogleFonts.manrope(
        color: _ink,
        fontSize: 30,
        fontWeight: FontWeight.w900,
      ),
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
            color: _primary.withValues(alpha: 0.24),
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
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _whitePillButton('Ver detalle del pago', _openPaymentDetail),
                  _whitePillButton(
                    'Tarifas y comisiones',
                    _openTarifasDetail,
                    icon: PhosphorIconsRegular.currencyDollar,
                  ),
                ],
              ),
            ],
          );

          final right = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.14),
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
                  color: Colors.white.withValues(alpha: 0.9),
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
                Container(
                    height: 1, color: Colors.white.withValues(alpha: 0.24)),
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
                color: Colors.white.withValues(alpha: 0.24),
              ),
              Expanded(child: right),
            ],
          );
        },
      ),
    );
  }

  Widget _whitePillButton(
    String text,
    VoidCallback onTap, {
    IconData icon = PhosphorIconsRegular.caretRight,
  }) {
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
              Icon(
                icon,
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
      shadowColor: Colors.black.withValues(alpha: 0.08),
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
        amount: _money(cobradoApp),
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
              color: color.withValues(alpha: 0.12),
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
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1A2A18),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: const Color(0xFFF59E0B).withValues(alpha: 0.45), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFF59E0B).withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Fila ícono + título (sin botón inline)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFA21A).withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: const Color(0xFFFFA21A).withValues(alpha: 0.4)),
                ),
                child: const Icon(
                  PhosphorIconsRegular.warning,
                  color: Color(0xFFD97706),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Saldo pendiente de regularizar',
                      style: GoogleFonts.manrope(
                        color: _ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Cuando cobres por la app, se descuenta automáticamente. Si preferís, podés regularizarlo ahora.',
                      style: GoogleFonts.manrope(
                        color: _muted,
                        fontSize: 12.5,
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
          // Botón ancho completo debajo del texto
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _openRegularizarSaldo,
              icon: const Icon(PhosphorIconsRegular.arrowClockwise, size: 16),
              label: Text(
                'Regularizar saldo ahora',
                style: GoogleFonts.manrope(
                    fontWeight: FontWeight.w900, fontSize: 13.5),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFD97706),
                side: const BorderSide(color: Color(0xFFF59E0B), width: 1.4),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Límite y barra de progreso
          Row(
            children: [
              Expanded(
                child: Text(
                  'Límite: ${_money(_limiteSaldoPendiente)}',
                  style: GoogleFonts.manrope(
                    color: _ink,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${_money(_comisionDocYaEfectivo)} / ${_money(_limiteSaldoPendiente)}',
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
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${(_usoLimite * 100).round()}% usado',
              style: GoogleFonts.manrope(
                color: const Color(0xFFD97706),
                fontSize: 12,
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
              final canal =
                  (consulta['canal_atencion'] ?? 'domicilio').toString();
              final esTele = canal == 'teleconsulta';
              final motivo = (consulta['motivo'] ??
                      (esTele
                          ? 'Teleconsulta'
                          : _esEnfermero
                              ? 'Servicio a domicilio'
                              : 'Consulta a domicilio'))
                  .toString();
              final dir = (consulta['direccion'] ?? '').toString();
              final metodo = (consulta['metodo_pago'] ?? 'app').toString();
              final fecha =
                  (consulta['creado_en'] ?? consulta['inicio_atencion'] ?? '')
                      .toString();
              final monto =
                  _toDouble(consulta['monto'] ?? consulta['tarifa'] ?? 0);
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
                backgroundColor: const Color(0xFF12303A),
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
      final esHoy =
          dt.year == now.year && dt.month == now.month && dt.day == now.day;
      final hora =
          '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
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
              color: accent.withValues(alpha: 0.12),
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
                  color: _primary.withValues(alpha: 0.12),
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
                      'DocYa cobra el $_comisionLabel% de cada $_consultaSingular. Cuando el paciente paga en efectivo, ese $_comisionLabel% queda como saldo pendiente.',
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

  void _openPaymentDetail() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return SafeArea(
          child: Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _line),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.36),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: _line,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: _primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          PhosphorIconsRegular.receipt,
                          color: _primary,
                          size: 23,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Detalle del pago',
                              style: GoogleFonts.manrope(
                                color: _ink,
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Asi se calcula lo disponible para cobrar.',
                              style: GoogleFonts.manrope(
                                color: _muted,
                                fontSize: 13,
                                height: 1.35,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _detailSection(
                    title: 'Consultas en efectivo',
                    icon: PhosphorIconsRegular.money,
                    color: const Color(0xFF58BFA4),
                    rows: [
                      _detailRow(
                          'Recibiste del paciente', _money(cobradoEfectivo)),
                      _detailRow(
                        'Comision DocYa $_comisionLabel%',
                        '-${_money(_comisionEfectivoGenerada)}',
                        valueColor: const Color(0xFFF59E0B),
                      ),
                      _detailRow(
                          'Tu neto por efectivo', _money(_efectivoProfesional)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _detailSection(
                    title: 'Consultas por la app',
                    icon: PhosphorIconsRegular.bank,
                    color: const Color(0xFF2E86E6),
                    rows: [
                      _detailRow('Paciente pago', _money(_appBrutoEstimado)),
                      _detailRow(
                          'Tu neto $_profesionalLabel%', _money(cobradoApp)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _detailSection(
                    title: 'Compensacion automatica',
                    icon: PhosphorIconsRegular.arrowsClockwise,
                    color: const Color(0xFFF59E0B),
                    rows: [
                      _detailRow(
                        'Descontado de pagos por app',
                        _compensacionAplicada > 0
                            ? '-${_money(_compensacionAplicada)}'
                            : _money(0),
                        valueColor: const Color(0xFFF59E0B),
                      ),
                      _detailRow(
                        'Ajuste pendiente actual',
                        _comisionDocYaEfectivo > 0
                            ? '-${_money(_comisionDocYaEfectivo)}'
                            : _money(0),
                        valueColor: _comisionDocYaEfectivo > 0
                            ? const Color(0xFFF59E0B)
                            : _primary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF078E86), Color(0xFF026B73)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Disponible para cobrar',
                            style: GoogleFonts.manrope(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        Text(
                          _money(porCobrar),
                          style: GoogleFonts.manrope(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'El disponible es el saldo final a transferir: pagos por app menos ajustes pendientes ya compensados.',
                    style: GoogleFonts.manrope(
                      color: _muted,
                      fontSize: 12.5,
                      height: 1.4,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _openTarifasDetail() {
    final tarifasFuture = _fetchTarifas();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          builder: (context, controller) {
            return Container(
              decoration: const BoxDecoration(
                color: _cardBg,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: SingleChildScrollView(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 48,
                        height: 5,
                        decoration: BoxDecoration(
                          color: _line,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: _primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(
                            PhosphorIconsRegular.currencyDollar,
                            color: _primary,
                            size: 23,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Tarifas y comisiones',
                                style: GoogleFonts.manrope(
                                  color: _ink,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Valores vigentes informados por DocYa.',
                                style: GoogleFonts.manrope(
                                  color: _muted,
                                  fontSize: 13,
                                  height: 1.35,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _primary.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Text(
                        'Teleconsulta: la tarifa nocturna aplica de 00:00 a 06:59. Desde las 07:00 hasta las 23:59 rige la tarifa diurna.',
                        style: GoogleFonts.manrope(
                          color: _ink,
                          fontSize: 12.5,
                          height: 1.4,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    FutureBuilder<List<_TarifaDocYa>>(
                      future: tarifasFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return _tarifasLoading();
                        }

                        if (snapshot.hasError) {
                          return _tarifasError();
                        }

                        final tarifas = [...(snapshot.data ?? <_TarifaDocYa>[])]
                          ..sort((a, b) => _tarifaOrder(a.tipo)
                              .compareTo(_tarifaOrder(b.tipo)));

                        if (tarifas.isEmpty) {
                          return _tarifasError(
                            text: 'No hay tarifas activas para mostrar.',
                          );
                        }

                        return Column(
                          children: [
                            for (final tarifa in tarifas) ...[
                              _tarifaCard(tarifa),
                              const SizedBox(height: 10),
                            ],
                            const SizedBox(height: 4),
                            _commissionInfoCard(),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'El monto final de cada atencion se toma del back al momento de crear o finalizar la consulta.',
                      style: GoogleFonts.manrope(
                        color: _muted,
                        fontSize: 12.5,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _tarifasLoading() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: _primary),
          ),
          const SizedBox(width: 12),
          Text(
            'Cargando tarifas vigentes...',
            style: GoogleFonts.manrope(
              color: _muted,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tarifasError({String text = 'No se pudieron cargar las tarifas.'}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF59E0B).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border:
            Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.25)),
      ),
      child: Text(
        text,
        style: GoogleFonts.manrope(
          color: _ink,
          fontSize: 13,
          height: 1.35,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _tarifaCard(_TarifaDocYa tarifa) {
    final tarifaBase = tarifa.monto;
    final esTeleconsulta = tarifa.tipo.startsWith('teleconsulta_');
    final totalPaciente = tarifa.montoFinal;
    final neto = tarifaBase * _factorProfesional;
    final comision = tarifaBase * _factorComision;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  _tarifaLabel(tarifa.tipo),
                  style: GoogleFonts.manrope(
                    color: _ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _money(esTeleconsulta ? totalPaciente : tarifaBase),
                    style: GoogleFonts.manrope(
                      color: _primary,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (esTeleconsulta)
                    Text(
                      'Paga el paciente',
                      style: GoogleFonts.manrope(
                        color: _muted,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                ],
              ),
            ],
          ),
          if (tarifa.descripcion.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              tarifa.descripcion.trim(),
              style: GoogleFonts.manrope(
                color: _muted,
                fontSize: 12,
                height: 1.35,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (esTeleconsulta && tarifa.cargoGestion > 0) ...[
            const SizedBox(height: 8),
            Text(
              'Incluye ${_money(tarifa.cargoGestion)} de cargo de gestión e IVA. No se descuenta de tu honorario.',
              style: GoogleFonts.manrope(
                color: _muted,
                fontSize: 11.5,
                height: 1.35,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _miniAmount(
                  'Tu honorario $_profesionalLabel%',
                  _money(neto),
                  _primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _miniAmount(
                  'DocYa $_comisionLabel%',
                  _money(comision),
                  const Color(0xFFF59E0B),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniAmount(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.manrope(
              color: _muted,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.manrope(
              color: color,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _commissionInfoCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          colors: [Color(0xFF078E86), Color(0xFF026B73)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Text(
        'Si el paciente paga por la app, recibis el $_profesionalLabel% neto. Si paga en efectivo, cobras el total y el $_comisionLabel% queda como ajuste DocYa.',
        style: GoogleFonts.manrope(
          color: Colors.white,
          fontSize: 13,
          height: 1.4,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _detailSection({
    required String title,
    required IconData icon,
    required Color color,
    required List<Widget> rows,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 8),
              Text(
                title,
                style: GoogleFonts.manrope(
                  color: _ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...rows,
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.manrope(
                color: _muted,
                fontSize: 13,
                height: 1.25,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            textAlign: TextAlign.right,
            style: GoogleFonts.manrope(
              color: valueColor ?? _ink,
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
            ),
          ),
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
          comisionPorcentaje: comisionPorcentaje,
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
        color: _cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _line),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }
}
