import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import '../theme.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  bool _claiming = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        context.read<AppState>().loadWallet();
        context.read<AppState>().loadGifts();
      }
    });
  }

  Future<void> _claim() async {
    setState(() => _claiming = true);
    try {
      final got = await context.read<AppState>().claimDailyBonus();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('+$got Coins mil gaye! 🎉')),
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _claiming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Coins & Gifts 🪙', style: TextStyle(fontWeight: FontWeight.w900))),
      body: RefreshIndicator(
        onRefresh: () async {
          await app.loadWallet();
          await app.loadGifts();
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF312E81), Color(0xFF7C3AED), Color(0xFFFF5722)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Aapke Coins', style: TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Text('🪙', style: TextStyle(fontSize: 32)),
                      const SizedBox(width: 8),
                      Text(
                        '${app.currentUser?.coins ?? 0}',
                        style: const TextStyle(color: Colors.white, fontSize: 38, fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: app.canClaimDaily ? AppTheme.accentGold : Colors.white24,
                      foregroundColor: app.canClaimDaily ? Colors.black87 : Colors.white70,
                    ),
                    onPressed: (!app.canClaimDaily || _claiming) ? null : _claim,
                    icon: Icon(app.canClaimDaily ? Icons.card_giftcard : Icons.check_circle_outline),
                    label: Text(
                      app.canClaimDaily ? 'Daily Bonus Claim (+${app.dailyBonusAmount} 🪙)' : 'Aaj ka Bonus Le Liya ✅',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            const Text('Gift Catalog', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text('Voice chat room mein speakers ko gifts bhejkar support karein!', style: TextStyle(color: AppTheme.textMuted, fontSize: 12.5)),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: app.gifts.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 0.95,
              ),
              itemBuilder: (_, idx) {
                final g = app.gifts[idx];
                return Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(g.emoji, style: const TextStyle(fontSize: 34)),
                      const SizedBox(height: 6),
                      Text(g.hindiName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      const SizedBox(height: 2),
                      Text('🪙 ${g.coinCost}', style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w800, fontSize: 12)),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 24),
            const Text('Recent Transactions', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            if (app.transactions.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: Text('Abhi koi transaction nahi hai', style: TextStyle(color: AppTheme.textMuted))),
                ),
              )
            else
              ...app.transactions.map((t) {
                final positive = t.amount >= 0;
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: (positive ? AppTheme.liveGreen : Colors.redAccent).withValues(alpha: 0.14),
                      child: Icon(
                        positive ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                        color: positive ? AppTheme.liveGreen : Colors.redAccent,
                        size: 20,
                      ),
                    ),
                    title: Text(t.description, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                    trailing: Text(
                      '${positive ? '+' : ''}${t.amount} 🪙',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        color: positive ? AppTheme.liveGreen : Colors.redAccent,
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
