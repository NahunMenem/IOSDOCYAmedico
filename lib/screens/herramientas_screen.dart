import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/recetario_service.dart';
import '../widgets/docya_snackbar.dart';
import '../widgets/pro_ui.dart';
import 'recetario_historial_screen.dart';
import 'recetario_pacientes_screen.dart';

class HerramientasScreen extends StatefulWidget {
  final String medicoId;

  const HerramientasScreen({
    super.key,
    required this.medicoId,
  });

  @override
  State<HerramientasScreen> createState() => _HerramientasScreenState();
}

class _HerramientasScreenState extends State<HerramientasScreen> {
  static final Uri _recetarioWebUri = Uri.parse(
    'https://www.docyarecetario.com',
  );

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
    final hour = DateTime.now().hour;
    if (hour >= 6 && hour < 13) return 'Buenos dias';
    if (hour >= 13 && hour < 20) return 'Buenas tardes';
    return 'Buenas noches';
  }

  String _firstName() {
    final clean = _nombreCompleto.trim();
    if (clean.isEmpty) return 'Doctor';
    return clean.split(RegExp(r'\s+')).first;
  }

  String _initials() {
    final parts = _nombreCompleto
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .toList();
    if (parts.isEmpty) return 'DR';
    return parts.map((part) => part[0]).join().toUpperCase();
  }

  String _fechaHoy() {
    const weekdays = [
      'lunes',
      'martes',
      'miercoles',
      'jueves',
      'viernes',
      'sabado',
      'domingo',
    ];
    const months = [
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

    final now = DateTime.now();
    return '${weekdays[now.weekday - 1]}, ${now.day} de ${months[now.month - 1]} de ${now.year}';
  }

  Future<void> _goToPacientes(RecetarioPacientesMode mode) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RecetarioPacientesScreen(mode: mode),
      ),
    );
    if (mounted) await _cargarDashboard();
  }

  Future<void> _goToHistorial() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const RecetarioHistorialScreen(),
      ),
    );
    if (mounted) await _cargarDashboard();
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

    if (_tipo != 'medico') {
      return _buildAccessDenied();
    }

    return Scaffold(
      backgroundColor: ProPalette.bgBase,
      body: ProBackground(
        child: SafeArea(
          child: RefreshIndicator(
            color: ProPalette.primary,
            backgroundColor: ProPalette.bgSurface,
            onRefresh: _cargarDashboard,
            child: ListView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 110),
              children: [
                _HeaderSection(
                  initials: _initials(),
                  title: '${_greeting()}, ${_firstName()}',
                  subtitle: _fechaHoy(),
                ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.08),
                const SizedBox(height: 18),
                _ActionPillButton(
                  icon: PhosphorIconsRegular.plus,
                  label: 'Nueva Receta',
                  onTap: () => _goToPacientes(RecetarioPacientesMode.receta),
                )
                    .animate()
                    .fadeIn(duration: 380.ms, delay: 40.ms)
                    .slideY(begin: 0.08),
                const SizedBox(height: 20),
                if (_loadingStats)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 70),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: ProPalette.primary,
                      ),
                    ),
                  )
                else
                  GridView.count(
                    crossAxisCount: 2,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    shrinkWrap: true,
                    childAspectRatio: 1.08,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _DashboardStatCard(
                        icon: PhosphorIconsRegular.usersThree,
                        label: 'Mis pacientes',
                        value: '$_totalPacientes',
                        color: ProPalette.primary,
                        onTap: () =>
                            _goToPacientes(RecetarioPacientesMode.browse),
                      ),
                      _DashboardStatCard(
                        icon: PhosphorIconsRegular.link,
                        label: 'Total recetas',
                        value: '$_totalRecetas',
                        color: const Color(0xFF60A5FA),
                        onTap: _goToHistorial,
                      ),
                      _DashboardStatCard(
                        icon: PhosphorIconsRegular.checkCircle,
                        label: 'Recetas activas',
                        value: '$_recetasValidas',
                        color: const Color(0xFF00D084),
                        onTap: _goToHistorial,
                      ),
                      _DashboardStatCard(
                        icon: _matriculaValidada
                            ? PhosphorIconsRegular.sealCheck
                            : PhosphorIconsRegular.clockCountdown,
                        label: 'Matricula',
                        value: _matriculaValidada ? 'Validada' : 'Pendiente',
                        helper: (_matricula ?? '').trim().isEmpty
                            ? null
                            : 'MP $_matricula',
                        color: _matriculaValidada
                            ? const Color(0xFF00D084)
                            : const Color(0xFFFBBF24),
                      ),
                    ],
                  ),
                const SizedBox(height: 22),
                _SectionTitle(
                  title: 'Acciones rapidas',
                  trailing: IconButton(
                    onPressed: _cargarDashboard,
                    icon: const Icon(
                      PhosphorIconsRegular.arrowClockwise,
                      color: ProPalette.textMuted,
                      size: 18,
                    ),
                    tooltip: 'Actualizar',
                  ),
                ).animate().fadeIn(duration: 420.ms, delay: 80.ms),
                const SizedBox(height: 8),
                _QuickActionCard(
                  icon: PhosphorIconsRegular.usersThree,
                  color: ProPalette.primary,
                  title: 'Agregar paciente',
                  subtitle:
                      'Carga un paciente nuevo o edita los existentes desde el recetario nativo.',
                  onTap: () => _goToPacientes(RecetarioPacientesMode.browse),
                )
                    .animate()
                    .fadeIn(duration: 435.ms, delay: 100.ms)
                    .slideY(begin: 0.08),
                const SizedBox(height: 12),
                _QuickActionCard(
                  icon: PhosphorIconsRegular.prescription,
                  color: const Color(0xFF60A5FA),
                  title: 'Emitir receta',
                  subtitle:
                      'Ingresa al flujo nativo de recetas y elige el paciente desde la app.',
                  onTap: () => _goToPacientes(RecetarioPacientesMode.receta),
                )
                    .animate()
                    .fadeIn(duration: 450.ms, delay: 120.ms)
                    .slideY(begin: 0.08),
                const SizedBox(height: 12),
                _QuickActionCard(
                  icon: PhosphorIconsRegular.fileText,
                  color: const Color(0xFF34D399),
                  title: 'Certificados',
                  subtitle:
                      'Genera certificados desde Flutter usando el mismo backend del recetario.',
                  onTap: () =>
                      _goToPacientes(RecetarioPacientesMode.certificado),
                )
                    .animate()
                    .fadeIn(duration: 480.ms, delay: 150.ms)
                    .slideY(begin: 0.08),
                const SizedBox(height: 12),
                _QuickActionCard(
                  icon: PhosphorIconsRegular.desktop,
                  color: const Color(0xFFF59E0B),
                  title: 'Recetario web',
                  subtitle:
                      'Accede tambien al recetario desde la web en tablet o PC con una experiencia optimizada para multiples dispositivos.',
                  badge: 'www.docyarecetario.com',
                  onTap: _openRecetarioWeb,
                )
                    .animate()
                    .fadeIn(duration: 495.ms, delay: 165.ms)
                    .slideY(begin: 0.08),
                const SizedBox(height: 12),
                _QuickActionCard(
                  icon: PhosphorIconsRegular.clockCounterClockwise,
                  color: const Color(0xFFA78BFA),
                  title: 'Historial de recetas',
                  subtitle: 'Revisa el estado y abre recetas emitidas.',
                  onTap: _goToHistorial,
                )
                    .animate()
                    .fadeIn(duration: 510.ms, delay: 180.ms)
                    .slideY(begin: 0.08),
              ],
            ),
          ),
        ),
      ),
    );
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
                'El recetario digital es exclusivo para medicos registrados.',
          ),
        ),
      ),
    );
  }
}

class _HeaderSection extends StatelessWidget {
  final String initials;
  final String title;
  final String subtitle;

  const _HeaderSection({
    required this.initials,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          height: 54,
          width: 54,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              colors: [ProPalette.secondary, ProPalette.primary],
            ),
            boxShadow: [
              BoxShadow(
                color: ProPalette.primary.withValues(alpha: 0.25),
                blurRadius: 18,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Text(
            initials,
            style: GoogleFonts.manrope(
              color: const Color(0xFF03151B),
              fontSize: 22,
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
                title,
                style: GoogleFonts.manrope(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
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
}

class _ActionPillButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ActionPillButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: const LinearGradient(
                colors: [ProPalette.secondary, ProPalette.primary],
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: const Color(0xFF032229), size: 18),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: GoogleFonts.manrope(
                    color: const Color(0xFF032229),
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashboardStatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String? helper;
  final Color color;
  final VoidCallback? onTap;

  const _DashboardStatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.helper,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF19313C),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: color),
          const Spacer(),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.manrope(
              color: color,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: GoogleFonts.manrope(
              color: ProPalette.textMuted,
              fontSize: 13,
            ),
          ),
          if ((helper ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              helper!,
              style: GoogleFonts.manrope(
                color: Colors.white.withValues(alpha: 0.72),
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );

    if (onTap == null) return card;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: card,
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const _SectionTitle({
    required this.title,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title.toUpperCase(),
            style: GoogleFonts.manrope(
              color: ProPalette.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final String? badge;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 48,
                width: 48,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: color.withValues(alpha: 0.22)),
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
                        color: ProPalette.textMain,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      style: GoogleFonts.manrope(
                        color: ProPalette.textMuted,
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                    if ((badge ?? '').trim().isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: color.withValues(alpha: 0.20),
                          ),
                        ),
                        child: Text(
                          badge!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.manrope(
                            color: color,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                PhosphorIconsRegular.caretRight,
                color: color,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
