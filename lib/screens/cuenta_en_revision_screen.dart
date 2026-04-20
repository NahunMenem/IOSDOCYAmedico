import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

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
    final saludo = (nombre ?? '').trim().isEmpty ? 'Tu cuenta' : nombre!.trim();

    return Scaffold(
      body: ProBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset('assets/DOCYAPROBLANCO.png', height: 92),
                  const SizedBox(height: 24),
                  ProHeroCard(
                    icon: PhosphorIconsRegular.shieldCheck,
                    eyebrow: 'Cuenta en revisión',
                    title: 'Estamos validando tu matrícula',
                    subtitle:
                        'Recibimos tu documentación profesional y nuestro equipo la va a revisar antes de habilitar tu cuenta.',
                  ),
                  const SizedBox(height: 18),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.10),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$saludo quedó correctamente cargada.',
                              style: GoogleFonts.manrope(
                                color: ProPalette.textMain,
                                fontWeight: FontWeight.w800,
                                fontSize: 18,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Qué sigue ahora:',
                              style: GoogleFonts.manrope(
                                color: ProPalette.accent,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _step(
                              '1',
                              'Verificamos tu documento, selfie y matrícula profesional.',
                            ),
                            _step(
                              '2',
                              'Cuando el equipo DocYa la apruebe, ya vas a poder ingresar normalmente.',
                            ),
                            _step(
                              '3',
                              'Si hace falta algo más, nos vamos a contactar con vos.',
                            ),
                            if ((email ?? '').trim().isNotEmpty) ...[
                              const SizedBox(height: 14),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.04),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Text(
                                  'Email asociado: ${email!.trim()}',
                                  style: GoogleFonts.manrope(
                                    color: ProPalette.textMuted,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 22),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: ProPalette.secondary,
                                  foregroundColor: Colors.white,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 16),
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
                                  'Volver al login',
                                  style: GoogleFonts.manrope(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15.5,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _step(String number, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: ProPalette.secondary,
              shape: BoxShape.circle,
            ),
            child: Text(
              number,
              style: GoogleFonts.manrope(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.manrope(
                color: ProPalette.textMuted,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
