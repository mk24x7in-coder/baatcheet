import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models.dart';
import '../providers/app_state.dart';
import '../services/voice_room_controller.dart';
import '../theme.dart';
import '../widgets/common_widgets.dart';

class VoiceRoomScreen extends StatefulWidget {
  final String roomId;
  final RoomSummary? initialSummary;

  const VoiceRoomScreen({super.key, required this.roomId, this.initialSummary});

  @override
  State<VoiceRoomScreen> createState() => _VoiceRoomScreenState();
}

class _VoiceRoomScreenState extends State<VoiceRoomScreen> {
  final _chatCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final app = context.read<AppState>();
      final voice = context.read<VoiceRoomController>();
      if (app.token != null && app.currentUser != null) {
        voice.joinRoom(
          serverUrl: app.serverUrl,
          token: app.token!,
          userId: app.currentUser!.id,
          roomId: widget.roomId,
        );
      }
    });
  }

  @override
  void dispose() {
    _chatCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _sendChat(VoiceRoomController voice) {
    final text = _chatCtrl.text.trim();
    if (text.isEmpty) return;
    voice.sendMessage(text);
    _chatCtrl.clear();
    Future.delayed(const Duration(milliseconds: 120), () {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _onSeatTap(RoomSeat seat, VoiceRoomController voice) {
    final app = context.read<AppState>();
    final room = voice.currentRoom;
    if (room == null) return;
    final meId = app.currentUser?.id;

    // Empty seat
    if (seat.user == null) {
      if (voice.isHost) {
        showModalBottomSheet(
          context: context,
          backgroundColor: const Color(0xFF1F163B),
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
          builder: (ctx) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: Icon(seat.isLocked ? Icons.lock_open : Icons.lock, color: AppTheme.accentGold),
                  title: Text(seat.isLocked ? 'Seat Unlock Karein' : 'Seat Lock Karein', style: const TextStyle(color: Colors.white)),
                  onTap: () {
                    Navigator.pop(ctx);
                    voice.toggleSeatLock(seat.seatIndex);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.mic, color: AppTheme.liveGreen),
                  title: const Text('Is Seat par Baithiye', style: TextStyle(color: Colors.white)),
                  onTap: () {
                    Navigator.pop(ctx);
                    voice.takeSeat(seat.seatIndex);
                  },
                ),
              ],
            ),
          ),
        );
      } else if (!seat.isLocked) {
        voice.takeSeat(seat.seatIndex);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Yeh seat host ne lock kar rakhi hai 🔒')),
        );
      }
      return;
    }

    // Occupied seat
    final occupant = seat.user!;
    final isSelf = occupant.id == meId;
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1F163B),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: UserAvatar(name: occupant.displayName, colorHex: occupant.avatarColor, radius: 22, isHost: occupant.id == room.host.id),
              title: Text(occupant.displayName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
              subtitle: Text('@${occupant.username} • Seat #${seat.seatIndex + 1}', style: const TextStyle(color: Colors.white60)),
            ),
            if (!isSelf)
              ListTile(
                leading: const Text('🎁', style: TextStyle(fontSize: 22)),
                title: const Text('Gift Bhejein', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(ctx);
                  _openGiftSheet(voice, initialRecipient: occupant);
                },
              ),
            if (isSelf && !voice.isHost)
              ListTile(
                leading: const Icon(Icons.exit_to_app, color: Colors.orangeAccent),
                title: const Text('Stage Chhodein (Listener banein)', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(ctx);
                  voice.leaveSeat();
                },
              ),
            if (voice.isHost && !isSelf) ...[
              ListTile(
                leading: Icon(seat.isMuted ? Icons.mic : Icons.mic_off, color: AppTheme.accentGold),
                title: Text(seat.isMuted ? 'Unmute Speaker' : 'Mute Speaker', style: const TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(ctx);
                  voice.forceMuteUser(occupant.id, !seat.isMuted);
                },
              ),
              ListTile(
                leading: const Icon(Icons.person_remove_rounded, color: Colors.redAccent),
                title: const Text('Seat se Hatayein', style: TextStyle(color: Colors.redAccent)),
                onTap: () {
                  Navigator.pop(ctx);
                  voice.kickSeat(seat.seatIndex);
                },
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _openGiftSheet(VoiceRoomController voice, {UserModel? initialRecipient}) {
    final app = context.read<AppState>();
    final room = voice.currentRoom;
    if (room == null) return;
    final meId = app.currentUser?.id;
    final recipients = <UserModel>[];
    for (final s in room.seats) {
      if (s.user != null && s.user!.id != meId && !recipients.any((r) => r.id == s.user!.id)) {
        recipients.add(s.user!);
      }
    }
    if (recipients.isEmpty && room.host.id != meId) {
      recipients.add(room.host);
    }
    if (recipients.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Room mein abhi koi dusra speaker nahi hai')),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => GiftBottomSheet(
        gifts: app.gifts,
        balance: app.currentUser?.coins ?? 0,
        recipients: recipients,
        initialRecipient: initialRecipient,
        onSend: (gift, recipient, qty) async {
          await app.sendGift(
            giftId: gift.id,
            receiverId: recipient.id,
            roomId: room.id,
            quantity: qty,
          );
        },
      ),
    );
  }

  void _openRaisedHandsSheet(VoiceRoomController voice) {
    final hands = voice.currentRoom?.raisedHands ?? [];
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1F163B),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Haath Uthaye Log (${hands.length}) ✋', style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              if (hands.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(child: Text('Abhi kisi ne request nahi ki hai', style: TextStyle(color: Colors.white60))),
                )
              else
                ...hands.map(
                  (h) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: UserAvatar(name: h.user.displayName, colorHex: h.user.avatarColor, radius: 20),
                    title: Text(h.user.displayName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                    subtitle: Text('@${h.user.username}', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.redAccent),
                          onPressed: () {
                            voice.rejectHand(h.user.id);
                            Navigator.pop(ctx);
                          },
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: AppTheme.liveGreen),
                          onPressed: () {
                            voice.approveHand(h.user.id);
                            Navigator.pop(ctx);
                          },
                          child: const Text('Stage pe Lao'),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _openListenersSheet(VoiceRoomController voice) {
    final listeners = voice.currentRoom?.listeners ?? [];
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1F163B),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Room mein Maujood Log (${listeners.length})', style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: listeners.length,
                  itemBuilder: (_, idx) {
                    final l = listeners[idx];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: UserAvatar(name: l.user.displayName, colorHex: l.user.avatarColor, radius: 18),
                      title: Text(l.user.displayName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: l.seatIndex != null ? AppTheme.liveGreen.withValues(alpha: 0.2) : Colors.white12,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          l.seatIndex != null ? 'Speaker #${l.seatIndex! + 1}' : 'Listener',
                          style: TextStyle(color: l.seatIndex != null ? AppTheme.liveGreen : Colors.white70, fontSize: 11),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openEmojiBar(VoiceRoomController voice) {
    const emojis = ['❤️', '🔥', '👏', '😂', '🙏', '🎉', '🌹', '💯'];
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1F163B),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          child: Wrap(
            alignment: WrapAlignment.spaceEvenly,
            spacing: 12,
            runSpacing: 12,
            children: emojis
                .map(
                  (e) => GestureDetector(
                    onTap: () {
                      voice.sendReaction(e);
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(16)),
                      alignment: Alignment.center,
                      child: Text(e, style: const TextStyle(fontSize: 28)),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final voice = context.watch<VoiceRoomController>();
    final room = voice.currentRoom;
    final themeKey = room?.themeKey ?? widget.initialSummary?.themeKey ?? 'midnight';
    final title = room?.title ?? widget.initialSummary?.title ?? 'Voice Adda';
    final topic = room?.topic ?? widget.initialSummary?.topic ?? 'Dosti';
    final lang = room?.language ?? widget.initialSummary?.language ?? 'hi';
    final seats = room?.seats ?? List.generate(8, (i) => RoomSeat(seatIndex: i));
    final raisedCount = room?.raisedHands.length ?? 0;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: AppTheme.roomGradient(themeKey)),
        child: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  // Top Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 30),
                          tooltip: 'Minimize Room',
                          onPressed: () => Navigator.pop(context),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                              Row(
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: voice.isConnected ? AppTheme.liveGreen : Colors.amber,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    '${AppTheme.languageLabel(lang)} • #$topic • ${voice.activeAudioConnections} audio links',
                                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        InkWell(
                          onTap: () => _openListenersSheet(voice),
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(18)),
                            child: Row(
                              children: [
                                const Icon(Icons.headphones, color: Colors.white, size: 14),
                                const SizedBox(width: 4),
                                Text('${room?.participantCount ?? 0}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                              ],
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.share_rounded, color: Colors.white70, size: 20),
                          onPressed: () => SharePlus.instance.share(
                            ShareParams(text: 'Aao mere live Voice Adda "$title" mein baat karte hain! 🎙️ (BaatCheet App)'),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.exit_to_app_rounded, color: Colors.redAccent, size: 22),
                          tooltip: 'Leave Room',
                          onPressed: () async {
                            await voice.leaveRoom();
                            if (context.mounted) Navigator.pop(context);
                          },
                        ),
                      ],
                    ),
                  ),

                  // Status notice / connecting banner
                  if (voice.isConnecting || voice.statusNotice != null || voice.errorMessage != null)
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: (voice.errorMessage != null ? Colors.red : AppTheme.accentGold).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        voice.errorMessage ?? voice.statusNotice ?? 'Connecting...',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: voice.errorMessage != null ? Colors.redAccent.shade100 : AppTheme.accentGold, fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ),

                  // 8-Seat Speaker Stage Grid (2 rows x 4 seats)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                    child: GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: seats.length,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 4,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 8,
                        childAspectRatio: 0.84,
                      ),
                      itemBuilder: (_, idx) {
                        final seat = seats[idx];
                        return _SeatTile(
                          seat: seat,
                          isHostSeat: room != null && seat.user?.id == room.host.id,
                          onTap: () => _onSeatTap(seat, voice),
                        );
                      },
                    ),
                  ),

                  // Live Chat Stream
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 12),
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.26),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: ListView.builder(
                        controller: _scrollCtrl,
                        itemCount: room?.messages.length ?? 0,
                        itemBuilder: (_, idx) {
                          final m = room!.messages[idx];
                          final isSystem = m.kind == 'system';
                          final isGift = m.kind == 'gift';
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: isGift
                                    ? AppTheme.accentGold.withValues(alpha: 0.22)
                                    : isSystem
                                        ? Colors.white.withValues(alpha: 0.08)
                                        : Colors.white.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: RichText(
                                text: TextSpan(
                                  style: const TextStyle(fontSize: 13, height: 1.3),
                                  children: [
                                    if (!isSystem)
                                      TextSpan(
                                        text: '${m.user.displayName}: ',
                                        style: TextStyle(
                                          color: isGift ? AppTheme.accentGold : const Color(0xFFFFB4A2),
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    TextSpan(
                                      text: m.body,
                                      style: TextStyle(
                                        color: isGift ? Colors.white : (isSystem ? Colors.white70 : Colors.white),
                                        fontWeight: isGift ? FontWeight.w700 : FontWeight.w400,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),

                  // Bottom Dock: Chat Input + Mic/Raise Hand + Emoji + Gift + Host Requests
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                    child: Row(
                      children: [
                        // Mic / Raise Hand button
                        if (voice.isOnSeat)
                          _CircleAction(
                            icon: voice.isMicMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                            bg: voice.isMicMuted ? Colors.redAccent : AppTheme.liveGreen,
                            onTap: voice.toggleMic,
                          )
                        else
                          _CircleAction(
                            icon: voice.isHandRaised ? Icons.back_hand_rounded : Icons.pan_tool_outlined,
                            bg: voice.isHandRaised ? AppTheme.accentGold : Colors.white24,
                            iconColor: voice.isHandRaised ? Colors.black87 : Colors.white,
                            onTap: voice.toggleRaiseHand,
                          ),
                        const SizedBox(width: 8),
                        // Speakerphone toggle
                        _CircleAction(
                          icon: voice.isSpeakerOn ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                          bg: Colors.white12,
                          onTap: voice.toggleSpeaker,
                        ),
                        const SizedBox(width: 8),
                        // Chat input
                        Expanded(
                          child: Container(
                            height: 44,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _chatCtrl,
                                    style: const TextStyle(color: Colors.white, fontSize: 13.5),
                                    decoration: const InputDecoration(
                                      hintText: 'Baat likhein...',
                                      hintStyle: TextStyle(color: Colors.white54),
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      filled: false,
                                      isDense: true,
                                    ),
                                    onSubmitted: (_) => _sendChat(voice),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => _sendChat(voice),
                                  child: const Icon(Icons.send_rounded, color: AppTheme.accentGold, size: 20),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (voice.isHost)
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              _CircleAction(
                                icon: Icons.pan_tool_rounded,
                                bg: raisedCount > 0 ? AppTheme.accentGold : Colors.white12,
                                iconColor: raisedCount > 0 ? Colors.black87 : Colors.white,
                                onTap: () => _openRaisedHandsSheet(voice),
                              ),
                              if (raisedCount > 0)
                                Positioned(
                                  top: -3,
                                  right: -3,
                                  child: CircleAvatar(
                                    radius: 9,
                                    backgroundColor: Colors.redAccent,
                                    child: Text('$raisedCount', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
                                  ),
                                ),
                            ],
                          )
                        else
                          _CircleAction(
                            icon: Icons.sentiment_satisfied_alt_rounded,
                            bg: Colors.white12,
                            onTap: () => _openEmojiBar(voice),
                          ),
                        const SizedBox(width: 6),
                        _CircleAction(
                          icon: Icons.card_giftcard_rounded,
                          bg: AppTheme.primary,
                          onTap: () => _openGiftSheet(voice),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              // Floating Emoji Reactions Overlay
              for (final e in voice.floatingEmojis)
                _FloatingEmoji(key: ValueKey(e.id), event: e),

              // Live Gift Celebration Banner
              if (voice.activeGiftBanner != null)
                Positioned(
                  top: 78,
                  left: 16,
                  right: 16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFFFF5722), Color(0xFF7C3AED)]),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 16)],
                    ),
                    child: Row(
                      children: [
                        Text(voice.activeGiftBanner!.gift.emoji, style: const TextStyle(fontSize: 32)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${voice.activeGiftBanner!.sender.displayName} → ${voice.activeGiftBanner!.receiver.displayName}\n${voice.activeGiftBanner!.gift.hindiName} x${voice.activeGiftBanner!.quantity}!',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13),
                          ),
                        ),
                        Text('🪙 ${voice.activeGiftBanner!.totalCoins}', style: const TextStyle(color: AppTheme.accentGold, fontWeight: FontWeight.w900)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SeatTile extends StatelessWidget {
  final RoomSeat seat;
  final bool isHostSeat;
  final VoidCallback onTap;

  const _SeatTile({required this.seat, required this.isHostSeat, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final user = seat.user;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: seat.isSpeaking
                    ? AppTheme.liveGreen
                    : (isHostSeat && user != null ? AppTheme.accentGold : Colors.white12),
                width: seat.isSpeaking ? 3 : 1.5,
              ),
              boxShadow: seat.isSpeaking
                  ? [BoxShadow(color: AppTheme.liveGreen.withValues(alpha: 0.65), blurRadius: 14, spreadRadius: 2)]
                  : [],
            ),
            child: user == null
                ? CircleAvatar(
                    radius: 28,
                    backgroundColor: Colors.white.withValues(alpha: 0.08),
                    child: Icon(
                      seat.isLocked ? Icons.lock_rounded : Icons.add_rounded,
                      color: seat.isLocked ? Colors.amber : Colors.white54,
                      size: 24,
                    ),
                  )
                : Stack(
                    clipBehavior: Clip.none,
                    children: [
                      UserAvatar(
                        name: user.displayName,
                        colorHex: user.avatarColor,
                        radius: 28,
                        isHost: isHostSeat,
                      ),
                      Positioned(
                        bottom: -2,
                        right: -2,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: seat.isMuted ? Colors.redAccent : AppTheme.liveGreen,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppTheme.stageDark, width: 1.5),
                          ),
                          child: Icon(
                            seat.isMuted ? Icons.mic_off : Icons.mic,
                            color: Colors.white,
                            size: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 5),
          Text(
            user != null ? user.displayName.split(' ').first : (seat.isLocked ? 'Locked' : 'Seat ${seat.seatIndex + 1}'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: user != null ? Colors.white : Colors.white54,
              fontSize: 11.5,
              fontWeight: user != null ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleAction extends StatelessWidget {
  final IconData icon;
  final Color bg;
  final Color iconColor;
  final VoidCallback onTap;

  const _CircleAction({
    required this.icon,
    required this.bg,
    this.iconColor = Colors.white,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
        child: Icon(icon, color: iconColor, size: 20),
      ),
    );
  }
}

class _FloatingEmoji extends StatelessWidget {
  final FloatingEmojiEvent event;
  const _FloatingEmoji({super.key, required this.event});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 2200),
      builder: (_, t, child) => Positioned(
        left: width * event.startX,
        bottom: 90 + (t * 280),
        child: Opacity(
          opacity: (1.0 - t).clamp(0.0, 1.0),
          child: Transform.scale(scale: 0.8 + (t * 0.6), child: child),
        ),
      ),
      child: Text(event.emoji, style: const TextStyle(fontSize: 32)),
    );
  }
}
