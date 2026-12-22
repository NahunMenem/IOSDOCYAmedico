import 'package:flutter/material.dart';

import '../services/active_consultation_service.dart';
import 'pro_ui.dart';

/// Barra persistente global (estilo "llamada en curso") que se muestra
/// flotando sobre cualquier pantalla de DocYa Pro mientras el profesional
/// tenga una consulta asignada o en curso. Se alimenta unicamente de
/// [ActiveConsultationService.instance].
class ActiveConsultationBar extends StatelessWidget {
  final ValueChanged<ActiveConsultationInfo> onTap;

  const ActiveConsultationBar({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ActiveConsultationService.instance,
      builder: (context, _) {
        final service = ActiveConsultationService.instance;
        final info = service.current;
        if (info == null || service.ocultarBarGlobal) {
          return const SizedBox.shrink();
        }
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onTap(info),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                  decoration: BoxDecoration(
                    color: _colorFor(info.fase),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.28),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: info.fase == ConsultaFase.enCurso
                              ? const Color(0xFF4ADE80)
                              : Colors.white70,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Icon(_iconFor(info.fase), color: Colors.white, size: 21),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              service.retomarDomicilio
                                  ? 'Domicilio en curso'
                                  : _tituloFor(info),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                              ),
                            ),
                            Text(
                              service.retomarDomicilio
                                  ? 'Volver al domicilio'
                                  : _subtituloFor(info),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.chevron_right_rounded,
                          color: Colors.white70),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  static Color _colorFor(String fase) {
    switch (fase) {
      case ConsultaFase.profesionalEnCamino:
        return const Color(0xFF0E7FB4);
      case ConsultaFase.salaLista:
        return const Color(0xFF0E7FB4);
      case ConsultaFase.enCurso:
        return const Color(0xFF15803D);
      default:
        return ProPalette.secondary;
    }
  }

  static IconData _iconFor(String fase) {
    switch (fase) {
      case ConsultaFase.profesionalEnCamino:
        return Icons.directions_walk_rounded;
      case ConsultaFase.salaLista:
        return Icons.meeting_room_rounded;
      case ConsultaFase.enCurso:
        return Icons.videocam_rounded;
      default:
        return Icons.info_rounded;
    }
  }

  static String _tituloFor(ActiveConsultationInfo info) {
    if (info.esTeleconsulta) {
      return info.fase == ConsultaFase.enCurso
          ? 'Teleconsulta en curso'
          : 'Teleconsulta asignada';
    }
    return info.fase == ConsultaFase.enCurso
        ? 'Consulta en curso'
        : 'Consulta asignada';
  }

  static String _subtituloFor(ActiveConsultationInfo info) {
    final nombre = info.pacienteNombre.trim();
    final base = nombre.isNotEmpty ? nombre : 'Paciente';
    return info.fase == ConsultaFase.enCurso
        ? '$base · Conectado'
        : '$base · Toca para reingresar';
  }
}
