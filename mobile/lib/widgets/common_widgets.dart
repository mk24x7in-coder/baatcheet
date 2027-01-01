import 'package:flutter/material.dart';
import '../models.dart';
import '../theme.dart';

class UserAvatar extends StatelessWidget {
  final String name;
  final String colorHex;
  final double radius;
  final bool isVerified;
  final bool isHost;

  const UserAvatar({
    super.key,
    required this.name,
    required this.colorHex,
    this.radius = 22,
    this.isVerified = false,
    this.isHost = false,
  });

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isNotEmpty ? name.trim().characters.first.toUpperCase() : '?';
    final bg = AppTheme.hexToColor(colorHex);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(
          radius: radius,
          backgroundColor: bg,
          child: Text(
            initial,
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: radius * 0.82,
            ),
          ),
        ),
        if (isHost)
          Positioned(
            top: -5,
            right: -3,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(
                color: AppTheme.accentGold,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.workspace_premium, size: 12, color: Colors.black87),
            ),
          )
        else if (isVerified)
          Positioned(
            bottom: -1,
            right: -1,
            child: Container(
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: const Icon(Icons.verified, size: 14, color: Color(0xFF2563EB)),
            ),
          ),
      ],
    );
  }
}

class LanguageChipBar extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onSelected;
  final bool dark;

  const LanguageChipBar({
    super.key,
    required this.selected,
    required this.onSelected,
    this.dark = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: AppTheme.languages.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, idx) {
          final lang = AppTheme.languages[idx];
          final code = lang['code']!;
          final active = selected == code;
          return ChoiceChip(
            label: Text(lang['native']!),
            selected: active,
            onSelected: (_) => onSelected(code),
            showCheckmark: false,
            selectedColor: AppTheme.primary,
            backgroundColor: dark ? Colors.white12 : Colors.white,
            labelStyle: TextStyle(
              color: active ? Colors.white : (dark ? Colors.white70 : AppTheme.textDark),
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              fontSize: 13,
            ),
            side: BorderSide(
              color: active ? AppTheme.primary : (dark ? Colors.white24 : Colors.grey.shade300),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10),
          );
        },
      ),
    );
  }
}

class TopicChipBar extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onSelected;
  final bool dark;

  const TopicChipBar({
    super.key,
    required this.selected,
    required this.onSelected,
    this.dark = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 34,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: AppTheme.topics.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (_, idx) {
          final topic = AppTheme.topics[idx];
          final active = selected == topic;
          return GestureDetector(
            onTap: () => onSelected(topic),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: active
                    ? (dark ? AppTheme.accentGold : AppTheme.secondary)
                    : (dark ? Colors.white10 : Colors.grey.shade200),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                topic == 'All' ? '✨ All' : '#$topic',
                style: TextStyle(
                  color: active ? (dark ? Colors.black87 : Colors.white) : (dark ? Colors.white70 : AppTheme.textDark),
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 12.5,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

Future<void> showServerConfigDialog(BuildContext context, String currentUrl, Future<void> Function(String) onSave) {
  final controller = TextEditingController(text: currentUrl);
  return showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Backend Server URL'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Android Emulator: http://10.0.2.2:3000\nReal Phone (same Wi-Fi): http://<PC-IP>:3000',
            style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            decoration: const InputDecoration(
              labelText: 'Server URL',
              hintText: 'http://192.168.1.5:3000',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: () async {
            await onSave(controller.text);
            if (ctx.mounted) Navigator.pop(ctx);
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
}

class GiftBottomSheet extends StatefulWidget {
  final List<GiftModel> gifts;
  final int balance;
  final List<UserModel> recipients;
  final UserModel? initialRecipient;
  final Future<void> Function(GiftModel gift, UserModel recipient, int qty) onSend;

  const GiftBottomSheet({
    super.key,
    required this.gifts,
    required this.balance,
    required this.recipients,
    this.initialRecipient,
    required this.onSend,
  });

  @override
  State<GiftBottomSheet> createState() => _GiftBottomSheetState();
}

class _GiftBottomSheetState extends State<GiftBottomSheet> {
  GiftModel? _selectedGift;
  UserModel? _selectedRecipient;
  int _qty = 1;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _selectedGift = widget.gifts.isNotEmpty ? widget.gifts.first : null;
    _selectedRecipient = widget.initialRecipient ?? (widget.recipients.isNotEmpty ? widget.recipients.first : null);
  }

  @override
  Widget build(BuildContext context) {
    final total = (_selectedGift?.coinCost ?? 0) * _qty;
    final canAfford = widget.balance >= total && _selectedGift != null && _selectedRecipient != null;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
      decoration: const BoxDecoration(
        color: Color(0xFF1A1432),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Text('Send a Gift 🎁', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.accentGold.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      const Text('🪙', style: TextStyle(fontSize: 14)),
                      const SizedBox(width: 4),
                      Text('${widget.balance}', style: const TextStyle(color: AppTheme.accentGold, fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
              ],
            ),
            if (widget.recipients.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('Kise bhejna hai:', style: TextStyle(color: Colors.white60, fontSize: 12)),
              const SizedBox(height: 8),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: widget.recipients.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) {
                    final u = widget.recipients[idx];
                    final sel = _selectedRecipient?.id == u.id;
                    return ChoiceChip(
                      label: Text(u.displayName.split(' ').first),
                      selected: sel,
                      showCheckmark: false,
                      selectedColor: AppTheme.primary,
                      backgroundColor: Colors.white10,
                      labelStyle: TextStyle(color: sel ? Colors.white : Colors.white70, fontSize: 12),
                      onSelected: (_) => setState(() => _selectedRecipient = u),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 14),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: widget.gifts.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.05,
              ),
              itemBuilder: (_, idx) {
                final g = widget.gifts[idx];
                final selected = _selectedGift?.id == g.id;
                return GestureDetector(
                  onTap: () => setState(() => _selectedGift = g),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    decoration: BoxDecoration(
                      color: selected ? AppTheme.primary.withValues(alpha: 0.25) : Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected ? AppTheme.accentGold : Colors.white12,
                        width: selected ? 2 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(g.emoji, style: const TextStyle(fontSize: 30)),
                        const SizedBox(height: 4),
                        Text(g.hindiName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
                        Text('🪙 ${g.coinCost}', style: const TextStyle(color: AppTheme.accentGold, fontSize: 11, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                for (final q in [1, 2, 5])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('x$q'),
                      selected: _qty == q,
                      showCheckmark: false,
                      selectedColor: AppTheme.secondary,
                      backgroundColor: Colors.white10,
                      labelStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                      onSelected: (_) => setState(() => _qty = q),
                    ),
                  ),
                const Spacer(),
                ElevatedButton(
                  onPressed: (!canAfford || _sending)
                      ? null
                      : () async {
                          setState(() => _sending = true);
                          try {
                            await widget.onSend(_selectedGift!, _selectedRecipient!, _qty);
                            if (context.mounted) Navigator.pop(context);
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                            }
                          } finally {
                            if (mounted) setState(() => _sending = false);
                          }
                        },
                  child: Text(_sending ? 'Sending...' : 'Send ($total 🪙)'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class MiniVoiceRoomBar extends StatelessWidget {
  final RoomDetail room;
  final bool isMuted;
  final bool isOnSeat;
  final VoidCallback onTap;
  final VoidCallback onToggleMute;
  final VoidCallback onLeave;

  const MiniVoiceRoomBar({
    super.key,
    required this.room,
    required this.isMuted,
    required this.isOnSeat,
    required this.onTap,
    required this.onToggleMute,
    required this.onLeave,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF2E1065), Color(0xFF7C3AED)]),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 12, offset: const Offset(0, 4)),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: AppTheme.liveGreen.withValues(alpha: 0.2), shape: BoxShape.circle),
              child: const Icon(Icons.graphic_eq, color: AppTheme.liveGreen, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    room.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  Text(
                    'LIVE • ${room.participantCount} sun rahe hain',
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
              ),
            ),
            if (isOnSeat)
              IconButton(
                onPressed: onToggleMute,
                icon: Icon(isMuted ? Icons.mic_off : Icons.mic, color: isMuted ? Colors.redAccent : AppTheme.liveGreen),
                tooltip: isMuted ? 'Unmute' : 'Mute',
              ),
            IconButton(
              onPressed: onLeave,
              icon: const Icon(Icons.close, color: Colors.white70, size: 20),
              tooltip: 'Leave Room',
            ),
          ],
        ),
      ),
    );
  }
}
