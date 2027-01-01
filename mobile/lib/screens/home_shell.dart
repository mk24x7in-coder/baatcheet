import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/voice_room_controller.dart';
import '../theme.dart';
import '../widgets/common_widgets.dart';
import 'create_sheets.dart';
import 'feed_screen.dart';
import 'profile_screen.dart';
import 'rooms_lobby_screen.dart';
import 'voice_room_screen.dart';
import 'wallet_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  void _openCreateMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Kya shuru karna hai?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        Navigator.pop(ctx);
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => const CreatePostSheet(),
                        );
                      },
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          gradient: AppTheme.postGradient('saffron'),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: const Column(
                          children: [
                            Icon(Icons.edit_note_rounded, color: Colors.white, size: 36),
                            SizedBox(height: 8),
                            Text('Shayari / Post', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        Navigator.pop(ctx);
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => CreateRoomSheet(
                            onCreated: (room) => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => VoiceRoomScreen(roomId: room.id, initialSummary: room)),
                            ),
                          ),
                        );
                      },
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFF4C1D95), Color(0xFF7C3AED)]),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: const Column(
                          children: [
                            Icon(Icons.podcasts_rounded, color: Colors.white, size: 36),
                            SizedBox(height: 8),
                            Text('Voice Room', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final voice = context.watch<VoiceRoomController>();
    final screens = const [
      FeedScreen(),
      RoomsLobbyScreen(),
      WalletScreen(),
      ProfileScreen(),
    ];

    final effectiveTab = _index < 2 ? _index : _index - 1;

    return Scaffold(
      body: Stack(
        children: [
          IndexedStack(index: effectiveTab, children: screens),
          if (voice.isInRoom && voice.currentRoom != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: MiniVoiceRoomBar(
                room: voice.currentRoom!,
                isMuted: voice.isMicMuted,
                isOnSeat: voice.isOnSeat,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => VoiceRoomScreen(roomId: voice.currentRoom!.id)),
                ),
                onToggleMute: voice.toggleMic,
                onLeave: voice.leaveRoom,
              ),
            ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        backgroundColor: Colors.white,
        indicatorColor: AppTheme.primary.withValues(alpha: 0.14),
        onDestinationSelected: (i) {
          if (i == 2) {
            _openCreateMenu();
            return;
          }
          setState(() => _index = i);
        },
        destinations: [
          const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded, color: AppTheme.primary), label: 'Feed'),
          const NavigationDestination(icon: Icon(Icons.podcasts_outlined), selectedIcon: Icon(Icons.podcasts_rounded, color: AppTheme.primary), label: 'Adda'),
          NavigationDestination(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [AppTheme.primary, AppTheme.secondary]),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.add_rounded, color: Colors.white, size: 22),
            ),
            label: 'Create',
          ),
          const NavigationDestination(icon: Icon(Icons.card_giftcard_outlined), selectedIcon: Icon(Icons.card_giftcard_rounded, color: AppTheme.primary), label: 'Gifts'),
          const NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person_rounded, color: AppTheme.primary), label: 'Profile'),
        ],
      ),
    );
  }
}
