import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/active_consultation_service.dart';
import '../services/consulta_navigation.dart';
import '../widgets/active_consultation_home_card.dart';
import '../widgets/pro_ui.dart';

/// "Mis consultas" del lado profesional: la consulta activa (si hay) arriba
/// de todo, lista para reingresar sin volver a aceptar nada. Se alimenta de
/// [ActiveConsultationService], la misma fuente de verdad que la tarjeta
/// del Home y la barra global.
class ConsultasEnCursoScreen extends StatefulWidget {
  const ConsultasEnCursoScreen({super.key});

  @override
  State<ConsultasEnCursoScreen> createState() =>
      _ConsultasEnCursoScreenState();
}

class _ConsultasEnCursoScreenState extends State<ConsultasEnCursoScreen> {
  @override
  void initState() {
    super.initState();
    _refrescar();
  }

  Future<void> _refrescar() async {
    final prefs = await SharedPreferences.getInstance();
    final medicoId = prefs.getString('medico_id') ?? '';
    if (medicoId.isEmpty) return;
    await ActiveConsultationService.instance.refrescar(medicoId);
  }

  Future<void> _reingresar(ActiveConsultationInfo info) async {
    final prefs = await SharedPreferences.getInstance();
    final medicoId = prefs.getString('medico_id') ?? '';
    if (!mounted) return;
    Navigator.of(context).push(
      buildActiveConsultationRoute(info, medicoId: medicoId),
    );
  }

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
          child: RefreshIndicator(
            onRefresh: _refrescar,
            color: ProPalette.primary,
            backgroundColor: ProPalette.bgSurface,
            child: AnimatedBuilder(
              animation: ActiveConsultationService.instance,
              builder: (context, _) {
                final info = ActiveConsultationService.instance.current;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
                  children: [
                    if (info != null)
                      ActiveConsultationHomeCard(onReingresar: _reingresar)
                    else ...[
                      const ProHeroCard(
                        icon: PhosphorIconsRegular.stethoscope,
                        eyebrow: 'Estado actual',
                        title: 'Sin consulta en curso',
                        subtitle:
                            'Cuando aceptes o retomes una atencion activa, esta vista mostrara el acceso directo a la consulta.',
                      ),
                      const SizedBox(height: 18),
                      const ProEmptyState(
                        icon: PhosphorIconsRegular.houseLine,
                        title: 'Todavia no hay una atencion en desarrollo',
                        subtitle:
                            'Espera una nueva asignacion o vuelve a la pantalla principal para ponerte disponible.',
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
