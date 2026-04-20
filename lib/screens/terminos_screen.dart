import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../widgets/pro_ui.dart';

class TerminosScreen extends StatelessWidget {
  const TerminosScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ProBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withOpacity(0.08),
                      ),
                      icon: const Icon(
                        PhosphorIconsRegular.arrowLeft,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Terminos y condiciones',
                        style: GoogleFonts.manrope(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ProHeroCard(
                        icon: PhosphorIconsRegular.fileText,
                        eyebrow: 'DocYa Pro',
                        title: 'Antes de continuar',
                        subtitle:
                            'Te resumimos las reglas basicas para usar la plataforma de forma clara y profesional.',
                      ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.08),
                      const SizedBox(height: 18),
                      _glass(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Al registrarte en DocYa Pro aceptas estos terminos. Te recomendamos leerlos completos antes de continuar.',
                              style: GoogleFonts.manrope(
                                color: ProPalette.textMain,
                                fontSize: 14,
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: 20),
                            _section(
                              '1. Registro y veracidad de datos',
                              'Confirmas que los datos cargados son reales, incluyendo matricula profesional, especialidad y documentacion.',
                            ),
                            _section(
                              '2. Conducta profesional',
                              'Debes brindar atencion respetuosa, etica y ajustada a la normativa vigente. Cualquier conducta inapropiada puede derivar en suspension de la cuenta.',
                            ),
                            _section(
                              '3. Confidencialidad',
                              'La informacion de los pacientes es confidencial y debe resguardarse en todo momento. Su mal uso sera considerado falta grave.',
                            ),
                            _section(
                              '4. Pagos y comisiones',
                              'DocYa Pro retiene la comision correspondiente por cada consulta y las liquidaciones se acreditan segun la modalidad vigente informada por la plataforma.',
                            ),
                            _section(
                              '5. Aceptacion',
                              'Al registrarte y usar DocYa Pro confirmas que aceptas estos terminos y condiciones.',
                              isLast: true,
                            ),
                          ],
                        ),
                      ).animate().fadeIn(duration: 350.ms, delay: 60.ms).slideY(begin: 0.08),
                      const SizedBox(height: 18),
                      Center(
                        child: Text(
                          'DocYa Pro © 2026',
                          style: GoogleFonts.manrope(
                            color: Colors.white54,
                            fontSize: 12,
                          ),
                        ),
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

  Widget _glass({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withOpacity(0.10)),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _section(String title, String body, {bool isLast = false}) {
    return Container(
      margin: EdgeInsets.only(bottom: isLast ? 0 : 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.manrope(
              color: Colors.white,
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: GoogleFonts.manrope(
              color: ProPalette.textMuted,
              fontSize: 13.5,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
