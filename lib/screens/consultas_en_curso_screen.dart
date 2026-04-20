import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../widgets/pro_ui.dart';

class ConsultasEnCursoScreen extends StatelessWidget {
  const ConsultasEnCursoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          'Consulta Activa',
          style: GoogleFonts.manrope(fontWeight: FontWeight.w700),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: ProPalette.textMain,
      ),
      body: ProBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
            children: const [
              ProHeroCard(
                icon: PhosphorIconsRegular.stethoscope,
                eyebrow: 'Estado actual',
                title: 'Sin consulta en curso',
                subtitle:
                    'Cuando aceptes o retomes una atencion activa, esta vista mostrara el acceso directo al domicilio.',
              ),
              SizedBox(height: 18),
              ProEmptyState(
                icon: PhosphorIconsRegular.houseLine,
                title: 'Todavia no hay una visita en desarrollo',
                subtitle:
                    'Espera una nueva asignacion o vuelve a la pantalla principal para ponerte disponible.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
