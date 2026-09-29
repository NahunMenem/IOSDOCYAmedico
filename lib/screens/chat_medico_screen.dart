import 'dart:convert';
import 'dart:ui';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:vibration/vibration.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class ChatMedicoScreen extends StatefulWidget {
  final int consultaId;
  final int medicoId;
  final String nombreMedico;

  const ChatMedicoScreen({
    super.key,
    required this.consultaId,
    required this.medicoId,
    required this.nombreMedico,
  });

  @override
  State<ChatMedicoScreen> createState() => _ChatMedicoScreenState();
}

class _ChatMedicoScreenState extends State<ChatMedicoScreen> {
  static const Color _bgBase = Color(0xFF08161D);
  static const Color _bgSurface = Color(0xFF102730);
  static const Color _accent = Color(0xFF25D7C8);
  static const Color _accentSoft = Color(0xFF14B8A6);
  static const Color _secondary = Color(0xFF7DD3FC);
  static const Color _textMain = Color(0xFFD9ECF2);
  static const Color _textMuted = Color(0xFF90AAB3);
  static const Color _glassBorder = Color(0xFF30515B);

  final TextEditingController _controller = TextEditingController();
  final AudioPlayer _audioPlayer = AudioPlayer();
  final ScrollController _scrollController = ScrollController();
  final List<Map<String, dynamic>> _messages = [];

  WebSocketChannel? _channel;
  bool _showNewMsgIndicator = false;
  bool _isDisposed = false;

  @override
  void initState() {
    super.initState();
    _initAudioPlayer();
    _connectWebSocket();
    _loadHistory();
  }

  void _initAudioPlayer() {
    _audioPlayer.setPlayerMode(PlayerMode.mediaPlayer);
    _audioPlayer.setReleaseMode(ReleaseMode.stop);
  }

  Future<void> _playSound() async {
    try {
      await _audioPlayer.stop();
      await Future.delayed(const Duration(milliseconds: 40));
      await _audioPlayer.play(
        AssetSource('sounds/alert.mp3'),
        volume: 1.0,
      );
    } catch (e) {
      debugPrint('Error sonido chat pro: $e');
    }
  }

  Future<void> _vibrate() async {
    try {
      if (await Vibration.hasVibrator()) {
        await Vibration.vibrate(duration: 180, amplitude: 180);
      }
    } catch (_) {}
  }

  void _mostrarNotificacionVisual() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: _accentSoft.withOpacity(0.95),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        content: Text(
          'Nuevo mensaje del paciente',
          style: GoogleFonts.manrope(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _connectWebSocket() {
    if (_isDisposed) return;

    final url =
        'wss://docya-railway-production.up.railway.app/ws/chat/${widget.consultaId}/profesional/${widget.medicoId}';

    _channel = WebSocketChannel.connect(Uri.parse(url));

    _channel!.stream.listen(
      (event) {
        try {
          final data = jsonDecode(event);
          if (data is! Map<String, dynamic>) return;

          setState(() => _messages.add(data));

          if (data['remitente_tipo'] == 'paciente') {
            _vibrate();
            _playSound();
            _mostrarNotificacionVisual();
          }

          if (_scrollController.hasClients &&
              _scrollController.offset >=
                  _scrollController.position.maxScrollExtent - 100) {
            Future.delayed(const Duration(milliseconds: 250), () {
              if (_scrollController.hasClients) {
                _scrollController.animateTo(
                  _scrollController.position.maxScrollExtent,
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.easeOut,
                );
              }
            });
          } else {
            setState(() => _showNewMsgIndicator = true);
          }
        } catch (e) {
          debugPrint('Error WS chat pro: $e');
        }
      },
      onDone: () {
        if (_isDisposed) return;
        Future.delayed(const Duration(seconds: 2), () {
          if (!_isDisposed) _connectWebSocket();
        });
      },
      onError: (err) {
        debugPrint('Error WS chat pro: $err');
      },
    );
  }

  Future<void> _loadHistory() async {
    final response = await http.get(
      Uri.parse(
        'https://docya-railway-production.up.railway.app/consultas/${widget.consultaId}/chat',
      ),
    );

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body);
      final List history = (decoded is List) ? decoded : [];
      setState(() {
        _messages.addAll(history.cast<Map<String, dynamic>>());
      });

      Future.delayed(const Duration(milliseconds: 200), () {
        if (_scrollController.hasClients) {
          _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
        }
      });
    }
  }

  void _sendMessage() {
    if (_controller.text.trim().isEmpty || _channel == null) return;

    _channel!.sink.add(jsonEncode({'mensaje': _controller.text.trim()}));
    _controller.clear();
    _vibrate();
    _playSound();
  }

  bool _isMine(Map<String, dynamic> msg) {
    return msg['remitente_tipo'] == 'profesional' &&
        msg['remitente_id'].toString() == widget.medicoId.toString();
  }

  String _horaLabel(dynamic raw) {
    final value = raw?.toString().trim() ?? '';
    if (value.isEmpty) return 'Ahora';
    final match = RegExp(r'(\d{2}:\d{2})').allMatches(value);
    return match.isNotEmpty ? match.last.group(0)! : value;
  }

  Widget _glass({
    required Widget child,
    EdgeInsetsGeometry padding = EdgeInsets.zero,
    BorderRadius radius = const BorderRadius.all(Radius.circular(28)),
    Color? color,
    Border? border,
  }) {
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: color ?? Colors.white.withOpacity(0.08),
            borderRadius: radius,
            border: border ?? Border.all(color: _glassBorder.withOpacity(0.55)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.18),
                blurRadius: 28,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return _glass(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => Navigator.of(context).maybePop(),
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.08),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white.withOpacity(0.08)),
                  ),
                  child: Icon(
                    PhosphorIconsRegular.arrowLeft,
                    color: _textMain,
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Chat de consulta',
                      style: GoogleFonts.manrope(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Seguimiento directo con el paciente durante la visita.',
                      style: GoogleFonts.manrope(
                        color: _textMuted,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: _secondary.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: _secondary.withOpacity(0.30)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: _secondary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Paciente conectado',
                      style: GoogleFonts.manrope(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Colors.white.withOpacity(0.08)),
                  ),
                  child: Text(
                    'Consulta #${widget.consultaId}',
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.manrope(
                      color: _textMain,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight - 16),
          child: Center(
            child: _glass(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
              color: Colors.white.withOpacity(0.06),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _secondary.withOpacity(0.16),
                      border: Border.all(color: _secondary.withOpacity(0.24)),
                    ),
                    child: Icon(
                      PhosphorIconsFill.chatTeardropDots,
                      color: _secondary,
                      size: 28,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Todavía no hay mensajes',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.manrope(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Usá este canal para coordinar llegada, indicaciones o aclaraciones rápidas con el paciente.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.manrope(
                      color: _textMuted,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBubble(Map<String, dynamic> msg) {
    final isMine = _isMine(msg);
    final radius = BorderRadius.only(
      topLeft: const Radius.circular(22),
      topRight: const Radius.circular(22),
      bottomLeft: Radius.circular(isMine ? 22 : 8),
      bottomRight: Radius.circular(isMine ? 8 : 22),
    );

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.80,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment:
                isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Text(
                isMine ? 'Vos' : 'Paciente',
                style: GoogleFonts.manrope(
                  color: isMine ? _accent : _textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              _glass(
                radius: radius,
                color: isMine
                    ? _accent.withOpacity(0.94)
                    : Colors.white.withOpacity(0.08),
                border: Border.all(
                  color: isMine
                      ? Colors.white.withOpacity(0.10)
                      : _glassBorder.withOpacity(0.50),
                ),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      msg['mensaje']?.toString() ?? '',
                      style: GoogleFonts.manrope(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          PhosphorIconsRegular.clock,
                          color: isMine
                              ? const Color(0xFF04343A).withOpacity(0.78)
                              : _textMuted.withOpacity(0.92),
                          size: 12,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _horaLabel(msg['creado_en']),
                          style: GoogleFonts.manrope(
                            color: isMine
                                ? const Color(0xFF04343A).withOpacity(0.82)
                                : _textMuted.withOpacity(0.92),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildComposer() {
    return _glass(
      radius: BorderRadius.circular(30),
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _secondary.withOpacity(0.15),
            ),
            child: Icon(
              PhosphorIconsRegular.stethoscope,
              color: _secondary,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _controller,
              style: GoogleFonts.manrope(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Escribí una actualización para el paciente...',
                hintStyle: GoogleFonts.manrope(
                  color: _textMuted.withOpacity(0.75),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
                border: InputBorder.none,
              ),
              onSubmitted: (_) => _sendMessage(),
            ),
          ),
          GestureDetector(
            onTap: _sendMessage,
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [_accent, _accentSoft],
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: _accent.withOpacity(0.30),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Icon(
                PhosphorIconsFill.paperPlaneTilt,
                color: _bgBase,
                size: 22,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    _channel?.sink.close();
    _controller.dispose();
    _audioPlayer.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      backgroundColor: _bgBase,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [_bgBase, _bgSurface],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -100,
              right: -40,
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [_secondary.withOpacity(0.18), Colors.transparent],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 240,
              left: -60,
              child: Container(
                width: 210,
                height: 210,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [_accent.withOpacity(0.14), Colors.transparent],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  if (!keyboardOpen)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                      child: _buildHeader(),
                    ),
                  Expanded(
                    child: Stack(
                      children: [
                        if (_messages.isEmpty)
                          _buildEmptyState()
                        else
                          ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 120),
                            itemCount: _messages.length,
                            itemBuilder: (_, index) =>
                                _buildBubble(_messages[index]),
                          ),
                        if (_showNewMsgIndicator)
                          Positioned(
                            right: 20,
                            bottom: 22,
                            child: GestureDetector(
                              onTap: () {
                                _scrollController.animateTo(
                                  _scrollController.position.maxScrollExtent,
                                  duration: const Duration(milliseconds: 400),
                                  curve: Curves.easeOut,
                                );
                                setState(() => _showNewMsgIndicator = false);
                              },
                              child: _glass(
                                radius: BorderRadius.circular(999),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                color: _secondary.withOpacity(0.18),
                                border: Border.all(
                                  color: _secondary.withOpacity(0.28),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      PhosphorIconsFill.arrowDown,
                                      color: _secondary,
                                      size: 16,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Nuevo mensaje',
                                      style: GoogleFonts.manrope(
                                        color: Colors.white,
                                        fontSize: 12,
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
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: _buildComposer(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
