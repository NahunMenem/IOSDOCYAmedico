import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/login_screen_pro.dart';
import '../widgets/pro_ui.dart';
import 'background_service.dart';

bool _showingExpiredSessionDialog = false;

Future<void> handleExpiredMedicalSession(BuildContext context) async {
  if (_showingExpiredSessionDialog || !context.mounted) return;
  _showingExpiredSessionDialog = true;

  try {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: ProPalette.bgSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
        ),
        title: Text(
          'Tu sesión venció',
          style: GoogleFonts.manrope(
            color: ProPalette.textMain,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          'Para continuar y poder aceptar consultas, cerrá sesión y volvé a iniciar sesión.',
          style: GoogleFonts.manrope(color: ProPalette.textMuted),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cerrar sesión e ingresar'),
          ),
        ],
      ),
    );

    try {
      if (await isBackgroundServiceRunning()) {
        await sendBackgroundCommand('stopService');
      }
    } catch (_) {}

    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();

    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreenPro()),
      (_) => false,
    );
  } finally {
    _showingExpiredSessionDialog = false;
  }
}
