import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:livekit_client/livekit_client.dart';

class LiveKitNativeRoom extends StatefulWidget {
  final String roomUrl;
  final String apiBaseUrl;
  final double controlsBottom;
  final Future<void> Function()? onRecover;
  final ValueChanged<Map<String, dynamic>>? onMediaState;

  const LiveKitNativeRoom({
    super.key,
    required this.roomUrl,
    required this.apiBaseUrl,
    this.controlsBottom = 24,
    this.onRecover,
    this.onMediaState,
  });

  static bool supports(String roomUrl) {
    final uri = Uri.tryParse(roomUrl);
    return uri != null &&
        uri.path.contains('/livekit-demo/room/') &&
        uri.fragment.contains('ticket=');
  }

  @override
  State<LiveKitNativeRoom> createState() => _LiveKitNativeRoomState();
}

class _LiveKitNativeRoomState extends State<LiveKitNativeRoom>
    with WidgetsBindingObserver {
  static const _primary = Color(0xFF25D7C8);
  static const _background = Color(0xFF06161D);

  bool _recovering = false;
  bool _poorQuality = false;
  bool _connectInFlight = false;
  Future<void>? _closing;
  Room? _room;
  EventsListener<RoomEvent>? _listener;
  bool _connecting = true;
  bool _connected = false;
  bool _reconnecting = false;
  bool _micEnabled = true;
  bool _cameraEnabled = true;
  bool _speakerEnabled = true;
  bool _audioOnlyDueToConnection = false;
  Timer? _poorConnectionTimer;
  CameraPosition _cameraPosition = CameraPosition.front;
  String? _patientName;
  int? _patientAge;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_connect());
  }

  @override
  void dispose() {
    _poorConnectionTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_closeRoom());
    super.dispose();
  }

  Future<void> _closeRoom() async {
    final previous = _closing;
    if (previous != null) await previous;
    final room = _room;
    final listener = _listener;
    _room = null;
    _listener = null;
    if (room == null) return;
    room.removeListener(_roomChanged);
    final closing = () async {
      try {
        await listener?.dispose();
      } catch (_) {}
      try {
        await room.disconnect();
      } catch (_) {}
      try {
        await room.dispose();
      } catch (_) {}
    }();
    _closing = closing;
    await closing;
    if (identical(_closing, closing)) _closing = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _connected) {
      unawaited(
        AudioManager.instance
            .setSpeakerOutputPreferred(_speakerEnabled)
            .catchError((Object error) {
          debugPrint(
              "LiveKit: no se pudo restaurar la salida de audio: $error");
        }),
      );
    }
  }

  String? _ticket() {
    final uri = Uri.tryParse(widget.roomUrl);
    if (uri == null || uri.fragment.isEmpty) return null;
    return Uri.splitQueryString(uri.fragment)['ticket'];
  }

  Future<void> _connect() async {
    if (_connectInFlight || !mounted) return;
    _connectInFlight = true;
    _poorConnectionTimer?.cancel();
    await _closeRoom();
    if (!mounted) {
      _connectInFlight = false;
      return;
    }
    if (mounted) {
      setState(() {
        _connecting = true;
        _connected = false;
        _reconnecting = false;
        _poorQuality = false;
        _error = null;
      });
    }

    final ticket = _ticket();
    if (ticket == null || ticket.isEmpty) {
      _connectInFlight = false;
      _fail('La invitación a la sala no es válida.');
      return;
    }

    try {
      final response = await http
          .post(
            Uri.parse(
              '${widget.apiBaseUrl.replaceAll(RegExp(r'/+$'), '')}'
              '/livekit-webview-poc/token',
            ),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'ticket': ticket}),
          )
          .timeout(const Duration(seconds: 20));
      if (!mounted) return;
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) {
        throw Exception(body['detail'] ?? 'No se pudo autorizar la llamada');
      }

      final room = Room(
        roomOptions: const RoomOptions(
          adaptiveStream: true,
          dynacast: true,
        ),
      );
      final listener = room.createListener()
        ..on<RoomConnectedEvent>((_) => _roomChanged())
        ..on<RoomReconnectingEvent>(
          (_) {
            _setConnection(connected: true, reconnecting: true);
            _scheduleAudioOnlyFallback();
          },
        )
        ..on<RoomReconnectedEvent>(
          (_) {
            _poorConnectionTimer?.cancel();
            _setConnection(connected: true, reconnecting: false);
          },
        )
        ..on<RoomDisconnectedEvent>(
          (_) => _fail(
              'La llamada se desconectó. Reintentá para volver a ingresar.'),
        )
        ..on<ParticipantConnectionQualityUpdatedEvent>((event) {
          if (event.participant != room.localParticipant) return;
          _poorQuality = event.connectionQuality == ConnectionQuality.poor ||
              event.connectionQuality == ConnectionQuality.lost;
          if (_poorQuality) {
            _scheduleAudioOnlyFallback();
          } else if (!_reconnecting) {
            _poorConnectionTimer?.cancel();
          }
        })
        ..on<ParticipantEvent>((_) => _roomChanged())
        ..on<TrackSubscribedEvent>((_) => _roomChanged())
        ..on<TrackUnsubscribedEvent>((_) => _roomChanged())
        ..on<LocalTrackPublishedEvent>((_) => _roomChanged())
        ..on<LocalTrackUnpublishedEvent>((_) => _roomChanged());

      room.addListener(_roomChanged);
      _room = room;
      _listener = listener;

      await room.connect(
        body['ws_url'] as String,
        body['token'] as String,
      );
      if (!mounted || !identical(_room, room)) return;
      await room.localParticipant!.setMicrophoneEnabled(true);
      if (!mounted || !identical(_room, room)) return;
      var cameraEnabled = true;
      try {
        await room.localParticipant!.setCameraEnabled(true);
      } catch (_) {
        cameraEnabled = false;
      }
      if (!mounted || !identical(_room, room)) return;
      await AudioManager.instance.setSpeakerOutputPreferred(_speakerEnabled);

      if (mounted) {
        setState(() {
          _connecting = false;
          _connected = true;
          _reconnecting = false;
          _micEnabled = true;
          _cameraEnabled = cameraEnabled;
          _audioOnlyDueToConnection = !cameraEnabled;
          _patientName = (body['patient_name'] as String?)?.trim();
          _patientAge = (body['patient_age'] as num?)?.toInt();
        });
        _emitMediaState();
      }
    } catch (error) {
      await _closeRoom();
      _fail(error.toString().replaceFirst('Exception: ', ''));
    } finally {
      _connectInFlight = false;
      if (!mounted) await _closeRoom();
    }
  }

  void _setConnection({
    required bool connected,
    bool reconnecting = false,
  }) {
    if (!mounted) return;
    setState(() {
      _connecting = false;
      _connected = connected;
      _reconnecting = reconnecting;
    });
    _emitMediaState();
  }

  void _scheduleAudioOnlyFallback() {
    _poorConnectionTimer?.cancel();
    _poorConnectionTimer = Timer(const Duration(seconds: 8), () async {
      if (!mounted || (!_reconnecting && !_poorQuality) || !_cameraEnabled)
        return;
      try {
        await _room?.localParticipant?.setCameraEnabled(false);
        if (!mounted) return;
        setState(() {
          _cameraEnabled = false;
          _audioOnlyDueToConnection = true;
        });
      } catch (_) {}
    });
  }

  void _emitMediaState() {
    if (!mounted) return;
    widget.onMediaState?.call({
      'connection_state': _error != null
          ? 'error'
          : _reconnecting
              ? 'reconnecting'
              : _connected
                  ? 'connected'
                  : _connecting
                      ? 'connecting'
                      : 'disconnected',
      'microphone_published': _room?.localParticipant?.audioTrackPublications
              .any((publication) =>
                  publication.track != null && !publication.muted) ??
          false,
      'remote_audio_subscribed': _room?.remoteParticipants.values.any(
              (participant) => participant.audioTrackPublications.any(
                  (publication) =>
                      publication.subscribed && !publication.muted)) ??
          false,
    });
  }

  void _roomChanged() {
    if (mounted) setState(() {});
    _emitMediaState();
  }

  Future<void> _recover() async {
    if (_recovering || widget.onRecover == null) return;
    setState(() => _recovering = true);
    try {
      await _closeRoom();
      await widget.onRecover!();
    } catch (_) {
      _fail('No se pudo recuperar la llamada. Reintentá o contactá a soporte.');
    } finally {
      if (mounted) setState(() => _recovering = false);
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _connecting = false;
      _connected = false;
      _reconnecting = false;
      _error = message;
    });
    _emitMediaState();
  }

  VideoTrack? get _remoteVideo {
    final participants = _room?.remoteParticipants.values;
    if (participants == null) return null;
    for (final participant in participants) {
      for (final publication in participant.videoTrackPublications) {
        final track = publication.track;
        if (track != null && !track.muted) return track;
      }
    }
    return null;
  }

  VideoTrack? get _localVideo {
    final participant = _room?.localParticipant;
    if (participant == null) return null;
    for (final publication in participant.videoTrackPublications) {
      final track = publication.track;
      if (track != null && !track.muted) return track;
    }
    return null;
  }

  Future<void> _toggleMic() async {
    final next = !_micEnabled;
    await _room?.localParticipant?.setMicrophoneEnabled(next);
    if (mounted) setState(() => _micEnabled = next);
  }

  Future<void> _toggleCamera() async {
    final next = !_cameraEnabled;
    await _room?.localParticipant?.setCameraEnabled(next);
    if (mounted) {
      setState(() {
        _cameraEnabled = next;
        if (next) _audioOnlyDueToConnection = false;
      });
    }
  }

  Future<void> _switchCamera() async {
    final track = _localVideo;
    if (track is! LocalVideoTrack) return;
    final next = _cameraPosition.switched();
    await track.setCameraPosition(next);
    if (mounted) setState(() => _cameraPosition = next);
  }

  Future<void> _toggleSpeaker() async {
    final next = !_speakerEnabled;
    await AudioManager.instance.setSpeakerOutputPreferred(next);
    if (mounted) setState(() => _speakerEnabled = next);
  }

  @override
  Widget build(BuildContext context) {
    final remote = _remoteVideo;
    final local = _localVideo;

    return ColoredBox(
      color: _background,
      child: Stack(
        children: [
          Positioned.fill(
            child: remote == null
                ? _waitingForOtherParticipant()
                : VideoTrackRenderer(
                    remote,
                    fit: VideoViewFit.cover,
                  ),
          ),
          if (local != null && _cameraEnabled)
            Positioned(
              top: 18,
              right: 16,
              width: 112,
              height: 156,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: _primary, width: 2),
                  ),
                  child: VideoTrackRenderer(
                    local,
                    fit: VideoViewFit.cover,
                  ),
                ),
              ),
            ),
          Positioned(
            top: 16,
            left: 16,
            child: _statusChip(),
          ),
          if (_patientName?.isNotEmpty == true)
            Positioned(
              top: 62,
              left: 16,
              right: 140,
              child: _patientCard(),
            ),
          if (_audioOnlyDueToConnection && _connected)
            Positioned(
              top: _patientName?.isNotEmpty == true ? 132 : 62,
              left: 16,
              right: 16,
              child: _audioOnlyBanner(),
            ),
          if (_error != null) Positioned.fill(child: _errorView()),
          if (_connected)
            Positioned(
              left: 12,
              right: 12,
              bottom: widget.controlsBottom,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _control(
                    icon: _micEnabled ? Icons.mic : Icons.mic_off,
                    label: _micEnabled ? 'Silenciar' : 'Activar',
                    onTap: _toggleMic,
                  ),
                  _control(
                    icon: _cameraEnabled ? Icons.videocam : Icons.videocam_off,
                    label: 'Cámara',
                    onTap: _toggleCamera,
                  ),
                  _control(
                    icon: Icons.cameraswitch,
                    label: 'Cambiar',
                    onTap: _cameraEnabled ? _switchCamera : null,
                  ),
                  _control(
                    icon: _speakerEnabled ? Icons.volume_up : Icons.hearing,
                    label: 'Audio',
                    onTap: _toggleSpeaker,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _waitingForOtherParticipant() {
    return Center(
      child: _connecting
          ? const CircularProgressIndicator(color: _primary)
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.person_search, color: _primary, size: 48),
                const SizedBox(height: 12),
                Text(
                  _reconnecting
                      ? 'Reconectando…'
                      : 'Esperando al otro participante…',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
    );
  }

  Widget _statusChip() {
    final text = _error != null
        ? 'Error'
        : _reconnecting
            ? 'Reconectando'
            : _connected
                ? 'Conectado'
                : 'Conectando';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _audioOnlyBanner() {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF102730).withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _primary.withValues(alpha: 0.45)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            const Icon(Icons.network_check, color: _primary, size: 20),
            const SizedBox(width: 9),
            const Expanded(
              child: Text(
                'Continuamos solo con voz. Podés volver a probar la cámara cuando esté disponible.',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(
              onPressed: _toggleCamera,
              child: const Text('Probar video'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _patientCard() {
    final age = _patientAge;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _primary.withValues(alpha: 0.45)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'PACIENTE',
              style: TextStyle(
                color: _primary,
                fontSize: 9,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
              ),
            ),
            Text(
              _patientName!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              age == null ? 'Edad no informada' : '$age años',
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorView() {
    return ColoredBox(
      color: _background.withValues(alpha: 0.94),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline,
                  color: Colors.redAccent, size: 48),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, height: 1.4),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _connect,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
              if (widget.onRecover != null)
                TextButton(
                  onPressed: _recovering ? null : _recover,
                  child:
                      Text(_recovering ? 'Recuperando…' : 'Recuperar llamada'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _control({
    required IconData icon,
    required String label,
    required Future<void> Function()? onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Material(
        color: Colors.black.withValues(alpha: 0.68),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap == null
              ? null
              : () async {
                  try {
                    await onTap();
                  } catch (_) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text(
                          'No se pudo cambiar el dispositivo. Revisá los permisos e intentá nuevamente.'),
                    ));
                  }
                },
          child: SizedBox(
            width: 64,
            height: 64,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: Colors.white, size: 23),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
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
