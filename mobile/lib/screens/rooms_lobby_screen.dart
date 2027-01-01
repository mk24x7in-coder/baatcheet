import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models.dart';
import '../providers/app_state.dart';
import '../theme.dart';
import '../widgets/common_widgets.dart';
import 'create_sheets.dart';
import 'voice_room_screen.dart';

class RoomsLobbyScreen extends StatefulWidget {
  const RoomsLobbyScreen({super.key});

  @override
  State<RoomsLobbyScreen> createState() => _RoomsLobbyScreenState();
}

class _RoomsLobbyScreenState extends State<RoomsLobbyScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openRoom(RoomSummary room) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => VoiceRoomScreen(roomId: room.id, initialSummary: room)),
    );
  }

  void _startNewRoom() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CreateRoomSheet(onCreated: _openRoom),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      backgroundColor: AppTheme.stageDark,
      appBar: AppBar(
        backgroundColor: AppTheme.stageDark,
        foregroundColor: Colors.white,
        title: const Row(
          children: [
            Icon(Icons.podcasts_rounded, color: AppTheme.accentGold, size: 24),
            SizedBox(width: 8),
            Text('Voice Adda', style: TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primary,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              onPressed: _startNewRoom,
              icon: const Icon(Icons.add_circle_outline, size: 18),
              label: const Text('Start Room', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(140),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                child: TextField(
                  controller: _searchCtrl,
                  style: const TextStyle(color: Colors.white),
                  onSubmitted: (v) => app.loadRooms(query: v),
                  decoration: InputDecoration(
                    hintText: 'Shayari, Bhakti, Cricket rooms dhoondhein...',
                    hintStyle: const TextStyle(color: Colors.white38, fontSize: 13.5),
                    prefixIcon: const Icon(Icons.search, color: Colors.white54),
                    fillColor: Colors.white.withValues(alpha: 0.08),
                    isDense: true,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Colors.white12),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppTheme.accentGold),
                    ),
                  ),
                ),
              ),
              LanguageChipBar(selected: app.selectedLanguage, onSelected: app.setLanguage, dark: true),
              const SizedBox(height: 8),
              TopicChipBar(selected: app.selectedTopic, onSelected: app.setTopic, dark: true),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () => app.loadRooms(query: _searchCtrl.text),
        child: app.rooms.isEmpty
            ? ListView(
                children: [
                  const SizedBox(height: 80),
                  const Icon(Icons.headset_mic_outlined, size: 68, color: Colors.white30),
                  const SizedBox(height: 12),
                  const Center(
                    child: Text('Abhi koi live room nahi hai', style: TextStyle(color: Colors.white70, fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: ElevatedButton.icon(
                      onPressed: _startNewRoom,
                      icon: const Icon(Icons.mic),
                      label: const Text('Pehla Voice Room Shuru Karein'),
                    ),
                  ),
                ],
              )
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 120),
                itemCount: app.rooms.length,
                itemBuilder: (_, idx) => _RoomCard(
                  room: app.rooms[idx],
                  onTap: () => _openRoom(app.rooms[idx]),
                ),
              ),
      ),
    );
  }
}

class _RoomCard extends StatelessWidget {
  final RoomSummary room;
  final VoidCallback onTap;

  const _RoomCard({required this.room, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: AppTheme.roomGradient(room.themeKey),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 12, offset: const Offset(0, 6)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.liveGreen.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.graphic_eq, color: AppTheme.liveGreen, size: 14),
                      SizedBox(width: 4),
                      Text('LIVE', style: TextStyle(color: AppTheme.liveGreen, fontWeight: FontWeight.w800, fontSize: 11)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(14)),
                  child: Text(
                    '${AppTheme.languageLabel(room.language)} • #${room.topic}',
                    style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ),
                const Spacer(),
                Row(
                  children: [
                    const Icon(Icons.headphones_rounded, color: Colors.white70, size: 15),
                    const SizedBox(width: 4),
                    Text('${room.participantCount}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              room.title,
              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
            ),
            if (room.description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                room.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 12.5),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                UserAvatar(
                  name: room.host.displayName,
                  colorHex: room.host.avatarColor,
                  radius: 18,
                  isHost: true,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(room.host.displayName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                      Text(
                        '${room.speakerCount}/${room.maxSeats} seats active • Host',
                        style: const TextStyle(color: Colors.white60, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.primary,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.login_rounded, color: Colors.white, size: 16),
                      SizedBox(width: 4),
                      Text('Join', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
