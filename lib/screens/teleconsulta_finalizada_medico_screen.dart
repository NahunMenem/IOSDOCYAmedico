import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_menu.dart';

class TeleconsultaFinalizadaMedicoScreen extends StatelessWidget {
  final int medicoId;

  const TeleconsultaFinalizadaMedicoScreen({
    super.key,
    required this.medicoId,
  });

  Future<void> _volverAlInicio(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('consulta_activa_id');
    final idGuardado = (prefs.getString('medico_id') ?? '').trim();
    final nombre = (prefs.getString('medico_nombre') ?? 'Profesional').trim();
    if (!context.mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => HomeMenu(
          userId: idGuardado.isNotEmpty ? idGuardado : medicoId.toString(),
          nombreUsuario: nombre.isNotEmpty ? nombre : 'Profesional',
        ),
      ),
      (route) => false,
    );
  }

  static const _primary = Color(0xFF25D7C8);
  static const _bgBase = Color(0xFF06161D);
  static const _textMain = Color(0xFFE5F6F8);
  static const _textMuted = Color(0xFF9FB6BD);
  static const _textDark = Color(0xFF04232A);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: _bgBase,
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [_bgBase, Color(0xFF0B2732), Color(0xFF071820)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  const Spacer(flex: 2),

                  // ── Icono ─────────────────────────────────────────────
                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _primary.withOpacity(0.14),
                      border: Border.all(color: _primary, width: 1.8),
                      boxShadow: [
                        BoxShadow(
                          color: _primary.withOpacity(0.22),
                          blurRadius: 32,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: const Icon(
                      PhosphorIconsFill.checkCircle,
                      color: _primary,
                      size: 46,
                    ),
                  ),

                  const SizedBox(height: 32),

                  // ── Título ────────────────────────────────────────────
                  Text(
                    'Teleconsulta\nfinalizada',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.manrope(
                      color: _textMain,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      height: 1.15,
                    ),
                  ),

                  const SizedBox(height: 18),

                  // ── Card ──────────────────────────────────────────────
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 16),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.07),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white.withOpacity(0.12)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.14),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(PhosphorIconsRegular.stethoscope,
                            color: _primary, size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'La consulta quedó registrada correctamente. Gracias por brindar atención médica a través de DocYa.',
                            style: GoogleFonts.manrope(
                              color: _textMuted,
                              fontSize: 14.5,
                              height: 1.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const Spacer(flex: 3),

                  // ── Botón volver al inicio ─────────────────────────────
                  ElevatedButton.icon(
                    onPressed: () => _volverAlInicio(context),
                    icon: const Icon(PhosphorIconsRegular.house),
                    label: const Text('Volver al inicio'),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 56),
                      backgroundColor: _primary,
                      foregroundColor: _textDark,
                      elevation: 0,
                      shadowColor: _primary.withOpacity(0.35),
                      textStyle: GoogleFonts.manrope(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
