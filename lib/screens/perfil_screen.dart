import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../globals.dart';
import '../services/background_service.dart';
import '../widgets/docya_snackbar.dart';
import '../widgets/pro_ui.dart';
import 'dashboard_screen.dart';
import 'editar_alias_screen.dart';
import 'login_screen_pro.dart';
import 'perfil_profesional_screen.dart';

class PerfilScreen extends StatefulWidget {
  final String nombreUsuario;
  final String medicoId;
  final VoidCallback? onComoFunciona;

  const PerfilScreen({
    super.key,
    required this.nombreUsuario,
    required this.medicoId,
    this.onComoFunciona,
  });

  @override
  State<PerfilScreen> createState() => _PerfilScreenState();
}

class _PerfilScreenState extends State<PerfilScreen> {
  String? alias;
  String? fotoUrl;
  String? nombreCompleto;
  String? matricula;
  String? email;
  String? telefono;
  String? especialidad;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _cargarPerfil();
  }

  Future<void> _cargarPerfil() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token =
          prefs.getString('token') ?? prefs.getString('auth_token_medico');

      final res = await http.get(
        Uri.parse('$API_URL/medicos/${widget.medicoId}'),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
      );

      if (res.statusCode != 200) {
        throw Exception(res.body);
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        alias = data['alias_cbu']?.toString();
        fotoUrl = data['foto_perfil']?.toString();
        nombreCompleto = data['full_name']?.toString();
        matricula = data['matricula']?.toString();
        email = data['email']?.toString();
        telefono = data['telefono']?.toString();
        especialidad = data['especialidad']?.toString();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      DocYaSnackbar.show(
        context,
        title: 'Error',
        message: 'No se pudo cargar el perfil: $e',
        type: SnackType.error,
      );
    }
  }

  Future<void> _cambiarFoto() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile == null) return;

    final file = File(pickedFile.path);
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$API_URL/medicos/${widget.medicoId}/foto'),
    );
    request.files.add(await http.MultipartFile.fromPath('file', file.path));

    try {
      final response = await request.send();
      if (response.statusCode != 200) {
        throw Exception('Codigo ${response.statusCode}');
      }

      final body = await response.stream.bytesToString();
      final data = jsonDecode(body) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() => fotoUrl = data['foto_url']?.toString());
      DocYaSnackbar.show(
        context,
        title: 'Foto actualizada',
        message: 'Tu foto de perfil se actualizo correctamente.',
        type: SnackType.success,
      );
    } catch (e) {
      if (!mounted) return;
      DocYaSnackbar.show(
        context,
        title: 'Error',
        message: 'No se pudo subir la foto: $e',
        type: SnackType.error,
      );
    }
  }

  void _confirmarEliminacionMedico(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) {
        return AlertDialog(
          backgroundColor: ProPalette.bgSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: Colors.white.withOpacity(0.10)),
          ),
          title: Text(
            'Eliminar cuenta',
            style: GoogleFonts.manrope(
              color: ProPalette.textMain,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Text(
            'Esta accion eliminara tu cuenta de medico. Las consultas historicas se conservaran por motivos clinicos y administrativos.',
            style: GoogleFonts.manrope(
              color: ProPalette.textMuted,
              fontSize: 14,
              height: 1.35,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancelar',
                style: GoogleFonts.manrope(color: ProPalette.textMuted),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _eliminarCuentaMedico();
              },
              child: Text(
                'Eliminar',
                style: GoogleFonts.manrope(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _eliminarCuentaMedico() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token =
          prefs.getString('token') ?? prefs.getString('auth_token_medico');

      final res = await http.delete(
        Uri.parse('$API_URL/medicos/${widget.medicoId}/delete'),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
      );

      if (res.statusCode != 200) {
        throw Exception(res.body);
      }

      await prefs.clear();
      if (!mounted) return;

      DocYaSnackbar.show(
        context,
        title: 'Cuenta eliminada',
        message: 'Tu cuenta se elimino correctamente.',
        type: SnackType.success,
      );

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreenPro()),
        (_) => false,
      );
    } catch (e) {
      if (!mounted) return;
      DocYaSnackbar.show(
        context,
        title: 'Error',
        message: 'No se pudo eliminar la cuenta: $e',
        type: SnackType.error,
      );
    }
  }

  Future<void> _cerrarSesion() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ProPalette.bgSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: Colors.white.withOpacity(0.10)),
        ),
        title: Text(
          'Cerrar sesion',
          style: GoogleFonts.manrope(
            color: ProPalette.textMain,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          'Seguro que quieres cerrar sesion?',
          style: GoogleFonts.manrope(color: ProPalette.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancelar',
              style: GoogleFonts.manrope(color: ProPalette.textMuted),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Cerrar',
              style: GoogleFonts.manrope(
                color: Colors.redAccent,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    final prefs = await SharedPreferences.getInstance();
    final token =
        prefs.getString('token') ?? prefs.getString('auth_token_medico');

    try {
      await http.post(
        Uri.parse('$API_URL/medico/${widget.medicoId}/status'),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode(
            {'disponible': false, 'platform': Platform.operatingSystem}),
      );
    } catch (_) {}

    try {
      if (await isBackgroundServiceRunning()) {
        await sendBackgroundCommand('stopService');
      }
    } catch (_) {}

    await prefs.setBool('disponible', false);
    await prefs.clear();
    if (!mounted) return;

    DocYaSnackbar.show(
      context,
      title: 'Sesion finalizada',
      message: 'Cerraste sesion correctamente.',
      type: SnackType.info,
    );

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreenPro()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          'Mi Perfil',
          style: GoogleFonts.manrope(fontWeight: FontWeight.w700),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: ProPalette.textMain,
      ),
      body: ProBackground(
        child: SafeArea(
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: ProPalette.primary),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 120),
                  children: [
                    _profileHeader()
                        .animate()
                        .fadeIn(duration: 280.ms)
                        .slideY(begin: 0.08),
                    const SizedBox(height: 16),
                    _heroProfile()
                        .animate()
                        .fadeIn(duration: 350.ms)
                        .slideY(begin: 0.08),
                    const SizedBox(height: 18),
                    _quickInsights()
                        .animate()
                        .fadeIn(duration: 390.ms)
                        .slideY(begin: 0.1),
                    const SizedBox(height: 18),
                    ProGlassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const ProEyebrow(text: 'Datos profesionales'),
                          const SizedBox(height: 14),
                          _infoTile(
                            PhosphorIconsRegular.identificationCard,
                            'Matricula',
                            matricula,
                          ),
                          _divider(),
                          _infoTile(
                            PhosphorIconsRegular.envelopeSimple,
                            'Email',
                            email,
                          ),
                          _divider(),
                          _infoTile(
                            PhosphorIconsRegular.phone,
                            'Telefono',
                            telefono,
                          ),
                          _divider(),
                          _tappableTile(
                            icon: PhosphorIconsRegular.wallet,
                            title: 'Alias / CBU',
                            subtitle: alias,
                            onTap: () async {
                              final nuevoAlias = await Navigator.push<String>(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => EditarAliasScreen(
                                    medicoId: widget.medicoId,
                                    aliasActual: alias,
                                  ),
                                ),
                              );

                              if (!context.mounted || nuevoAlias == null) {
                                return;
                              }
                              setState(() => alias = nuevoAlias);
                              DocYaSnackbar.show(
                                context,
                                title: 'Alias actualizado',
                                message: 'Tu alias se guardo correctamente.',
                                type: SnackType.success,
                              );
                            },
                          ),
                        ],
                      ),
                    ).animate().fadeIn(duration: 430.ms).slideY(begin: 0.1),
                    const SizedBox(height: 18),
                    _actionCard(
                      icon: PhosphorIconsRegular.chartBar,
                      title: 'Mis ganancias',
                      subtitle:
                          'Consulta ingresos semanales y saldo pendiente.',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                DashboardScreen(medicoId: widget.medicoId),
                          ),
                        );
                      },
                    ).animate().fadeIn(duration: 500.ms).slideY(begin: 0.12),
                    const SizedBox(height: 12),
                    _actionCard(
                      icon: PhosphorIconsRegular.identificationCard,
                      title: 'Mi perfil profesional',
                      subtitle:
                          'Gestioná matrículas, especialidades y tu formación médica.',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PerfilProfesionalScreen(
                              medicoId: widget.medicoId,
                            ),
                          ),
                        );
                      },
                    ).animate().fadeIn(duration: 510.ms).slideY(begin: 0.12),
                    if (widget.onComoFunciona != null) ...[
                      const SizedBox(height: 12),
                      _actionCard(
                        icon: Icons.help_outline_rounded,
                        title: 'Como funciona DocYa Pro',
                        subtitle:
                            'Repasa el paso a paso para aceptar, atender y finalizar consultas.',
                        onTap: widget.onComoFunciona!,
                      ).animate().fadeIn(duration: 520.ms).slideY(begin: 0.12),
                    ],
                    const SizedBox(height: 22),
                    _dangerButton(
                      icon: PhosphorIconsRegular.signOut,
                      label: 'Cerrar sesion',
                      onTap: _cerrarSesion,
                    ),
                    const SizedBox(height: 12),
                    _dangerButton(
                      icon: PhosphorIconsRegular.trash,
                      label: 'Eliminar cuenta',
                      outlined: true,
                      onTap: () => _confirmarEliminacionMedico(context),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _profileHeader() {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ProEyebrow(text: 'Cuenta DocYa'),
              const SizedBox(height: 6),
              Text(
                'Tu perfil profesional',
                style: GoogleFonts.manrope(
                  color: ProPalette.textMain,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white.withOpacity(0.10)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                PhosphorIconsRegular.sealCheck,
                color: ProPalette.accent,
                size: 16,
              ),
              const SizedBox(width: 8),
              Text(
                'Verificado',
                style: GoogleFonts.manrope(
                  color: ProPalette.textMain,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _heroProfile() {
    return ProGlassCard(
      child: Column(
        children: [
          GestureDetector(
            onTap: _cambiarFoto,
            child: Stack(
              alignment: Alignment.bottomRight,
              children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [
                        ProPalette.accent,
                        ProPalette.secondary.withOpacity(0.85),
                      ],
                    ),
                  ),
                  child: CircleAvatar(
                    radius: 54,
                    backgroundColor: ProPalette.bgSurface,
                    backgroundImage: (fotoUrl != null && fotoUrl!.isNotEmpty)
                        ? NetworkImage(fotoUrl!)
                        : null,
                    child: (fotoUrl == null || fotoUrl!.isEmpty)
                        ? const Icon(
                            PhosphorIconsRegular.user,
                            color: ProPalette.textMain,
                            size: 40,
                          )
                        : null,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: ProPalette.secondary,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.22),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    PhosphorIconsRegular.camera,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ProEyebrow(text: 'Profesional DocYa'),
          const SizedBox(height: 6),
          Text(
            nombreCompleto ?? widget.nombreUsuario,
            textAlign: TextAlign.center,
            style: GoogleFonts.manrope(
              color: ProPalette.textMain,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            especialidad ?? 'Especialidad no configurada',
            textAlign: TextAlign.center,
            style: GoogleFonts.manrope(
              color: ProPalette.textMuted,
              fontSize: 14.5,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _profileChip(
                  label: 'Matricula',
                  value:
                      matricula?.isNotEmpty == true ? matricula! : 'Pendiente',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _profileChip(
                  label: 'Alias',
                  value: alias?.isNotEmpty == true ? alias! : 'Sin configurar',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _quickInsights() {
    return Row(
      children: [
        Expanded(
          child: _insightCard(
            icon: PhosphorIconsRegular.chartBar,
            title: 'Ganancias',
            subtitle: 'Consulta tus ingresos y saldos.',
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _insightCard(
            icon: PhosphorIconsRegular.wallet,
            title: 'Cobros',
            subtitle: 'Mantene tu alias actualizado.',
          ),
        ),
      ],
    );
  }

  Widget _insightCard({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return ProGlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 40,
            width: 40,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: ProPalette.secondary.withOpacity(0.14),
              border: Border.all(
                color: ProPalette.secondary.withOpacity(0.22),
              ),
            ),
            child: Icon(icon, color: ProPalette.primary, size: 20),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: GoogleFonts.manrope(
              color: ProPalette.textMain,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: GoogleFonts.manrope(
              color: ProPalette.textMuted,
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _profileChip({required String label, required String value}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.manrope(
              color: ProPalette.textMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.manrope(
              color: ProPalette.textMain,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoTile(IconData icon, String title, String? subtitle) {
    return Row(
      children: [
        Container(
          height: 42,
          width: 42,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: ProPalette.primary.withOpacity(0.14),
            border: Border.all(color: ProPalette.primary.withOpacity(0.20)),
          ),
          child: Icon(icon, color: ProPalette.primary, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.manrope(
                  color: ProPalette.textMain,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle == null || subtitle.isEmpty
                    ? 'No configurado'
                    : subtitle,
                style: GoogleFonts.manrope(
                  color: ProPalette.textMuted,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tappableTile({
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              height: 42,
              width: 42,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: ProPalette.primary.withOpacity(0.14),
                border: Border.all(color: ProPalette.primary.withOpacity(0.20)),
              ),
              child: Icon(icon, color: ProPalette.primary, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.manrope(
                      color: ProPalette.textMain,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle == null || subtitle.isEmpty
                        ? 'Toca para configurarlo'
                        : subtitle,
                    style: GoogleFonts.manrope(
                      color: ProPalette.textMuted,
                      fontSize: 13.5,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              PhosphorIconsRegular.caretRight,
              color: ProPalette.textMuted.withOpacity(0.72),
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: ProGlassCard(
        child: Row(
          children: [
            Container(
              height: 50,
              width: 50,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: ProPalette.secondary.withOpacity(0.14),
                border: Border.all(
                  color: ProPalette.secondary.withOpacity(0.22),
                ),
              ),
              child: Icon(icon, color: ProPalette.primary, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.manrope(
                      color: ProPalette.textMain,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: GoogleFonts.manrope(
                      color: ProPalette.textMuted,
                      fontSize: 13.2,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              PhosphorIconsRegular.caretRight,
              color: ProPalette.textMuted.withOpacity(0.72),
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _dangerButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool outlined = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Ink(
        height: 52,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: outlined
              ? Colors.transparent
              : Colors.redAccent.withOpacity(0.12),
          border: Border.all(color: Colors.redAccent.withOpacity(0.72)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.redAccent, size: 18),
            const SizedBox(width: 10),
            Text(
              label,
              style: GoogleFonts.manrope(
                color: Colors.redAccent,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _divider() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Divider(
        color: Colors.white.withOpacity(0.08),
        height: 1,
      ),
    );
  }
}
