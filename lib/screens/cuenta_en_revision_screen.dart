import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/pro_ui.dart';
import 'login_screen_pro.dart';

class CuentaEnRevisionScreen extends StatelessWidget {
  final String? nombre;
  final String? email;

  const CuentaEnRevisionScreen({
    super.key,
    this.nombre,
    this.email,
  });

  @override
  Widget build(BuildContext context) {
    final primerNombre = (nombre ?? '').trim().split(' ').first;
    final saludoNombre =
        primerNombre.isNotEmpty ? primerNombre : 'Profesional';

    return Scaffold(
      body: ProBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
            child: Column(
              children: [
                Image.asset('assets/DOCYAPROBLANCO.png', height: 80),
                const SizedBox(height: 28),

                // ── ICONO DE ESTADO ──────────────────────────────────
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        const Color(0xFF14B8A6).withOpacity(0.25),
                        const Color(0xFF14B8A6).withOpacity(0.06),
                      ],
                    ),
                    border: Border.all(
                      color: const Color(0xFF14B8A6).withOpacity(0.35),
                      width: 1.5,
                    ),
                  ),
                  child: const Icon(
                    PhosphorIconsFill.clockCountdown,
                    color: Color(0xFF14B8A6),
                    size: 38,
                  ),
                ),

                const SizedBox(height: 20),

                // ── TÍTULO ───────────────────────────────────────────
                Text(
                  'Hola, $saludoNombre',
                  style: GoogleFonts.manrope(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Tu cuenta está en revisión',
                  style: GoogleFonts.manrope(
                    color: ProPalette.accent,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'Recibimos tu documentación. Nuestro equipo está validando tu matrícula profesional antes de habilitar el acceso.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.manrope(
                      color: Colors.white.withOpacity(0.55),
                      fontSize: 13.5,
                      height: 1.5,
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // ── BADGE TIEMPO ESTIMADO ────────────────────────────
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFBBF24).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: const Color(0xFFFBBF24).withOpacity(0.30),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        color: Color(0xFFFBBF24),
                        size: 16,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        'Tiempo estimado: 24 a 48 hs hábiles',
                        style: GoogleFonts.manrope(
                          color: const Color(0xFFFBBF24),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                // ── CARD PASOS ───────────────────────────────────────
                _glassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            PhosphorIconsFill.listChecks,
                            color: ProPalette.primary,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Qué está pasando',
                            style: GoogleFonts.manrope(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _step(
                        icon: PhosphorIconsFill.identificationCard,
                        color: const Color(0xFF14B8A6),
                        title: 'Verificación de identidad',
                        subtitle:
                            'Revisamos tu DNI, selfie y documentación adjunta.',
                      ),
                      _step(
                        icon: PhosphorIconsFill.certificate,
                        color: const Color(0xFF818CF8),
                        title: 'Validación de matrícula',
                        subtitle:
                            'Confirmamos tu matrícula en el registro profesional correspondiente.',
                      ),
                      _step(
                        icon: PhosphorIconsFill.envelope,
                        color: const Color(0xFF34D399),
                        title: 'Habilitación y notificación',
                        subtitle:
                            'Cuando todo esté OK te avisamos por email y ya podés ingresar.',
                        isLast: true,
                      ),
                      if ((email ?? '').trim().isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.04),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.08),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                PhosphorIconsRegular.envelope,
                                color: ProPalette.textMuted,
                                size: 15,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Avisamos a ${email!.trim()}',
                                  style: GoogleFonts.manrope(
                                    color: ProPalette.textMuted,
                                    fontSize: 13,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // ── BOTÓN SOPORTE WHATSAPP ───────────────────────────
                _glassCard(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 20, vertical: 16),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: const Color(0xFF25D366).withOpacity(0.15),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: const Color(0xFF25D366).withOpacity(0.25),
                          ),
                        ),
                        child: const Icon(
                          Icons.support_agent_rounded,
                          color: Color(0xFF25D366),
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '¿Tenés alguna duda?',
                              style: GoogleFonts.manrope(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            Text(
                              'Contactá a nuestro equipo',
                              style: GoogleFonts.manrope(
                                color: ProPalette.textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () => launchUrl(
                          Uri.parse('https://wa.me/5491168700607'),
                          mode: LaunchMode.externalApplication,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 9),
                          decoration: BoxDecoration(
                            color: const Color(0xFF25D366),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'WhatsApp',
                            style: GoogleFonts.manrope(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                // ── BOTÓN VOLVER ─────────────────────────────────────
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                          color: Colors.white.withOpacity(0.18)),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const LoginScreenPro(),
                        ),
                        (route) => false,
                      );
                    },
                    child: Text(
                      'Volver al inicio',
                      style: GoogleFonts.manrope(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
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

  Widget _glassCard({
    required Widget child,
    EdgeInsets? padding,
  }) =>
      ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            width: double.infinity,
            padding: padding ?? const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withOpacity(0.10)),
            ),
            child: child,
          ),
        ),
      );

  Widget _step({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    bool isLast = false,
  }) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: color.withOpacity(0.30)),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 1.5,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color: Colors.white.withOpacity(0.10),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 6),
                  Text(
                    title,
                    style: GoogleFonts.manrope(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: GoogleFonts.manrope(
                      color: ProPalette.textMuted,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
