import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../models.dart';

class VoiceRoomController extends ChangeNotifier {
  io.Socket? _socket;
  RoomDetail? currentRoom;
  String? currentUserId;
  bool isConnecting = false;
  bool isConnected = false;
  bool isMicMuted = true;
  bool isSpeakerOn = true;
  bool isHandRaised = false;
  bool hasMicPermission = false;
  String? statusNotice;
  String? errorMessage;

  List<Map<String, dynamic>> _iceServers = const [
    {'urls': 'stun:stun.l.google.com:19302'},
    {'urls': 'stun:stun1.l.google.com:19302'},
  ];

  MediaStream? _localStream;
  final Map<String, RTCPeerConnection> _peers = {};
  final Map<String, List<RTCIceCandidate>> _pendingCandidates = {};
  final Map<String, MediaStream> _remoteStreams = {};

  final List<FloatingEmojiEvent> floatingEmojis = [];
  GiftBannerEvent? activeGiftBanner;
  Timer? _giftBannerTimer;
  Timer? _speakingTimer;
  final Random _rng = Random();

  bool get isInRoom => currentRoom != null;

  bool get isHost =>
      currentRoom != null && currentUserId != null && currentRoom!.host.id == currentUserId;

  RoomSeat? get mySeat {
    if (currentRoom == null || currentUserId == null) return null;
    for (final s in currentRoom!.seats) {
      if (s.user?.id == currentUserId) return s;
    }
    return null;
  }

  bool get isOnSeat => mySeat != null;
  int get activeAudioConnections => _peers.length;

  Future<void> joinRoom({
    required String serverUrl,
    required String token,
    required String userId,
    required String roomId,
  }) async {
    // If already in another room, cleanly leave first
    if (currentRoom != null && currentRoom!.id != roomId) {
      await leaveRoom();
    }
    if (currentRoom?.id == roomId && isConnected) {
      return;
    }

    currentUserId = userId;
    isConnecting = true;
    errorMessage = null;
    statusNotice = 'Connecting to Voice Adda...';
    notifyListeners();

    // Request speakerphone audio output cleanly on Android
    try {
      await Helper.setSpeakerphoneOn(true);
      isSpeakerOn = true;
    } catch (_) {}

    final socket = io.io(
      serverUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .setAuth({'token': token})
          .build(),
    );
    _socket = socket;

    socket.onConnect((_) {
      isConnected = true;
      statusNotice = 'Joining room...';
      notifyListeners();

      socket.emitWithAck('room:join', {'roomId': roomId}, ack: (dynamic res) async {
        if (res is Map && res['ok'] == true) {
          if (res['iceServers'] is List) {
            _iceServers = (res['iceServers'] as List)
                .map((e) => Map<String, dynamic>.from(e as Map))
                .toList();
          }
          currentRoom = RoomDetail.fromJson(Map<String, dynamic>.from(res['room'] as Map));
          _syncLocalStateFromRoom();
          isConnecting = false;
          statusNotice = null;
          notifyListeners();

          // If seated immediately (e.g. host on seat 0), capture mic audio
          if (isOnSeat) {
            await _ensureLocalAudioStream();
            _setLocalMicEnabled(!isMicMuted);
          }

          // Connect WebRTC peer mesh to existing participants
          final peers = (res['peers'] as List?) ?? [];
          for (final p in peers) {
            final targetSocketId = (p as Map)['socketId']?.toString();
            if (targetSocketId != null && targetSocketId.isNotEmpty) {
              await _createAndSendOffer(targetSocketId);
            }
          }
        } else {
          errorMessage = (res is Map ? res['error'] : 'Failed to join room')?.toString();
          isConnecting = false;
          statusNotice = null;
          notifyListeners();
        }
      });
    });

    socket.onConnectError((err) {
      errorMessage = 'Connection error: $err';
      isConnecting = false;
      isConnected = false;
      notifyListeners();
    });

    socket.onDisconnect((_) {
      isConnected = false;
      notifyListeners();
    });

    socket.on('room:state', (data) {
      if (data is Map) {
        currentRoom = RoomDetail.fromJson(Map<String, dynamic>.from(data));
        _syncLocalStateFromRoom();
        notifyListeners();
      }
    });

    socket.on('chat:message', (data) {
      if (data is Map && currentRoom != null) {
        final msg = RoomMessage.fromJson(Map<String, dynamic>.from(data));
        final exists = currentRoom!.messages.any((m) => m.id == msg.id);
        if (!exists) {
          final updated = [...currentRoom!.messages, msg];
          currentRoom = _copyRoomWithMessages(currentRoom!, updated);
          notifyListeners();
        }
      }
    });

    socket.on('room:reaction', (data) {
      if (data is Map) {
        final emoji = data['emoji']?.toString() ?? '❤️';
        final id = data['id']?.toString() ?? '${DateTime.now().microsecondsSinceEpoch}';
        final item = FloatingEmojiEvent(id: id, emoji: emoji, startX: 0.12 + _rng.nextDouble() * 0.72);
        floatingEmojis.add(item);
        notifyListeners();
        Timer(const Duration(milliseconds: 2400), () {
          floatingEmojis.removeWhere((e) => e.id == id);
          notifyListeners();
        });
      }
    });

    socket.on('gift:received', (data) {
      if (data is Map) {
        activeGiftBanner = GiftBannerEvent.fromJson(Map<String, dynamic>.from(data));
        notifyListeners();
        _giftBannerTimer?.cancel();
        _giftBannerTimer = Timer(const Duration(seconds: 4), () {
          activeGiftBanner = null;
          notifyListeners();
        });
      }
    });

    socket.on('mic:speaking', (data) {
      if (data is Map && currentRoom != null) {
        final seatIndex = data['seatIndex'] as int?;
        final isSpeaking = data['isSpeaking'] == true;
        if (seatIndex != null && seatIndex >= 0 && seatIndex < currentRoom!.seats.length) {
          final updatedSeats = [...currentRoom!.seats];
          updatedSeats[seatIndex] = updatedSeats[seatIndex].copyWith(isSpeaking: isSpeaking);
          currentRoom = _copyRoomWithSeats(currentRoom!, updatedSeats);
          notifyListeners();
        }
      }
    });

    socket.on('seat:approved', (_) async {
      isHandRaised = false;
      statusNotice = 'Host ne aapko stage par bula liya! 🎤';
      await _ensureLocalAudioStream();
      _setLocalMicEnabled(true);
      isMicMuted = false;
      notifyListeners();
      Timer(const Duration(seconds: 3), () {
        if (statusNotice != null && statusNotice!.contains('stage par')) {
          statusNotice = null;
          notifyListeners();
        }
      });
    });

    socket.on('seat:kicked', (_) async {
      statusNotice = 'Host ne aapko listener mode mein bhej diya';
      _stopLocalAudioStream();
      isMicMuted = true;
      notifyListeners();
      Timer(const Duration(seconds: 3), () {
        statusNotice = null;
        notifyListeners();
      });
    });

    socket.on('mic:forced', (data) {
      if (data is Map) {
        final muted = data['isMuted'] == true;
        isMicMuted = muted;
        _setLocalMicEnabled(!muted);
        if (muted) {
          statusNotice = 'Host ne aapka mic mute kar diya';
          Timer(const Duration(seconds: 3), () {
            statusNotice = null;
            notifyListeners();
          });
        }
        notifyListeners();
      }
    });

    socket.on('room:closed', (_) async {
      statusNotice = 'Host ne room band kar diya';
      await leaveRoom();
    });

    // ---- WebRTC Signaling Handlers ----
    socket.on('webrtc:peer-left', (data) async {
      if (data is Map) {
        final socketId = data['socketId']?.toString();
        if (socketId != null) await _closePeer(socketId);
      }
    });

    socket.on('webrtc:offer', (data) async {
      if (data is Map) {
        final fromSocketId = data['fromSocketId']?.toString();
        final sdpMap = data['sdp'] as Map?;
        if (fromSocketId == null || sdpMap == null) return;
        await _handleOffer(fromSocketId, Map<String, dynamic>.from(sdpMap));
      }
    });

    socket.on('webrtc:answer', (data) async {
      if (data is Map) {
        final fromSocketId = data['fromSocketId']?.toString();
        final sdpMap = data['sdp'] as Map?;
        if (fromSocketId == null || sdpMap == null) return;
        final pc = _peers[fromSocketId];
        if (pc != null) {
          try {
            await pc.setRemoteDescription(
              RTCSessionDescription(sdpMap['sdp']?.toString(), sdpMap['type']?.toString()),
            );
            await _flushCandidates(fromSocketId, pc);
          } catch (_) {}
        }
      }
    });

    socket.on('webrtc:ice-candidate', (data) async {
      if (data is Map) {
        final fromSocketId = data['fromSocketId']?.toString();
        final candMap = data['candidate'] as Map?;
        if (fromSocketId == null || candMap == null) return;
        final candidate = RTCIceCandidate(
          candMap['candidate']?.toString(),
          candMap['sdpMid']?.toString(),
          candMap['sdpMLineIndex'] is int ? candMap['sdpMLineIndex'] as int : null,
        );
        final pc = _peers[fromSocketId];
        if (pc != null && (await pc.getRemoteDescription()) != null) {
          try {
            await pc.addCandidate(candidate);
          } catch (_) {}
        } else {
          _pendingCandidates.putIfAbsent(fromSocketId, () => []).add(candidate);
        }
      }
    });

    socket.connect();
  }

  void _syncLocalStateFromRoom() {
    final seat = mySeat;
    if (seat != null) {
      isMicMuted = seat.isMuted;
      isHandRaised = false;
    } else {
      isMicMuted = true;
      isHandRaised = currentRoom?.raisedHands.any((h) => h.user.id == currentUserId) ?? false;
    }
  }

  Future<bool> _ensureLocalAudioStream() async {
    if (_localStream != null) return true;
    try {
      final status = await Permission.microphone.request();
      hasMicPermission = status.isGranted;
      if (!status.isGranted) {
        statusNotice = 'Microphone permission allow karein baat karne ke liye';
        notifyListeners();
        return false;
      }

      final stream = await navigator.mediaDevices.getUserMedia({
        'audio': {
          'echoCancellation': true,
          'noiseSuppression': true,
          'autoGainControl': true,
        },
        'video': false,
      });
      _localStream = stream;

      // Attach local audio track to existing peer connections and renegotiate
      for (final entry in _peers.entries) {
        final pc = entry.value;
        for (final track in stream.getAudioTracks()) {
          await pc.addTrack(track, stream);
        }
        try {
          final offer = await pc.createOffer({'offerToReceiveAudio': true, 'offerToReceiveVideo': false});
          await pc.setLocalDescription(offer);
          _socket?.emit('webrtc:offer', {
            'targetSocketId': entry.key,
            'roomId': currentRoom?.id,
            'sdp': {'type': offer.type, 'sdp': offer.sdp},
          });
        } catch (_) {}
      }

      _startSpeakingMonitor();
      return true;
    } catch (e) {
      statusNotice = 'Mic start nahi hua: $e';
      notifyListeners();
      return false;
    }
  }

  void _setLocalMicEnabled(bool enabled) {
    final tracks = _localStream?.getAudioTracks() ?? [];
    for (final t in tracks) {
      t.enabled = enabled;
    }
  }

  void _stopLocalAudioStream() {
    _speakingTimer?.cancel();
    _speakingTimer = null;
    if (_localStream != null) {
      for (final t in _localStream!.getTracks()) {
        t.stop();
      }
      _localStream!.dispose();
      _localStream = null;
    }
  }

  void _startSpeakingMonitor() {
    _speakingTimer?.cancel();
    bool lastSpeaking = false;
    _speakingTimer = Timer.periodic(const Duration(milliseconds: 700), (_) async {
      if (!isOnSeat || isMicMuted || _localStream == null || _peers.isEmpty) {
        if (lastSpeaking) {
          lastSpeaking = false;
          _socket?.emit('mic:speaking', {'roomId': currentRoom?.id, 'isSpeaking': false});
        }
        return;
      }
      // Check first peer connection outbound audio stats for voice energy
      try {
        final pc = _peers.values.first;
        final reports = await pc.getStats();
        bool speaking = false;
        for (final report in reports) {
          if (report.type == 'media-source' || report.type == 'inbound-rtp') {
            final level = report.values['audioLevel'];
            if (level is num && level > 0.04) {
              speaking = true;
              break;
            }
          }
        }
        if (speaking != lastSpeaking) {
          lastSpeaking = speaking;
          _socket?.emit('mic:speaking', {'roomId': currentRoom?.id, 'isSpeaking': speaking});
        }
      } catch (_) {}
    });
  }

  Future<RTCPeerConnection> _getOrCreatePeer(String targetSocketId) async {
    if (_peers.containsKey(targetSocketId)) return _peers[targetSocketId]!;

    final pc = await createPeerConnection({
      'iceServers': _iceServers,
      'sdpSemantics': 'unified-plan',
    });

    pc.onIceCandidate = (candidate) {
      if (candidate.candidate != null) {
        _socket?.emit('webrtc:ice-candidate', {
          'targetSocketId': targetSocketId,
          'roomId': currentRoom?.id,
          'candidate': {
            'candidate': candidate.candidate,
            'sdpMid': candidate.sdpMid,
            'sdpMLineIndex': candidate.sdpMLineIndex,
          },
        });
      }
    };

    pc.onTrack = (event) {
      if (event.streams.isNotEmpty) {
        _remoteStreams[targetSocketId] = event.streams.first;
        notifyListeners();
      }
    };

    pc.onConnectionState = (state) {
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateClosed ||
          state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
        _closePeer(targetSocketId);
      }
    };

    if (_localStream != null) {
      for (final track in _localStream!.getAudioTracks()) {
        await pc.addTrack(track, _localStream!);
      }
    }

    _peers[targetSocketId] = pc;
    notifyListeners();
    return pc;
  }

  Future<void> _createAndSendOffer(String targetSocketId) async {
    try {
      final pc = await _getOrCreatePeer(targetSocketId);
      final offer = await pc.createOffer({
        'offerToReceiveAudio': true,
        'offerToReceiveVideo': false,
      });
      await pc.setLocalDescription(offer);
      _socket?.emit('webrtc:offer', {
        'targetSocketId': targetSocketId,
        'roomId': currentRoom?.id,
        'sdp': {'type': offer.type, 'sdp': offer.sdp},
      });
    } catch (_) {}
  }

  Future<void> _handleOffer(String fromSocketId, Map<String, dynamic> sdp) async {
    try {
      final pc = await _getOrCreatePeer(fromSocketId);
      await pc.setRemoteDescription(
        RTCSessionDescription(sdp['sdp']?.toString(), sdp['type']?.toString()),
      );
      await _flushCandidates(fromSocketId, pc);
      final answer = await pc.createAnswer({
        'offerToReceiveAudio': true,
        'offerToReceiveVideo': false,
      });
      await pc.setLocalDescription(answer);
      _socket?.emit('webrtc:answer', {
        'targetSocketId': fromSocketId,
        'roomId': currentRoom?.id,
        'sdp': {'type': answer.type, 'sdp': answer.sdp},
      });
    } catch (_) {}
  }

  Future<void> _flushCandidates(String socketId, RTCPeerConnection pc) async {
    final queue = _pendingCandidates.remove(socketId);
    if (queue == null) return;
    for (final c in queue) {
      try {
        await pc.addCandidate(c);
      } catch (_) {}
    }
  }

  Future<void> _closePeer(String socketId) async {
    final pc = _peers.remove(socketId);
    _pendingCandidates.remove(socketId);
    final stream = _remoteStreams.remove(socketId);
    await stream?.dispose();
    await pc?.close();
    notifyListeners();
  }

  // ---- Room User Actions ----
  Future<void> toggleMic() async {
    if (!isOnSeat || currentRoom == null) return;
    if (isMicMuted) {
      final ok = await _ensureLocalAudioStream();
      if (!ok) return;
      isMicMuted = false;
      _setLocalMicEnabled(true);
    } else {
      isMicMuted = true;
      _setLocalMicEnabled(false);
    }
    _socket?.emit('mic:toggle', {'roomId': currentRoom!.id, 'isMuted': isMicMuted});
    notifyListeners();
  }

  Future<void> toggleSpeaker() async {
    isSpeakerOn = !isSpeakerOn;
    try {
      await Helper.setSpeakerphoneOn(isSpeakerOn);
    } catch (_) {}
    notifyListeners();
  }

  void toggleRaiseHand() {
    if (currentRoom == null) return;
    if (isHandRaised) {
      _socket?.emit('seat:withdraw', {'roomId': currentRoom!.id});
      isHandRaised = false;
    } else {
      _socket?.emit('seat:request', {'roomId': currentRoom!.id});
      isHandRaised = true;
    }
    notifyListeners();
  }

  void takeSeat(int seatIndex) {
    if (currentRoom == null) return;
    _socket?.emitWithAck('seat:take', {'roomId': currentRoom!.id, 'seatIndex': seatIndex}, ack: (res) async {
      if (res is Map && res['ok'] == true) {
        final ok = await _ensureLocalAudioStream();
        isMicMuted = !ok;
        _setLocalMicEnabled(ok);
        notifyListeners();
      } else if (res is Map && res['error'] != null) {
        statusNotice = res['error'].toString();
        notifyListeners();
      }
    });
  }

  void leaveSeat() {
    if (currentRoom == null) return;
    _socket?.emit('seat:leave', {'roomId': currentRoom!.id});
    _stopLocalAudioStream();
    isMicMuted = true;
    notifyListeners();
  }

  void approveHand(String userId) {
    if (currentRoom == null) return;
    _socket?.emit('seat:approve', {'roomId': currentRoom!.id, 'userId': userId});
  }

  void rejectHand(String userId) {
    if (currentRoom == null) return;
    _socket?.emit('seat:reject', {'roomId': currentRoom!.id, 'userId': userId});
  }

  void toggleSeatLock(int seatIndex) {
    if (currentRoom == null) return;
    _socket?.emit('seat:lock', {'roomId': currentRoom!.id, 'seatIndex': seatIndex});
  }

  void kickSeat(int seatIndex) {
    if (currentRoom == null) return;
    _socket?.emit('seat:kick', {'roomId': currentRoom!.id, 'seatIndex': seatIndex});
  }

  void forceMuteUser(String userId, bool muted) {
    if (currentRoom == null) return;
    _socket?.emit('mic:toggle', {'roomId': currentRoom!.id, 'userId': userId, 'isMuted': muted});
  }

  void sendMessage(String text) {
    final clean = text.trim();
    if (clean.isEmpty || currentRoom == null) return;
    _socket?.emit('chat:message', {'roomId': currentRoom!.id, 'body': clean});
  }

  void sendReaction(String emoji) {
    if (currentRoom == null) return;
    _socket?.emit('room:reaction', {'roomId': currentRoom!.id, 'emoji': emoji});
  }

  Future<void> leaveRoom() async {
    final roomId = currentRoom?.id;
    _giftBannerTimer?.cancel();
    _speakingTimer?.cancel();
    if (_socket != null && roomId != null) {
      _socket!.emit('room:leave', {'roomId': roomId});
    }
    for (final sid in _peers.keys.toList()) {
      await _closePeer(sid);
    }
    _stopLocalAudioStream();
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    currentRoom = null;
    isConnected = false;
    isConnecting = false;
    isMicMuted = true;
    isHandRaised = false;
    activeGiftBanner = null;
    floatingEmojis.clear();
    notifyListeners();
  }

  RoomDetail _copyRoomWithMessages(RoomDetail r, List<RoomMessage> messages) => RoomDetail(
        id: r.id,
        title: r.title,
        description: r.description,
        topic: r.topic,
        language: r.language,
        themeKey: r.themeKey,
        maxSeats: r.maxSeats,
        isLive: r.isLive,
        host: r.host,
        participantCount: r.participantCount,
        speakerCount: r.speakerCount,
        speakersPreview: r.speakersPreview,
        seats: r.seats,
        raisedHands: r.raisedHands,
        listeners: r.listeners,
        messages: messages,
      );

  RoomDetail _copyRoomWithSeats(RoomDetail r, List<RoomSeat> seats) => RoomDetail(
        id: r.id,
        title: r.title,
        description: r.description,
        topic: r.topic,
        language: r.language,
        themeKey: r.themeKey,
        maxSeats: r.maxSeats,
        isLive: r.isLive,
        host: r.host,
        participantCount: r.participantCount,
        speakerCount: r.speakerCount,
        speakersPreview: r.speakersPreview,
        seats: seats,
        raisedHands: r.raisedHands,
        listeners: r.listeners,
        messages: r.messages,
      );

  @override
  void dispose() {
    leaveRoom();
    super.dispose();
  }
}
