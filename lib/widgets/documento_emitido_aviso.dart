import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../globals.dart';

String estadoWhatsAppDocumento(String? estado) => switch (estado) {
      'pending' => 'WhatsApp pendiente',
      'sending' => 'Enviando por WhatsApp',
      'sent' => 'Enviado por WhatsApp',
      'delivered' => 'Entregado por WhatsApp',
      'failed' => 'Falló el aviso de WhatsApp',
      'uncertain' => 'Envío de WhatsApp sin confirmar',
      null => 'Sin aviso de WhatsApp registrado',
      _ => 'Estado de WhatsApp no disponible',
    };

Future<void> mostrarAvisoDocumentoEmitido(
  BuildContext context,
  String tipo,
  int id,
) async {
  Map<String, dynamic>? datos;
  try {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token_medico');
    if (token != null && token.isNotEmpty) {
      final response = await http.get(
        Uri.parse('$API_URL/clinical-records/documentos/$tipo/$id/estado-whatsapp'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 3));
      if (response.statusCode == 200) {
        datos = jsonDecode(response.body) as Map<String, dynamic>;
      }
    }
  } catch (_) {}
  if (!context.mounted) return;

  final estado = datos == null
      ? 'Estado de WhatsApp no disponible'
      : estadoWhatsAppDocumento(datos['estado'] as String?);
  final mensajes = [
    if (datos?['en_mis_documentos'] == true)
      'El paciente puede verlo en Mis documentos de DocYa.',
    estado,
  ];
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Documento emitido'),
      content: Text(mensajes.join('\n\n')),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Continuar'),
        ),
      ],
    ),
  );
}
