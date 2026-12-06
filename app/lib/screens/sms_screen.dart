import 'package:flutter/material.dart';

import '../models.dart';
import '../money.dart';
import '../sms.dart';
import '../store.dart';
import 'common.dart';
import 'sheets.dart';

class SmsScreen extends StatefulWidget {
  const SmsScreen({super.key});
  @override
  State<SmsScreen> createState() => _SmsScreenState();
}

class _SmsScreenState extends State<SmsScreen> {
  List<(SmsMsg, ParsedSms)>? _items;
  bool _loading = false;
  String? _error;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final ok = await SmsReader.requestPermission();
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _loading = false;
        _error = 'محتاج إذن قراءة الرسايل علشان أطلّع حركات البنك والمحافظ. ممكن تديه من الإعدادات ← التطبيقات ← الخزنة ← الأذونات.';
      });
      return;
    }
    try {
      final msgs = await SmsReader.inbox();
      final out = <(SmsMsg, ParsedSms)>[];
      for (final m in msgs) {
        final p = parseSms(m.body);
        if (p != null) out.add((m, p));
      }
      if (mounted) setState(() => _items = out);
    } on Exception catch (e) {
      debugPrint('khazna sms: $e');
      if (mounted) setState(() => _error = 'معرفتش أقرا الرسايل. جرّب تاني.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final pending = (_items ?? const []).where((e) => !s.handledSms.contains(e.$1.key)).toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          Text('الخزنة بيقرا رسايل البنك وفودافون كاش وإنستاباي، ويطلّع المبلغ لوحده. إنت بس تختار هي تبع إيه.',
              style: TextStyle(color: cs.onSurfaceVariant)),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _loading ? null : _load,
            icon: _loading
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh),
            label: Text(_items == null ? 'اقرا رسايل آخر شهرين' : 'حدّث'),
          ),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: kOut))),
          if (_items != null && pending.isEmpty)
            const Padding(padding: EdgeInsets.only(top: 20), child: Text('مفيش رسايل جديدة محتاجة تتسجل.')),
          for (final (m, p) in pending)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(m.address, style: const TextStyle(fontWeight: FontWeight.w800))),
                      Text(dateLabel(m.date), style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                    ]),
                    const SizedBox(height: 6),
                    Text(m.body, style: const TextStyle(fontSize: 14)),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                        child: Text('${p.income ? 'داخل' : 'طالع'} ${fmt(p.amount)} جنيه',
                            style: TextStyle(fontWeight: FontWeight.w900, color: p.income ? kIn : kOut)),
                      ),
                      TextButton(onPressed: () => s.skipSms(m.key), child: const Text('تجاهل')),
                      const SizedBox(width: 4),
                      FilledButton(
                        onPressed: () => showTxSheet(
                          context,
                          kind: p.income ? TxKind.income : TxKind.expense,
                          amount: p.amount,
                          accId: _guessAccount(s, m),
                          note: m.address,
                          smsKey: m.key,
                        ),
                        child: const Text('تبع إيه؟'),
                      ),
                    ]),
                  ]),
                ),
              ),
            ),
        ],
      ),
    );
  }

  String? _guessAccount(Store s, SmsMsg m) {
    final a = m.address.toLowerCase();
    final b = m.body.toLowerCase();
    AccType? t;
    String? hint;
    if (a.contains('vf') || a.contains('vodafone') || b.contains('فودافون')) {
      hint = 'فودافون';
      t = AccType.wallet;
    } else if (a.contains('insta') || b.contains('instapay') || b.contains('انستاباي') || b.contains('إنستاباي')) {
      hint = 'إنستا';
      t = AccType.wallet;
    } else {
      t = AccType.bank;
    }
    for (final acc in s.accounts) {
      if (hint != null && acc.name.contains(hint)) return acc.id;
    }
    for (final acc in s.accounts) {
      if (acc.type == t) return acc.id;
    }
    return null;
  }
}
