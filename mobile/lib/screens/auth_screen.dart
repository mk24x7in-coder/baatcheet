import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import '../theme.dart';
import '../widgets/common_widgets.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isLogin = true;
  String _selectedLang = 'hi';
  final _usernameCtrl = TextEditingController();
  final _displayNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _displayNameCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final app = context.read<AppState>();
    setState(() => _error = null);
    try {
      if (_isLogin) {
        await app.login(_usernameCtrl.text.trim(), _passwordCtrl.text);
      } else {
        await app.register(
          username: _usernameCtrl.text.trim(),
          displayName: _displayNameCtrl.text.trim(),
          password: _passwordCtrl.text,
          language: _selectedLang,
          phone: _phoneCtrl.text.trim(),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _demoLogin(String username) async {
    final app = context.read<AppState>();
    setState(() => _error = null);
    try {
      await app.demoLogin(username: username);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF1A1038), Color(0xFF2D1658), Color(0xFFFF5722)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            stops: [0.0, 0.55, 1.0],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton.icon(
                        onPressed: () => showServerConfigDialog(context, app.serverUrl, app.setServerUrl),
                        icon: const Icon(Icons.dns_outlined, color: Colors.white70, size: 18),
                        label: const Text('Server', style: TextStyle(color: Colors.white70)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Container(
                      width: 78,
                      height: 78,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFFFF8A3D), Color(0xFFFF3D5A)]),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 18, offset: const Offset(0, 8)),
                        ],
                      ),
                      child: const Icon(Icons.mic_external_on_rounded, color: Colors.white, size: 42),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'BaatCheet • बातचीत',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: -0.5),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Apni bhasha mein dosti, shayari aur live voice adda 🎤',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 20, offset: const Offset(0, 10)),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TextButton(
                                style: TextButton.styleFrom(
                                  backgroundColor: _isLogin ? AppTheme.primary.withValues(alpha: 0.12) : Colors.transparent,
                                  foregroundColor: _isLogin ? AppTheme.primary : AppTheme.textMuted,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                onPressed: () => setState(() => _isLogin = true),
                                child: const Text('Login', style: TextStyle(fontWeight: FontWeight.w700)),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextButton(
                                style: TextButton.styleFrom(
                                  backgroundColor: !_isLogin ? AppTheme.primary.withValues(alpha: 0.12) : Colors.transparent,
                                  foregroundColor: !_isLogin ? AppTheme.primary : AppTheme.textMuted,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                onPressed: () => setState(() => _isLogin = false),
                                child: const Text('Sign Up', style: TextStyle(fontWeight: FontWeight.w700)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _usernameCtrl,
                          decoration: InputDecoration(
                            labelText: _isLogin ? 'Username ya Phone' : 'Username (e.g. rahul_07)',
                            prefixIcon: const Icon(Icons.person_outline),
                          ),
                        ),
                        if (!_isLogin) ...[
                          const SizedBox(height: 12),
                          TextField(
                            controller: _displayNameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Aapka Naam',
                              prefixIcon: Icon(Icons.badge_outlined),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Mobile Number (Optional)',
                              prefixIcon: Icon(Icons.phone_outlined),
                            ),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue: _selectedLang,
                            decoration: const InputDecoration(
                              labelText: 'Pasandida Bhasha',
                              prefixIcon: Icon(Icons.translate),
                            ),
                            items: AppTheme.languages
                                .where((l) => l['code'] != 'all')
                                .map((l) => DropdownMenuItem(value: l['code'], child: Text('${l['native']} (${l['name']})')))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _selectedLang = v);
                            },
                          ),
                        ],
                        const SizedBox(height: 12),
                        TextField(
                          controller: _passwordCtrl,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'Password',
                            prefixIcon: Icon(Icons.lock_outline),
                          ),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 10),
                          Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 13, fontWeight: FontWeight.w600)),
                        ],
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: app.isLoading ? null : _submit,
                          child: app.isLoading
                              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : Text(_isLogin ? 'Shuru Karein' : 'Account Banayein (+500 🪙)'),
                        ),
                        if (app.isLoading) ...[
                          const SizedBox(height: 8),
                          const Text(
                            'Server connect ho raha hai... (pehli baar ~50 sec lag sakte hain)',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppTheme.textMuted, fontSize: 11.5),
                          ),
                        ],
                        const SizedBox(height: 14),
                        const Row(
                          children: [
                            Expanded(child: Divider()),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 10),
                              child: Text('Ya quick try karein', style: TextStyle(color: AppTheme.textMuted, fontSize: 12)),
                            ),
                            Expanded(child: Divider()),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            ActionChip(
                              avatar: const Text('🎤'),
                              label: const Text('Aarav (Host)'),
                              onPressed: app.isLoading ? null : () => _demoLogin('aarav_shayari'),
                            ),
                            ActionChip(
                              avatar: const Text('☕'),
                              label: const Text('Priya'),
                              onPressed: app.isLoading ? null : () => _demoLogin('priya_kavyitri'),
                            ),
                            ActionChip(
                              avatar: const Text('🎶'),
                              label: const Text('Rohan'),
                              onPressed: app.isLoading ? null : () => _demoLogin('rohan_punjab'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Connected to: ${app.serverUrl}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white60, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
