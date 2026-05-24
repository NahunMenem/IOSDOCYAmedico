import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/recetario_service.dart';
import '../theme/docya_theme.dart';
import '../widgets/docya_snackbar.dart';

class RecetarioOrdenesHistorialScreen extends StatefulWidget {
  const RecetarioOrdenesHistorialScreen({super.key});

  @override
  State<RecetarioOrdenesHistorialScreen> createState() =>
      _RecetarioOrdenesHistorialScreenState();
}

class _RecetarioOrdenesHistorialScreenState
    extends State<RecetarioOrdenesHistorialScreen> {
  static const int _pageSize = 4;
  bool _loading = true;
  int _page = 0;
  List<RecetarioOrdenResumen> _ordenes = [];

  int get _totalPages =>
      _ordenes.isEmpty ? 1 : ((_ordenes.length - 1) ~/ _pageSize) + 1;

  List<RecetarioOrdenResumen> get _visibleOrdenes {
    final start = _page * _pageSize;
    final end = (start + _pageSize).clamp(0, _ordenes.length);
    if (start >= _ordenes.length) return const [];
    return _ordenes.sublist(start, end);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final items = await RecetarioService.instance.listarOrdenes();
      if (!mounted) return;
      setState(() {
        _ordenes = items;
        _page = 0;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      DocYaSnackbar.show(
        context,
        title: 'Ordenes',
        message: e.toString().replaceFirst('Exception: ', ''),
        type: SnackType.error,
      );
    }
  }

  Future<String> _ordenUrl(RecetarioOrdenResumen orden) async {
    return await RecetarioService.instance.ordenHtmlUrl(orden.id);
  }

  Future<void> _openOrden(RecetarioOrdenResumen orden) async {
    final target = await _ordenUrl(orden);
    final ok = await launchUrl(Uri.parse(target),
        mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      DocYaSnackbar.show(
        context,
        title: 'Ordenes',
        message: 'No se pudo abrir la orden.',
        type: SnackType.error,
      );
    }
  }

  String _shareText(RecetarioOrdenResumen orden, String url) {
    final paciente =
        orden.paciente.trim().isEmpty ? 'Paciente' : orden.paciente;
    return 'Orden medica de $paciente\n$url';
  }

  Future<void> _shareOrden(
      BuildContext buttonContext, RecetarioOrdenResumen orden) async {
    final box = buttonContext.findRenderObject() as RenderBox?;
    final url = await _ordenUrl(orden);
    await SharePlus.instance.share(ShareParams(
      text: _shareText(orden, url),
      subject: 'Orden medica DocYa',
      title: 'Compartir orden',
      sharePositionOrigin:
          box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    ));
  }

  Future<void> _shareByWhatsApp(RecetarioOrdenResumen orden) async {
    final url = await _ordenUrl(orden);
    final text = Uri.encodeComponent(_shareText(orden, url));
    final ok = await launchUrl(Uri.parse('https://wa.me/?text=$text'),
        mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      DocYaSnackbar.show(
        context,
        title: 'WhatsApp',
        message: 'No se pudo abrir WhatsApp.',
        type: SnackType.error,
      );
    }
  }

  Future<void> _shareByEmail(RecetarioOrdenResumen orden) async {
    final url = await _ordenUrl(orden);
    final subject = Uri.encodeComponent('Orden medica DocYa');
    final body = Uri.encodeComponent(_shareText(orden, url));
    final ok = await launchUrl(Uri.parse('mailto:?subject=$subject&body=$body'),
        mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      DocYaSnackbar.show(
        context,
        title: 'Correo',
        message: 'No se pudo abrir la app de correo.',
        type: SnackType.error,
      );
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
      builder: (context, isDark, _) => _buildScaffold(isDark),
    );
  }

  Widget _buildScaffold(bool isDark) {
    final t = DocYaColors(isDark);
    final urgentes =
        _ordenes.where((o) => o.prioridad.toLowerCase() == 'urgente').length;
    final visibles = _visibleOrdenes;

    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: t.textMain,
        title: Text('Historial de ordenes',
            style: GoogleFonts.manrope(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: t.teal,
          backgroundColor: t.surface,
          onRefresh: _load,
          child: ListView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 32),
            children: [
              _SectionHeader(
                icon: PhosphorIconsRegular.clipboardText,
                iconColor: t.blue,
                eyebrow: 'Ordenes',
                title: 'Historial de ordenes',
                subtitle: 'Laboratorio, imagenes y derivaciones emitidas',
              ),
              const SizedBox(height: 16),
              if (!_loading)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _StatBadge(
                      icon: PhosphorIconsRegular.files,
                      label: '${_ordenes.length} ordenes',
                      color: t.teal,
                    ),
                    _StatBadge(
                      icon: PhosphorIconsRegular.warningCircle,
                      label: '$urgentes urgentes',
                      color: t.amber,
                    ),
                  ],
                ),
              const SizedBox(height: 16),
              if (_loading)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 72),
                  child:
                      Center(child: CircularProgressIndicator(color: t.teal)),
                )
              else if (_ordenes.isEmpty)
                const _EmptyState(
                  icon: PhosphorIconsRegular.clipboardText,
                  title: 'Sin ordenes emitidas',
                  subtitle:
                      'Cuando generes ordenes desde la app, apareceran aca para revisarlas.',
                )
              else
                ...visibles.map(
                  (orden) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _OrdenCard(
                      orden: orden,
                      onOpen: () => _openOrden(orden),
                      onWhatsApp: () => _shareByWhatsApp(orden),
                      onEmail: () => _shareByEmail(orden),
                      onShare: (ctx) => _shareOrden(ctx, orden),
                    ),
                  ),
                ),
              if (!_loading && _ordenes.length > _pageSize)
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

class _OrdenCard extends StatelessWidget {
  final RecetarioOrdenResumen orden;
  final VoidCallback onOpen;
  final VoidCallback onWhatsApp;
  final VoidCallback onEmail;
  final void Function(BuildContext) onShare;

  const _OrdenCard({
    required this.orden,
    required this.onOpen,
    required this.onWhatsApp,
    required this.onEmail,
    required this.onShare,
  });

  Color _priorityColor(DocYaColors t) {
    final value = orden.prioridad.toLowerCase();
    if (value == 'urgente') return t.red;
    if (value == 'preferencial') return t.amber;
    return t.green;
  }

  @override
  Widget build(BuildContext context) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    final priorityColor = _priorityColor(t);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: t.blue.withOpacity(0.13),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: t.blue.withOpacity(0.22)),
                ),
                child: Icon(
                  PhosphorIconsRegular.clipboardText,
                  color: t.blue,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      orden.cuir?.isNotEmpty == true
                          ? 'CUIR ${orden.cuir}'
                          : 'ORDEN #${orden.id}',
                      style: GoogleFonts.manrope(
                        color: t.textMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      orden.paciente,
                      style: GoogleFonts.manrope(
                        color: t.textMain,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      orden.documento,
                      style: GoogleFonts.manrope(
                          color: t.textMuted, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: priorityColor.withOpacity(0.13),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: priorityColor.withOpacity(0.28)),
                ),
                child: Text(
                  orden.prioridad.toUpperCase(),
                  style: GoogleFonts.manrope(
                    color: priorityColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, color: t.textMuted.withOpacity(0.15)),
          ),
          Text(
            orden.diagnostico ?? 'Sin diagnostico',
            style: GoogleFonts.manrope(
              color: t.textMain,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              _InlineMeta(
                icon: PhosphorIconsRegular.listChecks,
                label: orden.tipoLabel,
              ),
              if ((orden.fecha ?? '').isNotEmpty)
                _InlineMeta(
                  icon: PhosphorIconsRegular.calendarBlank,
                  label: orden.fecha!,
                ),
            ],
          ),
          const SizedBox(height: 16),
          _OutlineBtn(
            icon: PhosphorIconsRegular.arrowSquareOut,
            label: 'Abrir orden',
            color: t.teal,
            onTap: onOpen,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _OutlineBtn(
                  icon: PhosphorIconsRegular.whatsappLogo,
                  label: 'WhatsApp',
                  color: const Color(0xFF25D366),
                  onTap: onWhatsApp,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _OutlineBtn(
                  icon: PhosphorIconsRegular.envelopeSimple,
                  label: 'Correo',
                  color: t.textMuted,
                  onTap: onEmail,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Builder(
            builder: (ctx) => GestureDetector(
              onTap: () => onShare(ctx),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 13),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF00D4A8), Color(0xFF0091FF)],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      PhosphorIconsRegular.shareNetwork,
                      color: Color(0xFF032229),
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Compartir',
                      style: GoogleFonts.manrope(
                        color: const Color(0xFF032229),
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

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
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(20),
      ),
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
              Text(
                eyebrow.toUpperCase(),
                style: GoogleFonts.manrope(
                  color: t.textMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: GoogleFonts.manrope(
                  color: t.textMain,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: GoogleFonts.manrope(color: t.textMuted, fontSize: 12),
              ),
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

  const _StatBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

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
        Text(
          label,
          style: GoogleFonts.manrope(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ]),
    );
  }
}

class _OutlineBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _OutlineBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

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
            Text(
              label,
              style: GoogleFonts.manrope(
                color: color,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InlineMeta extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InlineMeta({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: t.textMuted, size: 13),
        const SizedBox(width: 6),
        Text(
          label,
          style: GoogleFonts.manrope(color: t.textMuted, fontSize: 12.5),
        ),
      ],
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

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    return Container(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Icon(icon, size: 48, color: t.textMuted.withOpacity(0.5)),
          const SizedBox(height: 16),
          Text(
            title,
            style: GoogleFonts.manrope(
              color: t.textMain,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: GoogleFonts.manrope(
              color: t.textMuted,
              fontSize: 13,
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
