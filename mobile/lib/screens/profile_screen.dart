import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models.dart';
import '../providers/app_state.dart';
import '../services/voice_room_controller.dart';
import '../theme.dart';
import '../widgets/common_widgets.dart';

class ProfileScreen extends StatefulWidget {
  final String? userId;
  const ProfileScreen({super.key, this.userId});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  UserModel? _profile;
  List<PostModel> _userPosts = [];
  List<Map<String, dynamic>> _receivedGifts = [];
  bool _loading = true;

  bool get _isOwnProfile {
    final me = context.read<AppState>().currentUser?.id;
    return widget.userId == null || widget.userId == me;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = context.read<AppState>();
    final targetId = widget.userId ?? app.currentUser?.id;
    if (targetId == null) return;
    try {
      final data = await app.api.get('/api/users/$targetId');
      final postsData = await app.api.get('/api/posts', query: {'authorId': targetId});
      if (mounted) {
        setState(() {
          _profile = UserModel.fromJson(data['user'] as Map<String, dynamic>);
          _receivedGifts = ((data['receivedGifts'] as List?) ?? []).cast<Map<String, dynamic>>();
          _userPosts = (postsData['posts'] as List).map((e) => PostModel.fromJson(e as Map<String, dynamic>)).toList();
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _editProfile() async {
    final profile = _profile;
    if (profile == null) return;
    final nameCtrl = TextEditingController(text: profile.displayName);
    final bioCtrl = TextEditingController(text: profile.bio);
    String lang = profile.language;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Profile Edit Karein'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Naam')),
              const SizedBox(height: 10),
              TextField(controller: bioCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Bio')),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: lang == 'all' ? 'hi' : lang,
                decoration: const InputDecoration(labelText: 'Bhasha'),
                items: AppTheme.languages
                    .where((l) => l['code'] != 'all')
                    .map((l) => DropdownMenuItem(value: l['code'], child: Text(l['native']!)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setS(() => lang = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                await context.read<AppState>().updateProfile(
                      displayName: nameCtrl.text.trim(),
                      bio: bioCtrl.text.trim(),
                      language: lang,
                    );
                if (ctx.mounted) Navigator.pop(ctx);
                _load();
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final user = _profile ?? (_isOwnProfile ? app.currentUser : null);

    return Scaffold(
      appBar: AppBar(
        title: Text(user != null ? '@${user.username}' : 'Profile', style: const TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          if (_isOwnProfile) ...[
            IconButton(
              icon: const Icon(Icons.dns_outlined),
              tooltip: 'Server URL',
              onPressed: () => showServerConfigDialog(context, app.serverUrl, app.setServerUrl),
            ),
            IconButton(
              icon: const Icon(Icons.logout_rounded),
              tooltip: 'Logout',
              onPressed: () async {
                await context.read<VoiceRoomController>().leaveRoom();
                await app.logout();
              },
            ),
          ],
        ],
      ),
      body: _loading || user == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      children: [
                        UserAvatar(
                          name: user.displayName,
                          colorHex: user.avatarColor,
                          radius: 40,
                          isVerified: user.isVerified,
                        ),
                        const SizedBox(height: 12),
                        Text(user.displayName, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 4),
                        Text(AppTheme.languageLabel(user.language), style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w700, fontSize: 12.5)),
                        if (user.bio.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(user.bio, textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textMuted, fontSize: 13.5)),
                        ],
                        const SizedBox(height: 18),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _Stat(label: 'Posts', value: '${user.postsCount}'),
                            _Stat(label: 'Followers', value: '${user.followersCount}'),
                            _Stat(label: 'Following', value: '${user.followingCount}'),
                            _Stat(label: 'Gifts', value: '${user.giftsReceived}'),
                          ],
                        ),
                        const SizedBox(height: 16),
                        if (_isOwnProfile)
                          OutlinedButton.icon(
                            onPressed: _editProfile,
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            label: const Text('Edit Profile'),
                          )
                        else
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              ElevatedButton(
                                onPressed: () async {
                                  await app.toggleFollow(user.id);
                                  _load();
                                },
                                child: Text(user.isFollowing ? 'Following' : '+ Follow'),
                              ),
                              const SizedBox(width: 10),
                              OutlinedButton.icon(
                                onPressed: () => showModalBottomSheet(
                                  context: context,
                                  isScrollControlled: true,
                                  backgroundColor: Colors.transparent,
                                  builder: (_) => GiftBottomSheet(
                                    gifts: app.gifts,
                                    balance: app.currentUser?.coins ?? 0,
                                    recipients: [user],
                                    initialRecipient: user,
                                    onSend: (gift, recipient, qty) async {
                                      await app.sendGift(giftId: gift.id, receiverId: recipient.id, quantity: qty);
                                      if (!mounted) return;
                                      ScaffoldMessenger.of(this.context).showSnackBar(
                                        SnackBar(content: Text('${gift.emoji} ${gift.name} bhej diya!')),
                                      );
                                      _load();
                                    },
                                  ),
                                ),
                                icon: const Text('🎁'),
                                label: const Text('Gift'),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  if (_receivedGifts.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const Text('Received Gifts 🎁', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 76,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _receivedGifts.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, idx) {
                          final g = _receivedGifts[idx];
                          return Container(
                            width: 78,
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('${g['emoji']}', style: const TextStyle(fontSize: 26)),
                                Text('x${g['count']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  const Text('Posts', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  if (_userPosts.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(22),
                        child: Center(child: Text('Abhi koi post nahi hai', style: TextStyle(color: AppTheme.textMuted))),
                      ),
                    )
                  else
                    ..._userPosts.map(
                      (p) => Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: AppTheme.postGradient(p.themeKey),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p.content, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14.5)),
                            const SizedBox(height: 8),
                            Text('❤️ ${p.likesCount}   💬 ${p.commentsCount}   ↗ ${p.sharesCount}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(color: AppTheme.textMuted, fontSize: 12)),
      ],
    );
  }
}
