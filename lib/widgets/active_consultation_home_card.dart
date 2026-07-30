import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../services/active_consultation_service.dart';
import 'pro_ui.dart';

/// Tarjeta persistente que aparece en el Home de DocYa Pro mientras el
/// profesional tenga una consulta asignada o en curso (domicilio o
/// teleconsulta). Desaparece sola cuando [ActiveConsultationService] deja
/// de reportar algo activo (se finaliza, se cancela, o pasa el tiempo de
/// abandono).
class ActiveConsultationHomeCard extends StatelessWidget {
  final ValueChanged<ActiveConsultationInfo> onReingresar;

  const ActiveConsultationHomeCard({super.key, required this.onReingresar});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ActiveConsultationService.instance,
      builder: (context, _) {
        final info = ActiveConsultationService.instance.current;
        if (info == null) return const SizedBox.shrink();

        final colors = _colores(info.fase);
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: colors,
              ),
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: colors.first.withOpacity(0.35),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        info.esTeleconsulta
                            ? PhosphorIconsFill.videoCamera
                            : PhosphorIconsFill.houseLine,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        info.esTeleconsulta
                            ? 'Consulta activa · Teleconsulta'
                            : 'Consulta activa · A domicilio',
                        style: GoogleFonts.manrope(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _fila('Paciente', info.pacienteNombre),
                const SizedBox(height: 4),
                _fila('Estado', _estadoLabel(info)),
                const SizedBox(height: 4),
                _fila('Hora', DateFormat('HH:mm').format(DateTime.now())),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: colors.first,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => onReingresar(info),
                    child: const Text(
                      'Reingresar',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _fila(String label, String valor) {
    return Row(
      children: [
        Text(
          '$label: ',
          style: GoogleFonts.manrope(
            color: Colors.white70,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        Expanded(
          child: Text(
            valor,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.manrope(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  String _estadoLabel(ActiveConsultationInfo info) {
    switch (info.fase) {
      case ConsultaFase.profesionalEnCamino:
        return 'En camino';
      case ConsultaFase.salaLista:
        return 'Sala lista para ingresar';
      case ConsultaFase.enCurso:
        return info.pacienteConectado
            ? 'En curso · Paciente conectado'
            : 'En curso · Esperando al paciente';
      default:
        return info.estado;
    }
  }

  List<Color> _colores(String fase) {
    switch (fase) {
      case ConsultaFase.profesionalEnCamino:
      case ConsultaFase.salaLista:
        return const [Color(0xFF0EA5E9), Color(0xFF0369A1)];
      case ConsultaFase.enCurso:
        return const [Color(0xFF16A34A), Color(0xFF15803D)];
      default:
        return [ProPalette.primary, ProPalette.secondary];
    }
  }
}
