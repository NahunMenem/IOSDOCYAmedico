import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/recetario_service.dart';
import '../theme/docya_theme.dart';
import '../widgets/docya_snackbar.dart';

class RecetarioCertificadosHistorialScreen extends StatefulWidget {
  const RecetarioCertificadosHistorialScreen({super.key});

  @override
  State<RecetarioCertificadosHistorialScreen> createState() =>
      _RecetarioCertificadosHistorialScreenState();
}

class _RecetarioCertificadosHistorialScreenState
    extends State<RecetarioCertificadosHistorialScreen> {
  static const int _pageSize = 4;
  bool _loading = true;
  int _page = 0;
  List<RecetarioCertificadoResumen> _certificados = [];

  int get _totalPages =>
      _certificados.isEmpty ? 1 : ((_certificados.length - 1) ~/ _pageSize) + 1;

  List<RecetarioCertificadoResumen> get _visibleCertificados {
    final start = _page * _pageSize;
    final end = (start + _pageSize).clamp(0, _certificados.length);
    if (start >= _certificados.length) return const [];
    return _certificados.sublist(start, end);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final items = await RecetarioService.instance.listarCertificados();
      if (!mounted) return;
      setState(() {
        _certificados = items;
        _page = 0;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      DocYaSnackbar.show(
        context,
        title: 'Certificados',
        message: e.toString().replaceFirst('Exception: ', ''),
        type: SnackType.error,
      );
    }
  }

  Future<String> _certificadoUrl(
      RecetarioCertificadoResumen certificado) async {
    return await RecetarioService.instance.certificadoHtmlUrl(certificado.id);
  }

  Future<void> _openCertificate(RecetarioCertificadoResumen certificado) async {
    final target = await _certificadoUrl(certificado);
    final ok = await launchUrl(Uri.parse(target),
        mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      DocYaSnackbar.show(
        context,
        title: 'Certificados',
        message: 'No se pudo abrir el certificado.',
        type: SnackType.error,
      );
    }
  }

  String _shareText(RecetarioCertificadoResumen certificado, String url) {
    final paciente =
        certificado.paciente.trim().isEmpty ? 'Paciente' : certificado.paciente;
    return 'Certificado de $paciente\n$url';
  }

  Future<void> _shareCertificate(BuildContext buttonContext,
      RecetarioCertificadoResumen certificado) async {
    final box = buttonContext.findRenderObject() as RenderBox?;
    final url = await _certificadoUrl(certificado);
    await SharePlus.instance.share(ShareParams(
      text: _shareText(certificado, url),
      subject: 'Certificado DocYa',
      title: 'Compartir certificado',
      sharePositionOrigin:
          box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    ));
  }

  Future<void> _shareByWhatsApp(RecetarioCertificadoResumen certificado) async {
    final url = await _certificadoUrl(certificado);
    final text = Uri.encodeComponent(_shareText(certificado, url));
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

  Future<void> _shareByEmail(RecetarioCertificadoResumen certificado) async {
    final url = await _certificadoUrl(certificado);
    final subject = Uri.encodeComponent('Certificado DocYa');
    final body = Uri.encodeComponent(_shareText(certificado, url));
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
      builder: (context, isDark, _) => _buildScaffold(context, isDark),
    );
  }

  Widget _buildScaffold(BuildContext context, bool isDark) {
    final kBg = DocYaColors(isDark).bg;
    final kSurface = DocYaColors(isDark).surface;
    final kTeal = DocYaColors(isDark).teal;
    final kGreen = DocYaColors(isDark).green;
    final kText = DocYaColors(isDark).textMain;
    final visibleCertificados = _visibleCertificados;
    final totalReposo =
        _certificados.where((c) => (c.reposoDias ?? 0) > 0).length;

    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: kText,
        title: Text('Historial de certificados',
            style: GoogleFonts.manrope(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: kTeal,
          backgroundColor: kSurface,
          onRefresh: _load,
          child: ListView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 32),
            children: [
              _SectionHeader(
                icon: PhosphorIconsRegular.fileText,
                iconColor: kGreen,
                eyebrow: 'Certificados',
                title: 'Historial de certificados',
                subtitle: 'Certificados emitidos y listos para compartir',
              ),
              const SizedBox(height: 16),
              if (!_loading)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _StatBadge(
                      icon: PhosphorIconsRegular.files,
                      label: '${_certificados.length} certificados',
                      color: kTeal,
                    ),
                    _StatBadge(
                      icon: PhosphorIconsRegular.bed,
                      label: '$totalReposo con reposo',
                      color: kGreen,
                    ),
                  ],
                ),
              const SizedBox(height: 16),
              if (_loading)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 72),
                  child: Center(child: CircularProgressIndicator(color: kTeal)),
                )
              else if (_certificados.isEmpty)
                const _EmptyState(
                  icon: PhosphorIconsRegular.fileText,
                  title: 'Sin certificados emitidos',
                  subtitle:
                      'Cuando generes certificados desde la app, aparecerán acá para revisarlos.',
                )
              else
                ...visibleCertificados.map(
                  (certificado) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _CertificadoCard(
                      certificado: certificado,
                      onOpen: () => _openCertificate(certificado),
                      onWhatsApp: () => _shareByWhatsApp(certificado),
                      onEmail: () => _shareByEmail(certificado),
                      onShare: (ctx) => _shareCertificate(ctx, certificado),
                    ),
                  ),
                ),
              if (!_loading && _certificados.length > _pageSize)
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

class _CertificadoCard extends StatelessWidget {
  final RecetarioCertificadoResumen certificado;
  final VoidCallback onOpen;
  final VoidCallback onWhatsApp;
  final VoidCallback onEmail;
  final void Function(BuildContext) onShare;

  const _CertificadoCard({
    required this.certificado,
    required this.onOpen,
    required this.onWhatsApp,
    required this.onEmail,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    final kSurface = t.surface;
    final kMuted = t.textMuted;
    final kText = t.textMain;
    final kTeal = t.teal;
    final kGreen = t.green;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kSurface,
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
                  color: kGreen.withOpacity(0.13),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: kGreen.withOpacity(0.22)),
                ),
                child: Icon(
                  PhosphorIconsRegular.fileText,
                  color: kGreen,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CERTIFICADO #${certificado.id}',
                      style: GoogleFonts.manrope(
                        color: kMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      certificado.paciente,
                      style: GoogleFonts.manrope(
                        color: kText,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      certificado.documento,
                      style: GoogleFonts.manrope(color: kMuted, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: _StatusPill(
              label: certificado.tipoLabel.toUpperCase(),
              color: kGreen,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, color: kMuted.withOpacity(0.15)),
          ),
          Text(
            certificado.diagnostico ?? 'Sin diagnóstico',
            style: GoogleFonts.manrope(
              color: kText,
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
              if ((certificado.fecha ?? '').isNotEmpty)
                _InlineMeta(
                  icon: PhosphorIconsRegular.calendarBlank,
                  label: certificado.fecha!,
                ),
              if ((certificado.reposoDias ?? 0) > 0)
                _InlineMeta(
                  icon: PhosphorIconsRegular.bed,
                  label: '${certificado.reposoDias} día(s) de reposo',
                ),
            ],
          ),
          const SizedBox(height: 16),
          _OutlineBtn(
            icon: PhosphorIconsRegular.arrowSquareOut,
            label: 'Abrir certificado',
            color: kTeal,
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
                  color: kMuted,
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
    final kSurface = t.surface;
    final kMuted = t.textMuted;
    final kText = t.textMain;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kSurface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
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
                    color: kMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  title,
                  style: GoogleFonts.manrope(
                    color: kText,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: GoogleFonts.manrope(color: kMuted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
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
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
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
        ],
      ),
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

class _StatusPill extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusPill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: double.infinity),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.13),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(0.28)),
      ),
      child: Text(
        label,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.manrope(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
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
    final kMuted = t.textMuted;
    final kText = t.textMain;
    return Container(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Icon(icon, size: 48, color: kMuted.withOpacity(0.5)),
          const SizedBox(height: 16),
          Text(
            title,
            style: GoogleFonts.manrope(
              color: kText,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: GoogleFonts.manrope(
              color: kMuted,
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
