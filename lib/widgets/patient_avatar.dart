import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import 'pro_ui.dart';

/// Avatar clínico consistente para pacientes. Nunca inventa imágenes: sólo usa
/// la URL persistida en el perfil del paciente (por ejemplo la de Google).
class PatientAvatar extends StatelessWidget {
  final String? imageUrl;
  final String? name;
  final double size;

  const PatientAvatar({
    super.key,
    this.imageUrl,
    this.name,
    this.size = 44,
  });

  String? get _validImageUrl {
    final value = imageUrl?.trim();
    if (value == null || value.isEmpty) return null;
    final uri = Uri.tryParse(value);
    if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
      return null;
    }
    return value;
  }

  String get _initials {
    final words = (name ?? '')
        .trim()
        .split(RegExp(r'\\s+'))
        .where((word) => word.isNotEmpty)
        .toList();
    if (words.isEmpty) return '';
    if (words.length == 1) return words.first.characters.first.toUpperCase();
    return '${words.first.characters.first}${words.last.characters.first}'
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final url = _validImageUrl;
    final radius = size / 2;
    final fallback = _AvatarFallback(initials: _initials, size: size);

    if (url == null) return fallback;

    return ClipOval(
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ProPalette.primary.withValues(alpha: 0.12),
            ),
            child: SizedBox(
              width: radius * .55,
              height: radius * .55,
              child: const CircularProgressIndicator(
                strokeWidth: 2,
                color: ProPalette.primary,
              ),
            ),
          );
        },
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}

class _AvatarFallback extends StatelessWidget {
  final String initials;
  final double size;

  const _AvatarFallback({required this.initials, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: ProPalette.primary.withValues(alpha: 0.14),
        border: Border.all(color: ProPalette.primary.withValues(alpha: 0.3)),
      ),
      child: initials.isNotEmpty
          ? Text(
              initials,
              style: GoogleFonts.manrope(
                color: ProPalette.primary,
                fontSize: size * .34,
                fontWeight: FontWeight.w800,
              ),
            )
          : Icon(
              PhosphorIconsRegular.user,
              size: size * .48,
              color: ProPalette.primary,
            ),
    );
  }
}
