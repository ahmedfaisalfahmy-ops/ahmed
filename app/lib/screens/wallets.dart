import 'package:flutter/material.dart';

import '../models.dart';
import '../money.dart';
import '../store.dart';
import 'common.dart';
import 'sheets.dart';

const _typeColor = {
  AccType.cash: Color(0xFF2E7D4F),
  AccType.wallet: Color(0xFFD7263D),
  AccType.bank: Color(0xFF1F5AA6),
  AccType.savings: Color(0xFF7A5230),
};
const _typeIcon = {
  AccType.cash: Icons.payments_outlined,
  AccType.wallet: Icons.phone_android,
  AccType.bank: Icons.account_balance,
  AccType.savings: Icons.savings_outlined,
};

class WalletsScreen extends StatelessWidget {
  const WalletsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final paidPct = s.creditDrawn == 0 ? 0.0 : (s.creditPaid / s.creditDrawn).clamp(0.0, 1.0);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
      children: [
        SectionTitle('أماكن الفلوس',
            trailing: TextButton.icon(
                onPressed: () => showAccountSheet(context), icon: const Icon(Icons.add), label: const Text('مكان جديد'))),
        Card(
          child: Column(children: [
            for (final a in s.accounts)
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: _typeColor[a.type]!.withValues(alpha: .14),
                  child: Icon(_typeIcon[a.type], color: _typeColor[a.type]),
                ),
                title: Text(a.name),
                subtitle: Text(a.smsKey == null ? accTypeLabel[a.type]! : '${accTypeLabel[a.type]} · بيتحدّث من الرسايل'),
                trailing: Text(fmt(a.bal), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                onTap: () => showAccountSheet(context, a),
              ),
            ListTile(
              leading: const CircleAvatar(backgroundColor: Color(0x24C9971C), child: Icon(Icons.diamond_outlined, color: Color(0xFFC9971C))),
              title: const Text('الدهب'),
              subtitle: Text(s.goldGrams == 0
                  ? 'دوس واكتب الجرامات وسعر الجرام'
                  : '${s.goldGrams} جرام × ${fmt(s.goldPrice)} للجرام'),
              trailing: Text(fmt(s.goldValue), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              onTap: () => showGoldSheet(context),
            ),
          ]),
        ),
        const Padding(
          padding: EdgeInsets.all(8),
          child: Text('دوس على أي مكان علشان تعدّل رصيده أو اسمه.', style: TextStyle(fontSize: 12)),
        ),
        const SectionTitle('عليك كام في الكريدت'),
        Card(
          child: InkWell(
            onTap: () => showCreditSheet(context),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.credit_card),
                  const SizedBox(width: 10),
                  const Expanded(child: Text('الكارت الائتماني', style: TextStyle(fontWeight: FontWeight.w700))),
                  Text(fmt(s.creditDue), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: kOut)),
                ]),
                const SizedBox(height: 10),
                LinearProgressIndicator(value: paidPct, minHeight: 8, borderRadius: BorderRadius.circular(4)),
                const SizedBox(height: 8),
                Text(
                  'اتسحب ${fmt(s.creditDrawn)} · سدّدت ${fmt(s.creditPaid)}${s.creditLimit > 0 ? ' · الحد ${fmt(s.creditLimit)}' : ''}',
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                ),
              ]),
            ),
          ),
        ),
      ],
    );
  }
}
