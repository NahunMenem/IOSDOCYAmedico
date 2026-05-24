import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/recetario_service.dart';
import '../theme/docya_theme.dart';
import '../widgets/docya_snackbar.dart';
import '../widgets/pro_ui.dart';
import 'recetario_certificados_historial_screen.dart';
import 'recetario_historial_screen.dart';
import 'recetario_ordenes_historial_screen.dart';
import 'recetario_pacientes_screen.dart';

// ─── Tokens de tema local ─────────────────────────────────────────────────────
class _T {
  final bool dark;
  const _T(this.dark);

  Color get bg => dark ? const Color(0xFF03151B) : const Color(0xFFF1F5F8);
  Color get surface => dark ? const Color(0xFF0D2732) : Colors.white;
  Color get border => dark ? Colors.transparent : const Color(0xFFE2EBF0);
  Color get textMain => dark ? Colors.white : const Color(0xFF0A2030);
  Color get textMuted =>
      dark ? const Color(0xFF7BA8B8) : const Color(0xFF7A9EAF);
  Color get avatarInk => dark ? const Color(0xFF03151B) : Colors.white;
  Color get teal => dark ? const Color(0xFF00D4A8) : const Color(0xFF00B89A);
  Color get blue => dark ? const Color(0xFF60A5FA) : const Color(0xFF3B82F6);
  Color get green => dark ? const Color(0xFF34D399) : const Color(0xFF059669);
  Color get amber => dark ? const Color(0xFFF59E0B) : const Color(0xFFD97706);
  Color get purple => dark ? const Color(0xFFA78BFA) : const Color(0xFF7C3AED);
}

// ─── Screen ───────────────────────────────────────────────────────────────────
class HerramientasScreen extends StatefulWidget {
  final String medicoId;

  const HerramientasScreen({super.key, required this.medicoId});

  @override
  State<HerramientasScreen> createState() => _HerramientasScreenState();
}

class _HerramientasScreenState extends State<HerramientasScreen> {
  static final Uri _recetarioWebUri =
      Uri.parse('https://www.docyarecetario.com');

  String? _tipo;
  String _nombreCompleto = 'Profesional DocYa';
  String _medicoId = '';
  bool _loaded = false;
  bool _loadingStats = true;
  int _totalPacientes = 0;
  int _totalRecetas = 0;
  int _recetasValidas = 0;
  bool _matriculaValidada = false;
  String? _matricula;

  @override
  void initState() {
    super.initState();
    _initSession();
  }

  Future<void> _initSession() async {
    final prefs = await SharedPreferences.getInstance();
    final tipo = prefs.getString('medico_tipo') ?? 'medico';
    final nombre = prefs.getString('medico_nombre') ?? 'Profesional DocYa';
    final medicoId = (prefs.getString('medico_id') ?? widget.medicoId).trim();

    setState(() {
      _tipo = tipo;
      _nombreCompleto = nombre;
      _medicoId = medicoId;
      _loaded = true;
    });

    if (tipo == 'medico' && medicoId.isNotEmpty) {
      await _cargarDashboard();
    } else {
      setState(() => _loadingStats = false);
    }
  }

  Future<void> _cargarDashboard() async {
    setState(() => _loadingStats = true);
    try {
      final perfilFuture =
          RecetarioService.instance.obtenerPerfilMedico(_medicoId);
      final pacientesFuture = RecetarioService.instance.totalPacientes();
      final recetasFuture = RecetarioService.instance.listarRecetas();

      final perfil = await perfilFuture;
      final totalPacientes = await pacientesFuture;
      final recetas = await recetasFuture;

      if (!mounted) return;
      setState(() {
        _nombreCompleto = perfil.fullName;
        _matricula = perfil.matricula;
        _matriculaValidada = perfil.matriculaValidada;
        _totalPacientes = totalPacientes;
        _totalRecetas = recetas.length;
        _recetasValidas =
            recetas.where((item) => item.estado == 'valida').length;
        _loadingStats = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingStats = false);
      DocYaSnackbar.show(
        context,
        title: 'Recetario',
        message: e.toString().replaceFirst('Exception: ', ''),
        type: SnackType.error,
      );
    }
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h >= 6 && h < 13) return 'Buenos días';
    if (h >= 13 && h < 20) return 'Buenas tardes';
    return 'Buenas noches';
  }

  String _firstName() {
    final c = _nombreCompleto.trim();
    if (c.isEmpty) return 'Doctor';
    return c.split(RegExp(r'\s+')).first;
  }

  String _initials() {
    final parts = _nombreCompleto
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .toList();
    if (parts.isEmpty) return 'DR';
    return parts.map((p) => p[0]).join().toUpperCase();
  }

  String _fechaHoy() {
    const wd = [
      'lunes',
      'martes',
      'miércoles',
      'jueves',
      'viernes',
      'sábado',
      'domingo',
    ];
    const mo = [
      'enero',
      'febrero',
      'marzo',
      'abril',
      'mayo',
      'junio',
      'julio',
      'agosto',
      'septiembre',
      'octubre',
      'noviembre',
      'diciembre',
    ];
    final n = DateTime.now();
    return '${wd[n.weekday - 1]}, ${n.day} de ${mo[n.month - 1]} de ${n.year}';
  }

  Future<void> _goToPacientes(RecetarioPacientesMode mode) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => RecetarioPacientesScreen(mode: mode)),
    );
    if (mounted) await _cargarDashboard();
  }

  Future<void> _goToHistorial() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const RecetarioHistorialScreen()),
    );
    if (mounted) await _cargarDashboard();
  }

  Future<void> _goToHistorialCertificados() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
          builder: (_) => const RecetarioCertificadosHistorialScreen()),
    );
    if (mounted) await _cargarDashboard();
  }

  Future<void> _goToHistorialOrdenes() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
          builder: (_) => const RecetarioOrdenesHistorialScreen()),
    );
    if (mounted) await _cargarDashboard();
  }

  Future<void> _goToOrdenes() async {
    await _goToPacientes(RecetarioPacientesMode.orden);
  }

  Future<void> _openRecetarioWeb() async {
    final opened = await launchUrl(
      _recetarioWebUri,
      mode: LaunchMode.externalApplication,
    );
    if (!mounted || opened) return;
    DocYaSnackbar.show(
      context,
      title: 'Recetario web',
      message: 'No se pudo abrir el acceso web del recetario.',
      type: SnackType.error,
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Scaffold(
        backgroundColor: ProPalette.bgBase,
        body: Center(
          child: CircularProgressIndicator(color: ProPalette.primary),
        ),
      );
    }

    if (_tipo != 'medico') return _buildAccessDenied();

    return ValueListenableBuilder<bool>(
      valueListenable: DocYaThemeNotifier.instance,
      builder: (context, isDark, _) => _buildBody(isDark),
    );
  }

  Widget _buildBody(bool isDark) {
    final t = _T(isDark);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      color: t.bg,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: RefreshIndicator(
            color: t.teal,
            backgroundColor: t.surface,
            onRefresh: _cargarDashboard,
            child: ListView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 110),
              children: [
                // ── Toggle modo claro / oscuro ──────────────────────────
                _ThemeToggle(
                  isDark: isDark,
                  onChanged: DocYaThemeNotifier.instance.setValue,
                ).animate().fadeIn(duration: 280.ms),

                const SizedBox(height: 20),

                // ── Header ─────────────────────────────────────────────
                _buildHeader(t)
                    .animate()
                    .fadeIn(duration: 340.ms)
                    .slideY(begin: 0.07),

                const SizedBox(height: 20),

                // ── CTA Nueva Receta ────────────────────────────────────
                _buildPrimaryShortcuts(t)
                    .animate()
                    .fadeIn(duration: 370.ms, delay: 30.ms)
                    .slideY(begin: 0.07),

                const SizedBox(height: 22),

                // ── Stats grid ─────────────────────────────────────────
                if (_loadingStats)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 60),
                    child: Center(
                      child: CircularProgressIndicator(color: t.teal),
                    ),
                  )
                else
                  _buildStatsGrid(t)
                      .animate()
                      .fadeIn(duration: 390.ms, delay: 50.ms),

                const SizedBox(height: 22),

                // ── Sección acciones rápidas ────────────────────────────
                _buildSectionTitle(t)
                    .animate()
                    .fadeIn(duration: 410.ms, delay: 70.ms),

                const SizedBox(height: 10),

                // ── Action cards ────────────────────────────────────────
                ..._buildActionCards(t),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Secciones ─────────────────────────────────────────────────────────────

  Widget _buildHeader(_T t) {
    return Row(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF00E5C3), Color(0xFF0094FF)],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF00D4A8).withOpacity(0.22),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Text(
            _initials(),
            style: GoogleFonts.manrope(
              color: t.avatarInk,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_greeting()}, ${_firstName()}',
                style: GoogleFonts.manrope(
                  color: t.textMain,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                _fechaHoy(),
                style: GoogleFonts.manrope(
                  color: t.textMuted,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPrimaryShortcuts(_T t) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _QuickCreateButton(
                icon: PhosphorIconsRegular.prescription,
                label: 'Nueva receta',
                onTap: () => _goToPacientes(RecetarioPacientesMode.receta),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _QuickCreateButton(
                icon: PhosphorIconsRegular.fileText,
                label: 'Nuevo cert.',
                onTap: () => _goToPacientes(RecetarioPacientesMode.certificado),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _QuickCreateButton(
          icon: PhosphorIconsRegular.clipboardText,
          label: 'Nueva orden',
          onTap: _goToOrdenes,
        ),
      ],
    );
  }

  Widget _buildStatsGrid(_T t) {
    final matriculaColor = _matriculaValidada ? t.green : t.amber;
    final matriculaIcon = _matriculaValidada
        ? PhosphorIconsRegular.sealCheck
        : PhosphorIconsRegular.clockCountdown;
    final matriculaLabel =
        (_matricula ?? '').trim().isEmpty ? 'Matrícula' : 'MP $_matricula';

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _StatCard(
                icon: PhosphorIconsRegular.usersThree,
                value: '$_totalPacientes',
                label: 'Mis pacientes',
                color: t.teal,
                t: t,
                onTap: () => _goToPacientes(RecetarioPacientesMode.browse),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                icon: PhosphorIconsRegular.link,
                value: '$_totalRecetas',
                label: 'Total recetas',
                color: t.blue,
                t: t,
                onTap: _goToHistorial,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                icon: PhosphorIconsRegular.checkCircle,
                value: '$_recetasValidas',
                label: 'Recetas activas',
                color: t.green,
                t: t,
                onTap: _goToHistorial,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                icon: matriculaIcon,
                value: _matriculaValidada ? 'Validada' : 'Pendiente',
                label: matriculaLabel,
                color: matriculaColor,
                t: t,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSectionTitle(_T t) {
    return Row(
      children: [
        Expanded(
          child: Text(
            'ACCIONES RÁPIDAS',
            style: GoogleFonts.manrope(
              color: t.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
            ),
          ),
        ),
        GestureDetector(
          onTap: _cargarDashboard,
          child: Icon(
            PhosphorIconsRegular.arrowClockwise,
            color: t.textMuted,
            size: 18,
          ),
        ),
      ],
    );
  }

  List<Widget> _buildActionCards(_T t) {
    final items = [
      (
        icon: PhosphorIconsRegular.usersThree,
        color: t.teal,
        title: 'Agregar paciente',
        subtitle: 'Carga o edita pacientes del recetario',
        onTap: () => _goToPacientes(RecetarioPacientesMode.browse),
      ),
      (
        icon: PhosphorIconsRegular.prescription,
        color: t.blue,
        title: 'Emitir receta',
        subtitle: 'Elige paciente y emite receta nativa',
        onTap: () => _goToPacientes(RecetarioPacientesMode.receta),
      ),
      (
        icon: PhosphorIconsRegular.fileText,
        color: t.green,
        title: 'Certificados',
        subtitle: 'Genera certificados médicos digitales',
        onTap: () => _goToPacientes(RecetarioPacientesMode.certificado),
      ),
      (
        icon: PhosphorIconsRegular.clipboardText,
        color: t.blue,
        title: 'Ordenes medicas',
        subtitle: 'Laboratorio, imagenes y derivaciones',
        onTap: _goToOrdenes,
      ),
      (
        icon: PhosphorIconsRegular.desktop,
        color: t.amber,
        title: 'Recetario web',
        subtitle: 'www.docyarecetario.com',
        onTap: _openRecetarioWeb,
      ),
      (
        icon: PhosphorIconsRegular.clockCounterClockwise,
        color: t.purple,
        title: 'Historial de recetas',
        subtitle: 'Revisa recetas emitidas y sus estados',
        onTap: _goToHistorial,
      ),
      (
        icon: PhosphorIconsRegular.fileText,
        color: t.green,
        title: 'Historial de certificados',
        subtitle: 'Revisa certificados emitidos y compártelos',
        onTap: _goToHistorialCertificados,
      ),
      (
        icon: PhosphorIconsRegular.clipboardText,
        color: t.blue,
        title: 'Historial de ordenes',
        subtitle: 'Revisa ordenes emitidas y compartelas',
        onTap: _goToHistorialOrdenes,
      ),
    ];

    return items.indexed
        .map(
          (entry) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _ActionCard(
              icon: entry.$2.icon,
              color: entry.$2.color,
              title: entry.$2.title,
              subtitle: entry.$2.subtitle,
              onTap: entry.$2.onTap,
              t: t,
            )
                .animate()
                .fadeIn(duration: 400.ms, delay: (90 + entry.$1 * 40).ms)
                .slideY(begin: 0.06),
          ),
        )
        .toList();
  }

  Widget _buildAccessDenied() {
    return Scaffold(
      backgroundColor: ProPalette.bgBase,
      appBar: AppBar(
        backgroundColor: ProPalette.bgBase,
        elevation: 0,
        foregroundColor: ProPalette.textMain,
        title: Text(
          'Herramientas',
          style: GoogleFonts.manrope(fontWeight: FontWeight.w700),
        ),
      ),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: ProEmptyState(
            icon: PhosphorIconsRegular.lockKey,
            title: 'Acceso restringido',
            subtitle:
                'El recetario digital es exclusivo para médicos registrados.',
          ),
        ),
      ),
    );
  }
}

// ─── Toggle modo claro / oscuro ───────────────────────────────────────────────
class _ThemeToggle extends StatelessWidget {
  final bool isDark;
  final ValueChanged<bool> onChanged;

  const _ThemeToggle({required this.isDark, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withOpacity(0.07)
              : const Color(0xFF0A2030).withOpacity(0.07),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isDark
                ? Colors.white.withOpacity(0.10)
                : const Color(0xFF0A2030).withOpacity(0.10),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _TogglePill(
              icon: PhosphorIconsRegular.sun,
              label: 'Claro',
              active: !isDark,
              isDark: isDark,
              onTap: () => onChanged(false),
            ),
            _TogglePill(
              icon: PhosphorIconsRegular.moon,
              label: 'Oscuro',
              active: isDark,
              isDark: isDark,
              onTap: () => onChanged(true),
            ),
          ],
        ),
      ),
    );
  }
}

class _TogglePill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final bool isDark;
  final VoidCallback onTap;

  const _TogglePill({
    required this.icon,
    required this.label,
    required this.active,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeBg = isDark ? const Color(0xFF00D4A8) : const Color(0xFF0A2030);
    final activeText = isDark ? const Color(0xFF032229) : Colors.white;
    final inactiveText =
        isDark ? const Color(0xFF7BA8B8) : const Color(0xFF7A9EAF);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: active ? activeBg : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: active ? activeText : inactiveText),
            const SizedBox(width: 5),
            Text(
              label,
              style: GoogleFonts.manrope(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: active ? activeText : inactiveText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Stat card ────────────────────────────────────────────────────────────────
class _QuickCreateButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickCreateButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: const LinearGradient(
            colors: [Color(0xFF00D4A8), Color(0xFF0091FF)],
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF00D4A8).withOpacity(0.22),
              blurRadius: 16,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(PhosphorIconsRegular.plus,
                color: Color(0xFF032229), size: 15),
            const SizedBox(width: 5),
            Icon(icon, color: const Color(0xFF032229), size: 15),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.manrope(
                  color: const Color(0xFF032229),
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;
  final _T t;
  final VoidCallback? onTap;

  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
    required this.t,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 12),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.manrope(
              color: color,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: GoogleFonts.manrope(color: t.textMuted, fontSize: 12),
          ),
        ],
      ),
    );

    if (onTap == null) return card;
    return GestureDetector(onTap: onTap, child: card);
  }
}

// ─── Action card ──────────────────────────────────────────────────────────────
class _ActionCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final _T t;

  const _ActionCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.t,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: t.border),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: color.withOpacity(0.20)),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.manrope(
                      color: t.textMain,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: GoogleFonts.manrope(
                      color: t.textMuted,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              PhosphorIconsRegular.caretRight,
              color: color.withOpacity(0.65),
              size: 16,
            ),
          ],
        ),
      ),
    );
  }
}
