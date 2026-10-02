import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/recetario_service.dart';
import '../theme/docya_theme.dart';
import '../widgets/docya_snackbar.dart';

class RecetarioHistorialScreen extends StatefulWidget {
  const RecetarioHistorialScreen({super.key});

  @override
  State<RecetarioHistorialScreen> createState() =>
      _RecetarioHistorialScreenState();
}

class _RecetarioHistorialScreenState extends State<RecetarioHistorialScreen> {
  static const int _pageSize = 4;
  bool _loading = true;
  int _page = 0;
  List<RecetarioRecetaResumen> _recetas = [];

  int get _totalPages =>
      _recetas.isEmpty ? 1 : ((_recetas.length - 1) ~/ _pageSize) + 1;

  List<RecetarioRecetaResumen> get _visibleRecetas {
    final start = _page * _pageSize;
    final end = (start + _pageSize).clamp(0, _recetas.length);
    if (start >= _recetas.length) return const [];
    return _recetas.sublist(start, end);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final items = await RecetarioService.instance.listarRecetas();
      if (!mounted) return;
      setState(() {
        _recetas = items;
        _page = 0;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      DocYaSnackbar.show(
        context,
        title: 'Historial',
        message: e.toString().replaceFirst('Exception: ', ''),
        type: SnackType.error,
      );
    }
  }

  Future<void> _openRecipe(RecetarioRecetaResumen receta) async {
    try {
      // Las URLs del listado pueden ser relativas o pertenecer a un proveedor
      // externo. El HTML propio siempre se abre con el token del médico.
      final target = await RecetarioService.instance.recetaHtmlUrl(receta.id);
      final ok = await launchUrl(Uri.parse(target),
          mode: LaunchMode.externalApplication);
      if (ok || !mounted) return;
      DocYaSnackbar.show(context,
          title: 'Historial',
          message: 'No se pudo abrir la receta.',
          type: SnackType.error);
    } catch (_) {
      if (!mounted) return;
      DocYaSnackbar.show(context,
          title: 'Historial',
          message: 'No se pudo preparar la receta para abrirla.',
          type: SnackType.error);
    }
  }

  Future<String> _recipeUrl(RecetarioRecetaResumen receta) async {
    return await RecetarioService.instance.recetaHtmlUrl(receta.id);
  }

  Future<void> _anularReceta(RecetarioRecetaResumen receta) async {
    final motivoController = TextEditingController();
    final motivo = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Anular receta'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text(
              'La receta quedará anulada y no podrá utilizarse. Indicá el motivo para dejar constancia.',
            ),
            const SizedBox(height: 14),
            TextField(
              controller: motivoController,
              autofocus: false,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setDialogState(() {}),
              decoration: const InputDecoration(
                labelText: 'Motivo de anulación',
                border: OutlineInputBorder(),
              ),
            ),
          ]),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Volver'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
              onPressed: motivoController.text.trim().isEmpty
                  ? null
                  : () => Navigator.pop(dialogContext, motivoController.text),
              child: const Text('Anular receta'),
            ),
          ],
        ),
      ),
    );
    motivoController.dispose();
    if (motivo == null || motivo.trim().isEmpty || !mounted) return;

    try {
      await RecetarioService.instance
          .anularReceta(recetaId: receta.id, motivo: motivo);
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      DocYaSnackbar.show(context,
          title: 'Receta anulada',
          message: 'La receta quedó anulada correctamente.',
          type: SnackType.success);
    } catch (error) {
      if (!mounted) return;
      DocYaSnackbar.show(context,
          title: 'No se pudo anular',
          message: error.toString().replaceFirst('Exception: ', ''),
          type: SnackType.error);
    }
  }

  String _shareText(RecetarioRecetaResumen receta, String url) {
    final paciente =
        receta.paciente.trim().isEmpty ? 'Paciente' : receta.paciente;
    return 'Receta de $paciente\n$url';
  }

  Future<void> _shareRecipe(
      BuildContext buttonContext, RecetarioRecetaResumen receta) async {
    final box = buttonContext.findRenderObject() as RenderBox?;
    final url = await _recipeUrl(receta);
    await SharePlus.instance.share(ShareParams(
      text: _shareText(receta, url),
      subject: 'Receta DocYa',
      title: 'Compartir receta',
      sharePositionOrigin:
          box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    ));
  }

  Future<void> _shareByWhatsApp(RecetarioRecetaResumen receta) async {
    final url = await _recipeUrl(receta);
    final text = Uri.encodeComponent(_shareText(receta, url));
    final ok = await launchUrl(Uri.parse('https://wa.me/?text=$text'),
        mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      DocYaSnackbar.show(context,
          title: 'WhatsApp',
          message: 'No se pudo abrir WhatsApp.',
          type: SnackType.error);
    }
  }

  Future<void> _shareByEmail(RecetarioRecetaResumen receta) async {
    final url = await _recipeUrl(receta);
    final subject = Uri.encodeComponent('Receta DocYa');
    final body = Uri.encodeComponent(_shareText(receta, url));
    final ok = await launchUrl(Uri.parse('mailto:?subject=$subject&body=$body'),
        mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      DocYaSnackbar.show(context,
          title: 'Correo',
          message: 'No se pudo abrir la app de correo.',
          type: SnackType.error);
    }
  }

  void _nextPage() {
    if (_page + 1 >= _totalPages) return;
    setState(() => _page++);
  }

  void _prevPage() {
    if (_page == 0) return;
    setState(() => _page--);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: DocYaThemeNotifier.instance,
      builder: (context, isDark, _) => _buildScaffold(context, isDark),
    );
  }

  Widget _buildScaffold(BuildContext context, bool isDark) {
    final _kBg = DocYaColors(isDark).bg;
    final _kSurface = DocYaColors(isDark).surface;
    final _kTeal = DocYaColors(isDark).teal;
    final _kGreen = DocYaColors(isDark).green;
    final _kRed = DocYaColors(isDark).red;
    final _kText = DocYaColors(isDark).textMain;
    final visibleRecetas = _visibleRecetas;
    final validas = _recetas.where((r) => r.estado == 'valida').length;
    final anuladas = _recetas.length - validas;

    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: _kText,
        title: Text('Historial de recetas',
            style: GoogleFonts.manrope(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: _kTeal,
          backgroundColor: _kSurface,
          onRefresh: _load,
          child: ListView(
            physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics()),
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 32),
            children: [
              // ── Header ────────────────────────────────────────────────
              _SectionHeader(
                icon: PhosphorIconsRegular.clockCounterClockwise,
                iconColor: _kTeal,
                eyebrow: 'Recetario',
                title: 'Historial de recetas',
                subtitle: 'Recetas emitidas y su estado actual',
              ),
              const SizedBox(height: 16),

              // ── Stats row ─────────────────────────────────────────────
              if (!_loading)
                Row(children: [
                  _StatBadge(
                      icon: PhosphorIconsRegular.files,
                      label: '${_recetas.length} recetas',
                      color: _kTeal),
                  const SizedBox(width: 8),
                  _StatBadge(
                      icon: PhosphorIconsRegular.checkCircle,
                      label: '$validas válidas',
                      color: _kGreen),
                  const SizedBox(width: 8),
                  _StatBadge(
                      icon: PhosphorIconsRegular.xCircle,
                      label: '$anuladas anuladas',
                      color: _kRed),
                ]),

              const SizedBox(height: 16),

              // ── Content ───────────────────────────────────────────────
              if (_loading)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 72),
                  child:
                      Center(child: CircularProgressIndicator(color: _kTeal)),
                )
              else if (_recetas.isEmpty)
                _EmptyState(
                  icon: PhosphorIconsRegular.files,
                  title: 'Sin recetas emitidas',
                  subtitle:
                      'Cuando emitas recetas desde la app, aparecerán acá con su estado.',
                )
              else
                ...visibleRecetas.map((r) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _RecetaCard(
                        receta: r,
                        onOpen: () => _openRecipe(r),
                        onWhatsApp: () => _shareByWhatsApp(r),
                        onEmail: () => _shareByEmail(r),
                        onShare: (ctx) => _shareRecipe(ctx, r),
                        onCancel: r.estado == 'valida'
                            ? () => _anularReceta(r)
                            : null,
                      ),
                    )),
              if (!_loading && _recetas.length > _pageSize)
                _PaginationControls(
                  page: _page,
                  totalPages: _totalPages,
                  onPrev: _page == 0 ? null : _prevPage,
                  onNext: _page + 1 >= _totalPages ? null : _nextPage,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaginationControls extends StatelessWidget {
  final int page;
  final int totalPages;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;

  const _PaginationControls({
    required this.page,
    required this.totalPages,
    this.onPrev,
    this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(children: [
        Expanded(
          child: _PageButton(
            icon: PhosphorIconsRegular.caretLeft,
            label: 'Anterior',
            enabled: onPrev != null,
            onTap: onPrev,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            '${page + 1} / $totalPages',
            style: GoogleFonts.manrope(
              color: t.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Expanded(
          child: _PageButton(
            icon: PhosphorIconsRegular.caretRight,
            label: 'Siguiente',
            enabled: onNext != null,
            onTap: onNext,
          ),
        ),
      ]),
    );
  }
}

class _PageButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback? onTap;

  const _PageButton({
    required this.icon,
    required this.label,
    required this.enabled,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    final color = enabled ? t.teal : t.textMuted;
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withOpacity(0.22)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 14),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.manrope(
                  color: color,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Receta card ──────────────────────────────────────────────────────────────
class _RecetaCard extends StatelessWidget {
  final RecetarioRecetaResumen receta;
  final VoidCallback onOpen;
  final VoidCallback onWhatsApp;
  final VoidCallback onEmail;
  final void Function(BuildContext) onShare;
  final VoidCallback? onCancel;

  const _RecetaCard({
    required this.receta,
    required this.onOpen,
    required this.onWhatsApp,
    required this.onEmail,
    required this.onShare,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    final _kSurface = t.surface;
    final _kMuted = t.textMuted;
    final _kText = t.textMain;
    final _kTeal = t.teal;
    final _kGreen = t.green;
    final _kRed = t.red;
    final isValida = receta.estado == 'valida';
    final statusColor = isValida ? _kGreen : _kRed;
    final statusIcon = isValida
        ? PhosphorIconsRegular.checkCircle
        : PhosphorIconsRegular.xCircle;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ──────────────────────────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.13),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: statusColor.withOpacity(0.22)),
                ),
                child: Icon(statusIcon, color: statusColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      receta.cuir?.isNotEmpty == true
                          ? 'CUIR ${receta.cuir}'
                          : 'RECETA #${receta.id}',
                      style: GoogleFonts.manrope(
                          color: _kMuted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      receta.paciente,
                      style: GoogleFonts.manrope(
                          color: _kText,
                          fontSize: 15,
                          fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(receta.documento,
                        style: GoogleFonts.manrope(
                            color: _kMuted, fontSize: 12.5)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.13),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: statusColor.withOpacity(0.28)),
                ),
                child: Text(
                  receta.estado.toUpperCase(),
                  style: GoogleFonts.manrope(
                      color: statusColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6),
                ),
              ),
            ],
          ),

          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, color: _kMuted.withOpacity(0.15)),
          ),

          // ── Diagnostico ─────────────────────────────────────────────
          Text(
            receta.diagnostico ?? 'Sin diagnóstico',
            style: GoogleFonts.manrope(
                color: _kText,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                height: 1.4),
          ),
          const SizedBox(height: 10),

          // ── Date ────────────────────────────────────────────────────
          if ((receta.fecha ?? '').isNotEmpty)
            Row(children: [
              Icon(PhosphorIconsRegular.calendarBlank,
                  color: _kMuted, size: 13),
              const SizedBox(width: 6),
              Text(receta.fecha!,
                  style: GoogleFonts.manrope(color: _kMuted, fontSize: 12.5)),
            ]),

          const SizedBox(height: 16),

          // ── Abrir receta ─────────────────────────────────────────────
          _OutlineBtn(
            icon: PhosphorIconsRegular.arrowSquareOut,
            label: 'Abrir receta',
            color: _kTeal,
            onTap: onOpen,
          ),
          const SizedBox(height: 8),

          if (onCancel != null) ...[
            _OutlineBtn(
              icon: PhosphorIconsRegular.xCircle,
              label: 'Anular receta',
              color: _kRed,
              onTap: onCancel!,
            ),
            const SizedBox(height: 8),
          ],

          if (isValida) ...[
            // ── WhatsApp + Correo ──────────────────────────────────────
            Row(children: [
              Expanded(
                  child: _OutlineBtn(
                      icon: PhosphorIconsRegular.whatsappLogo,
                      label: 'WhatsApp',
                      color: const Color(0xFF25D366),
                      onTap: onWhatsApp)),
              const SizedBox(width: 8),
              Expanded(
                  child: _OutlineBtn(
                      icon: PhosphorIconsRegular.envelopeSimple,
                      label: 'Correo',
                      color: _kMuted,
                      onTap: onEmail)),
            ]),
            const SizedBox(height: 8),

            Builder(
              builder: (ctx) => GestureDetector(
                onTap: () => onShare(ctx),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [Color(0xFF00D4A8), Color(0xFF0091FF)]),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(PhosphorIconsRegular.shareNetwork,
                          color: Color(0xFF032229), size: 16),
                      const SizedBox(width: 8),
                      Text('Compartir',
                          style: GoogleFonts.manrope(
                              color: const Color(0xFF032229),
                              fontSize: 14,
                              fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
              ),
            ),
          ] else
            Text('Esta receta está anulada y no se puede compartir.',
                style: GoogleFonts.manrope(
                    color: _kRed, fontSize: 12.5, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

// ─── Shared widgets ───────────────────────────────────────────────────────────
class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String eyebrow;
  final String title;
  final String subtitle;

  const _SectionHeader({
    required this.icon,
    required this.iconColor,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    final _kSurface = t.surface;
    final _kMuted = t.textMuted;
    final _kText = t.textMain;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
          color: _kSurface, borderRadius: BorderRadius.circular(20)),
      child: Row(children: [
        Container(
          width: 46,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: iconColor.withOpacity(0.13),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: iconColor, size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(eyebrow.toUpperCase(),
                  style: GoogleFonts.manrope(
                      color: _kMuted,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1)),
              const SizedBox(height: 4),
              Text(title,
                  style: GoogleFonts.manrope(
                      color: _kText,
                      fontSize: 15,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(subtitle,
                  style: GoogleFonts.manrope(color: _kMuted, fontSize: 12)),
            ],
          ),
        ),
      ]),
    );
  }
}

class _StatBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _StatBadge(
      {required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(0.22)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 6),
        Text(label,
            style: GoogleFonts.manrope(
                color: color, fontSize: 12, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

class _OutlineBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _OutlineBtn(
      {required this.icon,
      required this.label,
      required this.color,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.25)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 15),
            const SizedBox(width: 7),
            Text(label,
                style: GoogleFonts.manrope(
                    color: color, fontSize: 13, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _EmptyState(
      {required this.icon, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    final _kMuted = t.textMuted;
    final _kText = t.textMain;
    return Container(
      padding: const EdgeInsets.all(32),
      child: Column(children: [
        Icon(icon, size: 48, color: _kMuted.withOpacity(0.5)),
        const SizedBox(height: 16),
        Text(title,
            style: GoogleFonts.manrope(
                color: _kText, fontSize: 16, fontWeight: FontWeight.w700),
            textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(subtitle,
            style:
                GoogleFonts.manrope(color: _kMuted, fontSize: 13, height: 1.5),
            textAlign: TextAlign.center),
      ]),
    );
  }
}
