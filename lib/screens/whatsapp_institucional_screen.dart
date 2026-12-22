import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../globals.dart';

Uri _chatUrl(int consultaId) =>
    Uri.parse('$API_URL/teleconsultas/$consultaId/whatsapp-institucional');

Future<Map<String, String>> _headers() async {
  final prefs = await SharedPreferences.getInstance();
  final token = prefs.getString('auth_token_medico') ?? '';
  return {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'};
}

Future<bool> whatsappInstitucionalDisponible(
  int consultaId, {
  bool soloActiva = false,
}) async {
  try {
    final response = await http.get(_chatUrl(consultaId), headers: await _headers())
        .timeout(const Duration(seconds: 5));
    if (response.statusCode != 200) return false;
    return !soloActiva || (jsonDecode(response.body) as Map)['followup'] != true;
  } catch (_) {
    return false;
  }
}

String _requestId() {
  final random = Random.secure();
  final bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-'
      '${hex.substring(16, 20)}-${hex.substring(20)}';
}

class WhatsappInstitucionalScreen extends StatefulWidget {
  const WhatsappInstitucionalScreen({super.key, required this.consultaId});

  final int consultaId;

  @override
  State<WhatsappInstitucionalScreen> createState() =>
      _WhatsappInstitucionalScreenState();
}

class _WhatsappInstitucionalScreenState extends State<WhatsappInstitucionalScreen> {
  final _composer = TextEditingController();
  Timer? _timer;
  bool _loading = true;
  bool _refreshing = false;
  bool _available = false;
  bool _sending = false;
  bool _canInvite = false;
  bool _hasReply = false;
  bool _followup = false;
  String? _feedback;
  String? _pendingId;
  String? _pendingBody;
  List<Map<String, dynamic>> _messages = [];
  String? _attachment;
  int _page = 0;
  Future<({Uint8List bytes, int pages})>? _preview;

  static const _background = Color(0xFF081B24);
  static const _surface = Color(0xFF112C36);
  static const _accent = Color(0xFF33D4C3);

  void _openAttachment(String id, int page) {
    setState(() {
      _attachment = id;
      _page = page;
      _preview = _loadAttachment(id, page);
    });
  }

  Future<({Uint8List bytes, int pages})> _loadAttachment(String id, int page) async {
    final url = _chatUrl(widget.consultaId).replace(
      path: '${_chatUrl(widget.consultaId).path}/adjuntos/$id',
      queryParameters: {'page': '$page'},
    );
    final response = await http.get(url, headers: await _headers())
        .timeout(const Duration(seconds: 24));
    if (response.statusCode != 200 ||
        response.headers['content-type']?.startsWith('image/png') != true) {
      throw StateError('attachment unavailable');
    }
    return (bytes: response.bodyBytes,
      pages: int.tryParse(response.headers['x-page-count'] ?? '') ?? 1);
  }

  @override
  void initState() {
    super.initState();
    _reload();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) => _reload());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _composer.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final response = await http.get(_chatUrl(widget.consultaId),
        headers: await _headers()).timeout(const Duration(seconds: 7));
      if (!mounted) return;
      if (response.statusCode != 200) {
        setState(() {
          _loading = false;
          _available = false;
          _messages = [];
          _attachment = null;
          _preview = null;
        });
        return;
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      setState(() {
        _loading = false;
        _available = true;
        _messages = (data['messages'] as List).cast<Map<String, dynamic>>();
        _canInvite = data['can_invite'] == true;
        _hasReply = data['has_reply'] == true;
        _followup = data['followup'] == true;
        if (_followup) {
          _attachment = null;
          _preview = null;
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _available = false;
          _messages = [];
          _attachment = null;
          _preview = null;
        });
      }
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _send({bool invite = false}) async {
    if (_sending || !_available) return;
    final text = invite ? '' : _composer.text.trim();
    if (!invite && text.isEmpty) return;
    final attempt = invite ? 'invite' : text;
    if (_pendingBody != attempt) {
      _pendingBody = attempt;
      _pendingId = _requestId();
    }
    setState(() { _sending = true; _feedback = null; });
    try {
      final response = await http.post(
        _chatUrl(widget.consultaId),
        headers: await _headers(),
        body: jsonEncode({'request_id': _pendingId, 'body': text, 'invite': invite}),
      ).timeout(const Duration(seconds: 15));
      if (!mounted) return;
      final result = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) {
        setState(() => _feedback = result['detail'] is String
          ? result['detail'] as String : 'No se pudo procesar el mensaje.');
        return;
      }
      final state = result['state'];
      if (state == 'sent' || state == 'duplicate') {
        if (!invite) _composer.clear();
        _pendingId = null;
        _pendingBody = null;
      } else {
        setState(() => _feedback = state == 'failed'
            ? 'WhatsApp rechazó el envío.'
            : 'El envío quedó sin confirmar. No lo reenvíes.');
      }
      await _reload();
    } catch (_) {
      if (mounted) setState(() => _feedback = 'No pudimos confirmar el envío. Revisá el historial antes de volver a escribir.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _message(Map<String, dynamic> message) {
    const statuses = {
      'sent': 'Enviado',
      'sending': 'Procesando',
      'failed': 'Fallido',
      'uncertain': 'Sin confirmar',
    };
    final outgoing = message['direction'] == 'outbound';
    final status = statuses[message['state']];
    return Align(
      alignment: outgoing ? Alignment.centerRight : Alignment.centerLeft,
      child: Card(
        color: outgoing ? const Color(0xFF124D4D) : _surface,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (message['attachment_id'] case final String id)
                TextButton.icon(
                  onPressed: () => _openAttachment(id, 0),
                  style: TextButton.styleFrom(foregroundColor: _accent),
                  icon: Icon(message['attachment_mime'] == 'application/pdf'
                      ? Icons.picture_as_pdf_outlined : Icons.image_outlined),
                  label: Text(message['attachment_mime'] == 'application/pdf' ? 'Ver PDF' : 'Ver foto'),
                )
              else
                Text(message['body'] as String, style: const TextStyle(color: Colors.white)),
              if (status != null) Text(status, style: const TextStyle(color: Color(0xFF9CC6CA), fontSize: 11)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _attachmentPreview() {
    return Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() {
              _attachment = null;
              _preview = null;
            }),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Volver al chat'),
            style: TextButton.styleFrom(foregroundColor: _accent),
          ),
        ),
        Expanded(
          child: FutureBuilder<({Uint8List bytes, int pages})>(
            future: _preview,
            builder: (_, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              final data = snapshot.data;
              if (data == null) {
                return const Center(child: Text('El adjunto no está disponible.',
                  style: TextStyle(color: Colors.white)));
              }
              return Column(
                children: [
                  Expanded(child: InteractiveViewer(
                    child: Center(child: Image.memory(data.bytes, fit: BoxFit.contain)),
                  )),
                  if (data.pages > 1)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          tooltip: 'Página anterior',
                          color: _accent,
                          onPressed: _page > 0 ? () => _openAttachment(_attachment!, _page - 1) : null,
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Text('${_page + 1} / ${data.pages}', style: const TextStyle(color: Colors.white)),
                        IconButton(
                          tooltip: 'Página siguiente',
                          color: _accent,
                          onPressed: _page + 1 < data.pages ? () => _openAttachment(_attachment!, _page + 1) : null,
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        title: const Text('WhatsApp de DocYa'),
        backgroundColor: _surface,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: _loading
          ? const Center(child: CircularProgressIndicator())
          : !_available
            ? const Center(child: Padding(
                padding: EdgeInsets.all(20),
                child: Text('El chat institucional no está disponible para esta consulta.'),
              ))
            : _attachment != null
              ? _attachmentPreview()
              : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      _followup
                          ? 'Podés hacer un seguimiento por este chat hasta 24 horas después del cierre de la consulta.'
                          : 'Si hay problemas de conexión, podés continuar la consulta por este chat.',
                      style: const TextStyle(color: Color(0xFFB5D3D8)),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      reverse: true,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: _messages.reversed.map(_message).toList(),
                    ),
                  ),
                  if (_feedback != null)
                    Padding(padding: const EdgeInsets.all(12), child: Text(_feedback!)),
                  if (_canInvite)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: FilledButton(
                        onPressed: _sending ? null : () => _send(invite: true),
                        child: Text(
                          _followup
                              ? 'Enviar aviso de seguimiento'
                              : 'Enviar aviso para retomar la consulta',
                        ),
                      ),
                    )
                  else if (_hasReply)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Expanded(child: TextField(
                            controller: _composer,
                            enabled: !_sending,
                            maxLength: 1500,
                            maxLines: 3,
                            minLines: 1,
                            style: const TextStyle(color: Colors.white),
                            decoration: const InputDecoration(
                              hintText: 'Escribí tu mensaje',
                              hintStyle: TextStyle(color: Color(0xFF9CC6CA)),
                            ),
                          )),
                          IconButton(
                            tooltip: 'Enviar',
                            color: _accent,
                            onPressed: _sending ? null : _send,
                            icon: const Icon(Icons.send),
                          ),
                        ],
                      ),
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('El chat se habilita cuando el paciente responde al aviso.'),
                    ),
                ],
              ),
      ),
    );
  }
}
