import 'package:flutter/material.dart';

import '../models.dart';
import '../money.dart';
import '../store.dart';
import 'common.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final recent = [...s.txs]..sort((a, b) => b.date.compareTo(a.date));
    final parts = <(String, int, Color)>[
      ('معاك', s.onHand, const Color(0xFF0F5C4A)),
      ('محوّش', s.savings, const Color(0xFF7A5230)),
      ('دهب', s.goldValue, const Color(0xFFC9971C)),
      ('ليك برا', s.receivable, const Color(0xFF3E8ED0)),
    ];
    final total = parts.fold(0, (a, p) => a + (p.$2 > 0 ? p.$2 : 0));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
      children: [
        const _NetCard(),
        if (total > 0) ...[
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 12,
              child: Row(children: [
                for (final p in parts)
                  if (p.$2 > 0) Expanded(flex: (p.$2 * 1000 ~/ total).clamp(1, 1000).toInt(), child: ColoredBox(color: p.$3)),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 14, runSpacing: 4, children: [
            for (final p in parts)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 10, height: 10, decoration: BoxDecoration(color: p.$3, borderRadius: BorderRadius.circular(3))),
                const SizedBox(width: 5),
                Text('${p.$1} ${total == 0 ? 0 : (p.$2.clamp(0, total) * 100 ~/ total)}٪', style: const TextStyle(fontSize: 13)),
              ]),
          ]),
        ],
        const SectionTitle('معاك كام حاليًا'),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.3,
          children: [
            StatBox(label: 'كاش', value: s.sumOf(AccType.cash)),
            StatBox(label: 'محافظ', value: s.sumOf(AccType.wallet)),
            StatBox(label: 'بنك', value: s.sumOf(AccType.bank)),
            StatBox(label: 'تحت البلاطة', value: s.savings),
          ],
        ),
        const SectionTitle('آخر الحركات'),
        Card(
          child: recent.isEmpty
              ? const EmptyNote('لسه مفيش حركات. ابدأ اكتب رصيدك في «فلوسي»، وبعدها سجّل اللي بيدخل واللي بيطلع من زرار «سجّل حركة».')
              : Column(children: [for (final t in recent.take(8)) TxTile(t)]),
        ),
        if (recent.isNotEmpty)
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text('دوسة طويلة على أي حركة تمسحها.', style: TextStyle(fontSize: 12)),
          ),
      ],
    );
  }
}

class _NetCard extends StatelessWidget {
  const _NetCard();

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    const white = Colors.white;
    Widget row(String l, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(children: [
            Expanded(child: Text(l, style: const TextStyle(color: white, fontSize: 14))),
            Text(v, style: const TextStyle(color: white, fontWeight: FontWeight.w800, fontSize: 14)),
          ]),
        );
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [Color(0xFF0F5C4A), Color(0xFF0A3F33)],
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('لو حصّلت كل اللي برا، وسدّدت كل اللي عليك والكريدت… هيفضل معاك',
            style: TextStyle(color: Color(0xE6FFFFFF), fontSize: 14)),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text.rich(TextSpan(children: [
            TextSpan(
                text: fmt(s.net),
                style: const TextStyle(color: white, fontSize: 44, fontWeight: FontWeight.w900, height: 1.1)),
            const TextSpan(text: '  جنيه', style: TextStyle(color: Color(0xCCFFFFFF), fontSize: 18)),
          ])),
        ),
        const Divider(color: Color(0x40FFFFFF), height: 22),
        row('معاك دلوقتي (كاش ومحافظ وبنك)', fmt(s.onHand)),
        row('محوّش + دهب', fmt(s.savings + s.goldValue)),
        row('ليك برا', '+ ${fmt(s.receivable)}'),
        row('عليك للناس', '- ${fmt(s.payable)}'),
        row('عليك في الكريدت', '- ${fmt(s.creditDue)}'),
      ]),
    );
  }
}
