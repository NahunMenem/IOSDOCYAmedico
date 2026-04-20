import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/recetario_service.dart';
import '../widgets/docya_snackbar.dart';
import '../widgets/pro_ui.dart';

class RecetarioHistorialScreen extends StatefulWidget {
  const RecetarioHistorialScreen({super.key});

  @override
  State<RecetarioHistorialScreen> createState() =>
      _RecetarioHistorialScreenState();
}

class _RecetarioHistorialScreenState extends State<RecetarioHistorialScreen> {
  bool _loading = true;
  List<RecetarioRecetaResumen> _recetas = [];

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
    final target = await _recipeUrl(receta);

    final ok = await launchUrl(
      Uri.parse(target),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && mounted) {
      DocYaSnackbar.show(
        context,
        title: 'Historial',
        message: 'No se pudo abrir la receta.',
        type: SnackType.error,
      );
    }
  }

  Future<String> _recipeUrl(RecetarioRecetaResumen receta) async {
    final direct = (receta.htmlUrl ?? receta.pdfUrl)?.trim();
    if ((direct ?? '').isNotEmpty) {
      return direct!;
    }
    return await RecetarioService.instance.recetaHtmlUrl(receta.id);
  }

  String _shareText(RecetarioRecetaResumen receta, String url) {
    final paciente =
        receta.paciente.trim().isEmpty ? 'Paciente' : receta.paciente;
    return 'Receta de $paciente\n$url';
  }

  Future<void> _shareRecipe(
    BuildContext buttonContext,
    RecetarioRecetaResumen receta,
  ) async {
    final box = buttonContext.findRenderObject() as RenderBox?;
    final url = await _recipeUrl(receta);
    await SharePlus.instance.share(
      ShareParams(
        text: _shareText(receta, url),
        subject: 'Receta DocYa',
        title: 'Compartir receta',
        sharePositionOrigin:
            box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }

  Future<void> _shareByWhatsApp(RecetarioRecetaResumen receta) async {
    final url = await _recipeUrl(receta);
    final text = Uri.encodeComponent(_shareText(receta, url));
    final uri = Uri.parse('https://wa.me/?text=$text');
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      DocYaSnackbar.show(
        context,
        title: 'WhatsApp',
        message: 'No se pudo abrir WhatsApp para compartir la receta.',
        type: SnackType.error,
      );
    }
  }

  Future<void> _shareByEmail(RecetarioRecetaResumen receta) async {
    final url = await _recipeUrl(receta);
    final subject = Uri.encodeComponent('Receta DocYa');
    final body = Uri.encodeComponent(_shareText(receta, url));
    final uri = Uri.parse('mailto:?subject=$subject&body=$body');
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      DocYaSnackbar.show(
        context,
        title: 'Correo',
        message: 'No se pudo abrir la app de correo.',
        type: SnackType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ProPalette.bgBase,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: ProPalette.textMain,
        title: Text(
          'Historial de recetas',
          style: GoogleFonts.manrope(fontWeight: FontWeight.w800),
        ),
      ),
      body: ProBackground(
        child: SafeArea(
          child: RefreshIndicator(
            color: ProPalette.primary,
            backgroundColor: ProPalette.bgSurface,
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                const ProHeroCard(
                  icon: PhosphorIconsRegular.clockCounterClockwise,
                  eyebrow: 'Recetario',
                  title: 'Historial de recetas',
                  subtitle:
                      'Consulta las recetas emitidas y revisa rapidamente su estado desde DocYa Pro.',
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _MetaBadge(
                      icon: PhosphorIconsRegular.files,
                      label: '${_recetas.length} recetas',
                    ),
                    _MetaBadge(
                      icon: PhosphorIconsRegular.checkCircle,
                      label:
                          '${_recetas.where((r) => r.estado == 'valida').length} validas',
                    ),
                    _MetaBadge(
                      icon: PhosphorIconsRegular.xCircle,
                      label:
                          '${_recetas.where((r) => r.estado != 'valida').length} anuladas',
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 72),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: ProPalette.primary,
                      ),
                    ),
                  )
                else if (_recetas.isEmpty)
                  const ProEmptyState(
                    icon: PhosphorIconsRegular.files,
                    title: 'Sin recetas emitidas',
                    subtitle:
                        'Cuando emitas recetas desde la app, apareceran aca con su estado.',
                  )
                else
                  ..._recetas.map(
                    (receta) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: ProGlassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  height: 42,
                                  width: 42,
                                  decoration: BoxDecoration(
                                    color: (receta.estado == 'valida'
                                            ? const Color(0xFF22C55E)
                                            : const Color(0xFFEF4444))
                                        .withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Icon(
                                    receta.estado == 'valida'
                                        ? PhosphorIconsRegular.checkCircle
                                        : PhosphorIconsRegular.xCircle,
                                    color: receta.estado == 'valida'
                                        ? const Color(0xFF22C55E)
                                        : const Color(0xFFEF4444),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        receta.cuir?.isNotEmpty == true
                                            ? 'CUIR ${receta.cuir}'
                                            : 'Receta #${receta.id}',
                                        style: GoogleFonts.manrope(
                                          color: ProPalette.textMuted,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.6,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        receta.paciente,
                                        style: GoogleFonts.manrope(
                                          color: ProPalette.textMain,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 16,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        receta.documento,
                                        style: GoogleFonts.manrope(
                                          color: ProPalette.textMuted,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  receta.estado.toUpperCase(),
                                  style: GoogleFonts.manrope(
                                    color: receta.estado == 'valida'
                                        ? const Color(0xFF22C55E)
                                        : const Color(0xFFEF4444),
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Text(
                              (receta.diagnostico ?? 'Sin diagnostico'),
                              style: GoogleFonts.manrope(
                                color: ProPalette.textMain,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _InfoPill(
                                  icon: PhosphorIconsRegular.calendarBlank,
                                  label: receta.fecha ?? 'Sin fecha disponible',
                                ),
                                _InfoPill(
                                  icon: PhosphorIconsRegular.identificationCard,
                                  label: receta.documento,
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  SizedBox(
                                    width: double.infinity,
                                    child: OutlinedButton.icon(
                                      onPressed: () => _openRecipe(receta),
                                      icon: const Icon(
                                        PhosphorIconsRegular.arrowSquareOut,
                                      ),
                                      label: const Text('Abrir receta'),
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          onPressed: () =>
                                              _shareByWhatsApp(receta),
                                          icon: const Icon(
                                            PhosphorIconsRegular.whatsappLogo,
                                          ),
                                          label: const Text('WhatsApp'),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          onPressed: () =>
                                              _shareByEmail(receta),
                                          icon: const Icon(
                                            PhosphorIconsRegular.envelopeSimple,
                                          ),
                                          label: const Text('Correo'),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Builder(
                                    builder: (buttonContext) {
                                      return SizedBox(
                                        width: double.infinity,
                                        child: FilledButton.icon(
                                          onPressed: () => _shareRecipe(
                                            buttonContext,
                                            receta,
                                          ),
                                          icon: const Icon(
                                            PhosphorIconsRegular.shareNetwork,
                                          ),
                                          label: const Text('Compartir'),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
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

class _MetaBadge extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MetaBadge({
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: ProPalette.primary),
          const SizedBox(width: 8),
          Text(
            label,
            style: GoogleFonts.manrope(
              color: ProPalette.textMain,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoPill({
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: ProPalette.textMuted),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.manrope(
              color: ProPalette.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
