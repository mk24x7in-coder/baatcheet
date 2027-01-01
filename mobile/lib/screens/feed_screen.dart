import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models.dart';
import '../providers/app_state.dart';
import '../theme.dart';
import '../widgets/common_widgets.dart';
import 'profile_screen.dart';

class FeedScreen extends StatelessWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.local_fire_department_rounded, color: AppTheme.primary, size: 26),
            SizedBox(width: 6),
            Text('BaatCheet', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: -0.4)),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              avatar: const Text('🪙', style: TextStyle(fontSize: 13)),
              label: Text(
                '${app.currentUser?.coins ?? 0}',
                style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textDark),
              ),
              backgroundColor: AppTheme.accentGold.withValues(alpha: 0.22),
              side: BorderSide.none,
              padding: const EdgeInsets.symmetric(horizontal: 4),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(124),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: Row(
                  children: [
                    _FeedTab(
                      label: 'Trending 🔥',
                      active: app.feedMode == 'trending',
                      onTap: () => app.setFeedMode('trending'),
                    ),
                    const SizedBox(width: 10),
                    _FeedTab(
                      label: 'Following',
                      active: app.feedMode == 'following',
                      onTap: () => app.setFeedMode('following'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              LanguageChipBar(selected: app.selectedLanguage, onSelected: app.setLanguage),
              const SizedBox(height: 8),
              TopicChipBar(selected: app.selectedTopic, onSelected: app.setTopic),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
      body: RefreshIndicator(
        color: AppTheme.primary,
        onRefresh: () => app.loadFeed(),
        child: app.posts.isEmpty
            ? ListView(
                children: [
                  const SizedBox(height: 90),
                  Icon(Icons.auto_stories_outlined, size: 64, color: Colors.grey.shade400),
                  const SizedBox(height: 12),
                  const Center(
                    child: Text(
                      'Is filter mein abhi koi post nahi hai',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.textMuted),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Center(
                    child: Text(
                      'Pehli shayari ya status post karke shuruaat karein!',
                      style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
                    ),
                  ),
                ],
              )
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 110),
                itemCount: app.posts.length,
                itemBuilder: (ctx, idx) => _PostCard(post: app.posts[idx]),
              ),
      ),
    );
  }
}

class _FeedTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _FeedTab({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: active ? AppTheme.textDark : Colors.grey.shade200,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : AppTheme.textDark,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  final PostModel post;
  const _PostCard({required this.post});

  void _openComments(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CommentsSheet(post: post),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    final isOwn = app.currentUser?.id == post.author.id;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => ProfileScreen(userId: post.author.id)),
                  ),
                  child: Row(
                    children: [
                      UserAvatar(
                        name: post.author.displayName,
                        colorHex: post.author.avatarColor,
                        radius: 20,
                        isVerified: post.author.isVerified,
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            post.author.displayName,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                          ),
                          Text(
                            '${AppTheme.languageLabel(post.language)} • #${post.topic}',
                            style: const TextStyle(color: AppTheme.textMuted, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                if (!isOwn)
                  TextButton(
                    style: TextButton.styleFrom(
                      backgroundColor: post.author.isFollowing ? Colors.grey.shade200 : AppTheme.primary.withValues(alpha: 0.12),
                      foregroundColor: post.author.isFollowing ? AppTheme.textDark : AppTheme.primary,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      minimumSize: Size.zero,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                    onPressed: () => app.toggleFollow(post.author.id),
                    child: Text(
                      post.author.isFollowing ? 'Following' : '+ Follow',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
          ),
          // Vibrant gradient Shayari / Status Card
          Container(
            constraints: const BoxConstraints(minHeight: 165),
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
            decoration: BoxDecoration(gradient: AppTheme.postGradient(post.themeKey)),
            alignment: Alignment.center,
            child: Text(
              post.content,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 19,
                height: 1.48,
                fontWeight: FontWeight.w700,
                shadows: [Shadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 2))],
              ),
            ),
          ),
          // Action Bar (Like, Comment, Share on WhatsApp / Apps)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                TextButton.icon(
                  onPressed: () => app.toggleLike(post),
                  icon: Icon(
                    post.isLiked ? Icons.favorite : Icons.favorite_border,
                    color: post.isLiked ? Colors.redAccent : AppTheme.textMuted,
                  ),
                  label: Text(
                    '${post.likesCount}',
                    style: TextStyle(color: post.isLiked ? Colors.redAccent : AppTheme.textDark, fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _openComments(context),
                  icon: const Icon(Icons.chat_bubble_outline, color: AppTheme.textMuted, size: 20),
                  label: Text('${post.commentsCount}', style: const TextStyle(color: AppTheme.textDark, fontWeight: FontWeight.w700)),
                ),
                TextButton.icon(
                  onPressed: () async {
                    await app.recordShare(post);
                    await SharePlus.instance.share(
                      ShareParams(
                        text: '${post.content}\n\n— ${post.author.displayName} (BaatCheet ऐप पर शेयर किया गया ✨)',
                      ),
                    );
                  },
                  icon: const Icon(Icons.share_rounded, color: AppTheme.liveGreen, size: 20),
                  label: Text(
                    '${post.sharesCount} Share',
                    style: const TextStyle(color: AppTheme.liveGreen, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CommentsSheet extends StatefulWidget {
  final PostModel post;
  const _CommentsSheet({required this.post});

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final _ctrl = TextEditingController();
  List<CommentModel> _comments = [];
  bool _loading = true;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await context.read<AppState>().fetchComments(widget.post.id);
      if (mounted) setState(() { _comments = list; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final added = await context.read<AppState>().addComment(widget.post.id, text);
      _ctrl.clear();
      if (mounted) setState(() { _comments.add(added); });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.62,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(4))),
          const Padding(
            padding: EdgeInsets.all(14),
            child: Text('Comments', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _comments.isEmpty
                    ? const Center(child: Text('Pehla comment aap likhein! 💬', style: TextStyle(color: AppTheme.textMuted)))
                    : ListView.builder(
                        padding: const EdgeInsets.all(14),
                        itemCount: _comments.length,
                        itemBuilder: (_, idx) {
                          final c = _comments[idx];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                UserAvatar(name: c.author.displayName, colorHex: c.author.avatarColor, radius: 17),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: AppTheme.bgLight,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(c.author.displayName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                                        const SizedBox(height: 2),
                                        Text(c.body, style: const TextStyle(fontSize: 14)),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(12, 8, 12, MediaQuery.of(context).viewInsets.bottom + 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    decoration: const InputDecoration(hintText: 'Apna comment likhein...', isDense: true),
                    onSubmitted: (_) => _send(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: AppTheme.primary),
                  onPressed: _sending ? null : _send,
                  icon: const Icon(Icons.send_rounded, color: Colors.white),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
