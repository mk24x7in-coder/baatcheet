import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models.dart';
import '../providers/app_state.dart';
import '../theme.dart';

class CreatePostSheet extends StatefulWidget {
  const CreatePostSheet({super.key});

  @override
  State<CreatePostSheet> createState() => _CreatePostSheetState();
}

class _CreatePostSheetState extends State<CreatePostSheet> {
  final _contentCtrl = TextEditingController();
  String _topic = 'Shayari';
  String _language = 'hi';
  String _themeKey = 'saffron';
  bool _saving = false;

  static const _themes = ['saffron', 'gold', 'violet', 'rose', 'teal', 'indigo', 'emerald', 'sunset'];

  @override
  void initState() {
    super.initState();
    final userLang = context.read<AppState>().currentUser?.language ?? 'hi';
    if (userLang != 'all') _language = userLang;
  }

  @override
  void dispose() {
    _contentCtrl.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    final text = _contentCtrl.text.trim();
    if (text.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kuch likhiye pehle!')));
      return;
    }
    setState(() => _saving = true);
    try {
      await context.read<AppState>().createPost(
            content: text,
            topic: _topic,
            language: _language,
            themeKey: _themeKey,
          );
      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Post share ho gayi! 🎉')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(18, 12, 18, MediaQuery.of(context).viewInsets.bottom + 20),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(4)))),
            const SizedBox(height: 12),
            const Text('Nayi Post Banayein ✍️', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            // Live Shayari Card Preview
            Container(
              height: 135,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: AppTheme.postGradient(_themeKey),
                borderRadius: BorderRadius.circular(18),
              ),
              alignment: Alignment.center,
              child: Text(
                _contentCtrl.text.trim().isEmpty ? 'Aapki shayari ya status yahan dikhega...' : _contentCtrl.text,
                textAlign: TextAlign.center,
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _contentCtrl.text.trim().isEmpty ? Colors.white70 : Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _themes.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, idx) {
                  final k = _themes[idx];
                  final sel = _themeKey == k;
                  return GestureDetector(
                    onTap: () => setState(() => _themeKey = k),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        gradient: AppTheme.postGradient(k),
                        shape: BoxShape.circle,
                        border: sel ? Border.all(color: Colors.black87, width: 2.5) : null,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _contentCtrl,
              maxLines: 4,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(hintText: 'Apni shayari, status, joke ya vichaar likhein...'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _language,
                    decoration: const InputDecoration(labelText: 'Bhasha', isDense: true),
                    items: AppTheme.languages
                        .where((l) => l['code'] != 'all')
                        .map((l) => DropdownMenuItem(value: l['code'], child: Text(l['native']!)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _language = v);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _topic,
                    decoration: const InputDecoration(labelText: 'Topic', isDense: true),
                    items: AppTheme.topics
                        .where((t) => t != 'All')
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _topic = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _saving ? null : _publish,
              child: Text(_saving ? 'Posting...' : 'Post Share Karein'),
            ),
          ],
        ),
      ),
    );
  }
}

class CreateRoomSheet extends StatefulWidget {
  final ValueChanged<RoomSummary> onCreated;
  const CreateRoomSheet({super.key, required this.onCreated});

  @override
  State<CreateRoomSheet> createState() => _CreateRoomSheetState();
}

class _CreateRoomSheetState extends State<CreateRoomSheet> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String _topic = 'Dosti';
  String _language = 'hi';
  String _themeKey = 'midnight';
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    final userLang = context.read<AppState>().currentUser?.language ?? 'hi';
    if (userLang != 'all') _language = userLang;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final title = _titleCtrl.text.trim();
    if (title.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Room ka naam kam se kam 3 letters ka ho')));
      return;
    }
    setState(() => _creating = true);
    try {
      final room = await context.read<AppState>().createRoom(
            title: title,
            description: _descCtrl.text.trim(),
            topic: _topic,
            language: _language,
            themeKey: _themeKey,
          );
      if (mounted) {
        Navigator.pop(context);
        widget.onCreated(room);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(18, 12, 18, MediaQuery.of(context).viewInsets.bottom + 22),
      decoration: const BoxDecoration(
        color: Color(0xFF1A1432),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)))),
            const SizedBox(height: 12),
            const Text('Naya Voice Adda Shuru Karein 🎙️', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text('8 log ek saath stage par baat kar sakte hain + listeners live sunenge', style: TextStyle(color: Colors.white60, fontSize: 12)),
            const SizedBox(height: 14),
            TextField(
              controller: _titleCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'Room ka Naam',
                labelStyle: const TextStyle(color: Colors.white70),
                hintText: 'e.g. Raat ki Shayari & Gupshup',
                hintStyle: const TextStyle(color: Colors.white38),
                fillColor: Colors.white.withValues(alpha: 0.08),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'Topic / Welcome message (Optional)',
                labelStyle: const TextStyle(color: Colors.white70),
                fillColor: Colors.white.withValues(alpha: 0.08),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _language,
                    dropdownColor: const Color(0xFF231A45),
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Bhasha',
                      labelStyle: const TextStyle(color: Colors.white70),
                      fillColor: Colors.white.withValues(alpha: 0.08),
                      isDense: true,
                    ),
                    items: AppTheme.languages
                        .where((l) => l['code'] != 'all')
                        .map((l) => DropdownMenuItem(value: l['code'], child: Text(l['native']!)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _language = v);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _topic,
                    dropdownColor: const Color(0xFF231A45),
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Category',
                      labelStyle: const TextStyle(color: Colors.white70),
                      fillColor: Colors.white.withValues(alpha: 0.08),
                      isDense: true,
                    ),
                    items: AppTheme.topics
                        .where((t) => t != 'All')
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _topic = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Text('Stage Theme', style: TextStyle(color: Colors.white70, fontSize: 12)),
            const SizedBox(height: 8),
            Row(
              children: ['midnight', 'saffron', 'violet', 'ocean'].map((key) {
                final sel = _themeKey == key;
                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: GestureDetector(
                    onTap: () => setState(() => _themeKey = key),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: AppTheme.roomGradient(key),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: sel ? AppTheme.accentGold : Colors.white24, width: sel ? 2.5 : 1),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _creating ? null : _create,
              icon: const Icon(Icons.mic_rounded),
              label: Text(_creating ? 'Starting...' : 'Go Live Now'),
            ),
          ],
        ),
      ),
    );
  }
}
