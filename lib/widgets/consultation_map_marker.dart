import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

Future<BitmapDescriptor> buildConsultationMapMarker({
  required String label,
  String? photoUrl,
  bool doctor = false,
  bool teleconsulta = false,
}) async {
  ui.Image? avatar;
  final uri = Uri.tryParse(photoUrl?.trim() ?? '');
  if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http')) {
    try {
      final response = await http.get(uri).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final codec = await ui.instantiateImageCodec(
          response.bodyBytes,
          targetWidth: 144,
        );
        avatar = (await codec.getNextFrame()).image;
        codec.dispose();
      }
    } catch (_) {
      // A missing photo never prevents the consultation from appearing.
    }
  }

  const size = Size(240, 288);
  const center = Offset(120, 110);
  const teal = Color(0xFF25D7C8);
  final accent = teleconsulta ? const Color(0xFF4B9EFF) : teal;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawCircle(
      center, 96, Paint()..color = accent.withValues(alpha: 0.10));
  canvas.drawCircle(
      center, 80, Paint()..color = accent.withValues(alpha: 0.16));
  canvas.drawCircle(center, 67, Paint()..color = accent);
  canvas.drawCircle(center, 60, Paint()..color = const Color(0xFF07333B));
  if (avatar != null) {
    canvas.save();
    canvas
        .clipPath(Path()..addOval(Rect.fromCircle(center: center, radius: 57)));
    paintImage(
      canvas: canvas,
      rect: Rect.fromCircle(center: center, radius: 57),
      image: avatar,
      fit: BoxFit.cover,
    );
    canvas.restore();
    avatar.dispose();
  } else {
    canvas.drawCircle(
        center.translate(0, -16), 17, Paint()..color = Colors.white);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: center.translate(0, 26), width: 61, height: 35),
        const Radius.circular(18),
      ),
      Paint()..color = Colors.white,
    );
  }
  canvas.drawCircle(
    center,
    60,
    Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5,
  );
  if (doctor) {
    const badge = Offset(171, 154);
    canvas.drawCircle(badge, 25, Paint()..color = Colors.white);
    canvas.drawCircle(badge, 21, Paint()..color = accent);
    canvas.drawRect(Rect.fromCenter(center: badge, width: 24, height: 7),
        Paint()..color = Colors.white);
    canvas.drawRect(Rect.fromCenter(center: badge, width: 7, height: 24),
        Paint()..color = Colors.white);
  }
  canvas.drawCircle(const Offset(120, 193), 8, Paint()..color = Colors.white);
  canvas.drawCircle(const Offset(120, 193), 5, Paint()..color = accent);
  canvas.drawRRect(
    RRect.fromRectAndRadius(
        const Rect.fromLTWH(30, 210, 180, 57), const Radius.circular(28)),
    Paint()
      ..color = doctor
          ? const Color(0xFF07333B)
          : (teleconsulta ? const Color(0xFF246DC0) : const Color(0xFF009EAA)),
  );
  final text = TextPainter(
    text: TextSpan(
        text: label,
        style: const TextStyle(
            color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700)),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout(maxWidth: 170);
  text.paint(canvas, Offset((size.width - text.width) / 2, 223));
  text.dispose();
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.toInt(), size.height.toInt());
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return BitmapDescriptor.bytes(data!.buffer.asUint8List(), imagePixelRatio: 3);
}
