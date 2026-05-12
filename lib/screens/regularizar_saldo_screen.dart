import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class RegularizarSaldoScreen extends StatelessWidget {
  final double saldoPendiente;
  final double brutoEfectivo;
  final int consultasEfectivo;
  final double limiteSaldo;
  final String tipoProfesional;

  const RegularizarSaldoScreen({
    super.key,
    required this.saldoPendiente,
    required this.brutoEfectivo,
    required this.consultasEfectivo,
    required this.limiteSaldo,
    required this.tipoProfesional,
  });

  static const _ink = Color(0xFF071827);
  static const _muted = Color(0xFF64748B);
  static const _primary = Color(0xFF0F9F95);
  static const _primaryDark = Color(0xFF047B76);
  static const _danger = Color(0xFFC83333);
  static const _warning = Color(0xFFF59E0B);
  static const _surface = Color(0xFFF7FBFA);
  static const _line = Color(0xFFE2E8F0);

  static const _docyaAlias = 'DOCYA.SAS';
  static const _docyaWhatsAppPhone = '5491168700607';

  bool get _esEnfermero => tipoProfesional.toLowerCase().contains('enfer');
  String get _consultaPlural => _esEnfermero ? 'servicios' : 'consultas';
  double get _usoLimite =>
      limiteSaldo <= 0 ? 0 : (saldoPendiente / limiteSaldo).clamp(0, 1);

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

  Future<void> _openWhatsApp(BuildContext context) async {
    final message = Uri.encodeComponent(
      'Hola DocYa, quiero regularizar mi saldo pendiente de ${_money(saldoPendiente)}. Adjunto comprobante de transferencia al alias $_docyaAlias.',
    );
    final uri = Uri.parse('https://wa.me/$_docyaWhatsAppPhone?text=$message');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir WhatsApp')),
      );
    }
  }

  Future<void> _copyAlias(BuildContext context) async {
    await Clipboard.setData(const ClipboardData(text: _docyaAlias));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Alias de DocYa copiado')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _surface,
      body: SafeArea(
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
          children: [
            _header(context),
            const SizedBox(height: 24),
            _titleBlock(),
            const SizedBox(height: 18),
            _howItWorksCard(),
            const SizedBox(height: 16),
            _balanceCard(),
            const SizedBox(height: 16),
            _methodCard(context),
            const SizedBox(height: 16),
            _protectionCard(),
            const SizedBox(height: 18),
            _payButton(context),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Row(
      children: [
        _roundButton(
          icon: PhosphorIconsRegular.caretLeft,
          onTap: () => Navigator.of(context).pop(),
        ),
        const SizedBox(width: 18),
        Expanded(child: _docYaLogo()),
        _roundButton(icon: PhosphorIconsRegular.bell, onTap: () {}),
        const SizedBox(width: 12),
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: const Color(0xFFE9F4F2),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 4),
              ),
              child: Icon(
                _esEnfermero
                    ? PhosphorIconsRegular.firstAidKit
                    : PhosphorIconsRegular.stethoscope,
                color: _primaryDark,
                size: 30,
              ),
            ),
            Positioned(
              right: 2,
              bottom: 4,
              child: Container(
                width: 16,
                height: 16,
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
    );
  }

  Widget _roundButton({required IconData icon, required VoidCallback onTap}) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 3,
      shadowColor: Colors.black.withOpacity(0.08),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(icon, color: _ink, size: 23),
        ),
      ),
    );
  }

  Widget _docYaLogo() {
    return Row(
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
    );
  }

  Widget _titleBlock() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 640;
        final title = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Regularizar saldo',
              style: GoogleFonts.manrope(
                color: _ink,
                fontSize: 29,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tu saldo pendiente se descuenta automaticamente de tus proximos pagos por la app.',
              style: GoogleFonts.manrope(
                color: _ink,
                fontSize: 16,
                height: 1.35,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        );
        final alert = _alertAmount();
        if (compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [title, const SizedBox(height: 16), alert],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: title),
            const SizedBox(width: 20),
            SizedBox(width: 420, child: alert),
          ],
        );
      },
    );
  }

  Widget _alertAmount() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF3),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF7D6A1)),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: _warning,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              PhosphorIconsRegular.warning,
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(width: 16),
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
                  _money(saldoPendiente),
                  style: GoogleFonts.manrope(
                    color: _danger,
                    fontSize: 30,
                    height: 1,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Este saldo corresponde a comisiones de $_consultaPlural cobrados en efectivo.',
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
        ],
      ),
    );
  }

  Widget _howItWorksCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardTitle('Como funciona?'),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _step(
                  icon: PhosphorIconsRegular.money,
                  title: '1. Cobras en efectivo',
                  subtitle: 'El paciente te paga la consulta en efectivo.',
                  color: _primary,
                ),
              ),
              const _Arrow(),
              Expanded(
                child: _step(
                  icon: PhosphorIconsRegular.percent,
                  title: '2. Ajuste DocYa (20%)',
                  subtitle: 'Guardamos el 20% como saldo pendiente.',
                  color: _danger,
                ),
              ),
              const _Arrow(),
              Expanded(
                child: _step(
                  icon: PhosphorIconsRegular.creditCard,
                  title: '3. Se descuenta',
                  subtitle: 'Cuando recibis pagos por la app, se descuenta.',
                  color: const Color(0xFF2E86E6),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _step({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
  }) {
    return Column(
      children: [
        Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 31),
        ),
        const SizedBox(height: 12),
        Text(
          title,
          textAlign: TextAlign.center,
          style: GoogleFonts.manrope(
            color: _ink,
            fontSize: 13.2,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: GoogleFonts.manrope(
            color: _ink,
            fontSize: 12,
            height: 1.25,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _balanceCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _cardTitle('Tu saldo pendiente actual')),
              Text(
                'Ver detalle',
                style: GoogleFonts.manrope(
                  color: _primaryDark,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 8),
              const Icon(PhosphorIconsRegular.caretRight,
                  color: _primaryDark, size: 18),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 640;
              final left = Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEDED),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFF6D0D0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Saldo pendiente',
                      style: GoogleFonts.manrope(
                        color: _ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '-${_money(saldoPendiente)}',
                      style: GoogleFonts.manrope(
                        color: _danger,
                        fontSize: 35,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Necesitas regularizar tu saldo para seguir recibiendo consultas.',
                      style: GoogleFonts.manrope(
                        color: _ink,
                        fontSize: 13,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
              final right = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Este saldo se compone de:',
                    style: GoogleFonts.manrope(
                      color: _ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _compositionRow(
                    '$consultasEfectivo $_consultaPlural cobrados en efectivo',
                    _money(brutoEfectivo),
                  ),
                  _compositionRow(
                    'Ajuste DocYa (20%)',
                    '-${_money(saldoPendiente)}',
                    danger: true,
                  ),
                  const Divider(height: 24),
                  _compositionRow(
                    'Total pendiente',
                    '-${_money(saldoPendiente)}',
                    danger: true,
                    strong: true,
                  ),
                ],
              );

              if (compact) {
                return Column(
                  children: [left, const SizedBox(height: 16), right],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: left),
                  const SizedBox(width: 20),
                  Expanded(flex: 2, child: right),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _compositionRow(
    String label,
    String value, {
    bool danger = false,
    bool strong = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          const Icon(
            PhosphorIconsRegular.checkCircle,
            color: _primaryDark,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.manrope(
                color: _ink,
                fontSize: 13.2,
                fontWeight: strong ? FontWeight.w900 : FontWeight.w700,
              ),
            ),
          ),
          Text(
            value,
            style: GoogleFonts.manrope(
              color: danger ? _danger : _ink,
              fontSize: strong ? 17 : 14,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _methodCard(BuildContext context) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardTitle('Queres regularizar ahora?'),
          const SizedBox(height: 4),
          Text(
            'Elegi el metodo que preferis',
            style: GoogleFonts.manrope(
              color: _ink,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          _transferMethod(context),
          const SizedBox(height: 14),
          _infoBox(
            'Despues de transferir, envia el comprobante a soporte DocYa por WhatsApp para que podamos imputar el pago.',
          ),
        ],
      ),
    );
  }

  Widget _transferMethod(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _line),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => _copyAlias(context),
            borderRadius: BorderRadius.circular(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: _primary.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    PhosphorIconsRegular.bank,
                    color: _primaryDark,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Transferencia bancaria',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.manrope(
                                color: _ink,
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _badge('Sin comision'),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Transferencia desde tu banco a nuestra cuenta.',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.manrope(
                          color: _muted,
                          fontSize: 12,
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Acreditacion manual',
                        style: GoogleFonts.manrope(
                          color: _muted,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(PhosphorIconsRegular.caretRight, color: _ink, size: 20),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF2FBFA),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFD3EFEC)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Alias DocYa',
                        style: GoogleFonts.manrope(
                          color: _muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _docyaAlias,
                        style: GoogleFonts.manrope(
                          color: _ink,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _copyAlias(context),
                  icon: const Icon(PhosphorIconsRegular.copy, size: 18),
                  label: const Text('Copiar'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton.icon(
              onPressed: () => _openWhatsApp(context),
              icon: const Icon(PhosphorIconsRegular.whatsappLogo),
              label: Text(
                'Enviar comprobante a soporte DocYa',
                style: GoogleFonts.manrope(fontWeight: FontWeight.w900),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: _primaryDark,
                side: const BorderSide(color: Color(0xFFC9DCE0)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _protectionCard() {
    return _card(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final left = Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_primary, Color(0xFF026B73)],
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(
                  PhosphorIconsRegular.shieldCheck,
                  color: Colors.white,
                  size: 29,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tu cuenta esta protegida',
                      style: GoogleFonts.manrope(
                        color: _ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Si no regularizas y superas el limite permitido, podremos pausar tu cuenta temporalmente.',
                      style: GoogleFonts.manrope(
                        color: _ink,
                        fontSize: 12.8,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
          final right = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Limite de saldo pendiente',
                style: GoogleFonts.manrope(
                  color: _muted,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _money(limiteSaldo),
                style: GoogleFonts.manrope(
                  color: _ink,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: _usoLimite,
                  minHeight: 9,
                  backgroundColor: const Color(0xFFE5E7EB),
                  valueColor: const AlwaysStoppedAnimation(_primary),
                ),
              ),
              const SizedBox(height: 5),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  '${_money(saldoPendiente)} / ${_money(limiteSaldo)}',
                  style: GoogleFonts.manrope(
                    color: _primaryDark,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          );
          if (constraints.maxWidth < 640) {
            return Column(
              children: [left, const SizedBox(height: 18), right],
            );
          }
          return Row(
            children: [
              Expanded(child: left),
              const SizedBox(width: 22),
              Expanded(child: right),
            ],
          );
        },
      ),
    );
  }

  Widget _payButton(BuildContext context) {
    return SizedBox(
      height: 58,
      child: ElevatedButton.icon(
        onPressed: () => _openWhatsApp(context),
        icon: const Icon(PhosphorIconsRegular.creditCard),
        label: Text(
          'Regularizar saldo pendiente de ${_money(saldoPendiente)}',
          style: GoogleFonts.manrope(
            fontSize: 17,
            fontWeight: FontWeight.w900,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: _primary,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  Widget _badge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFE4F8F0),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: GoogleFonts.manrope(
          color: _primaryDark,
          fontSize: 11,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  Widget _infoBox(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF3FF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFCFE1FF)),
      ),
      child: Row(
        children: [
          const Icon(PhosphorIconsRegular.info, color: Color(0xFF1D68B7)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.manrope(
                color: _ink,
                fontSize: 12.6,
                height: 1.3,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cardTitle(String title) {
    return Text(
      title,
      style: GoogleFonts.manrope(
        color: _ink,
        fontSize: 20,
        fontWeight: FontWeight.w900,
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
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

class _Arrow extends StatelessWidget {
  const _Arrow();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 12),
      child: Icon(
        PhosphorIconsRegular.arrowRight,
        color: Color(0xFF64748B),
        size: 24,
      ),
    );
  }
}
