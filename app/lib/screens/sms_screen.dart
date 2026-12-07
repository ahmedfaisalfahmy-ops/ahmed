import 'package:flutter/material.dart';

import '../sms.dart';
import '../sms_sync.dart';
import '../store.dart';
import 'common.dart';

class SmsScreen extends StatefulWidget {
  const SmsScreen({super.key});
  @override
  State<SmsScreen> createState() => _SmsScreenState();
}

class _SmsScreenState extends State<SmsScreen> {
  bool _loading = false;
  String? _msg;
  String _filter = 'all';

  Future<void> _turnOn(Store s) async {
    final ok = await SmsReader.requestPermission();
    if (!mounted) return;
    if (!ok) {
      setState(() => _msg = 'محتاج إذن قراءة الرسايل. ممكن تديه من الإعدادات ← التطبيقات ← الخزنة ← الأذونات ← الرسائل القصيرة.');
      await s.markSmsAsked();
      return;
    }
    await s.setSms(on: true);
    await _scan(s);
  }

  Future<void> _scan(Store s) async {
    setState(() {
      _loading = true;
      _msg = null;
    });
    final n = await SmsSync.run(s);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _msg = n == null ? 'معرفتش أقرا الرسايل. اتأكد إن الإذن متاح.' : (n == 0 ? 'مفيش رسايل جديدة.' : 'اتسجّل $n حركة جديدة.');
    });
  }

  String _ago(int ms) {
    if (ms == 0) return 'لسه';
    final d = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ms));
    if (d.inMinutes < 1) return 'دلوقتي';
    if (d.inHours < 1) return 'من ${d.inMinutes} دقيقة';
    if (d.inDays < 1) return 'من ${d.inHours} ساعة';
    return 'من ${d.inDays} يوم';
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final auto = s.txs.where((t) => t.auto).toList()..sort((a, b) => b.date.compareTo(a.date));
    final labels = <String>{for (final t in auto) t.label ?? ''}..remove('');
    final unsorted = auto.where((t) => t.jobId == null && t.cat == null).length;
    final shown = auto.where((t) => _filter == 'all' || (_filter == 'none' ? t.jobId == null && t.cat == null : t.label == _filter));

    return RefreshIndicator(
      onRefresh: () => _scan(s),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('اقرا الرسايل وسجّلها لوحدك', style: TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Text(s.smsOn ? 'آخر قراءة: ${_ago(s.lastScan)}' : 'مقفولة'),
                  value: s.smsOn,
                  onChanged: _loading ? null : (v) => v ? _turnOn(s) : s.setSms(on: false),
                ),
                Text(
                  'كل ما تفتح التطبيق، بيقرا رسايل البنوك وفودافون كاش واتصالات وأورنج وإنستاباي، '
                  'ويعرف لوحده هي استلام ولا إرسال ولا شراء ولا سحب، ومن أنهي حساب. '
                  'ولو الرسالة فيها الرصيد، بيظبط رصيد الحساب عليه.',
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                ),
                if (s.smsOn) ...[
                  const SizedBox(height: 10),
                  FilledButton.tonalIcon(
                    onPressed: _loading ? null : () => _scan(s),
                    icon: _loading
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.refresh),
                    label: const Text('اقرا دلوقتي'),
                  ),
                ],
                if (_msg != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_msg!)),
              ]),
            ),
          ),
          if (auto.isNotEmpty) ...[
            SectionTitle('اتسجّل من الرسايل (${auto.length})'),
            if (unsorted > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('$unsorted حركة مش متصنّفة. دوس على أي حركة وقول هي تبع أنهي شغلانة أو مصروف.',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
              ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final f in [('all', 'الكل'), if (unsorted > 0) ('none', 'مش متصنّفة'), ...labels.map((l) => (l, l))])
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      label: Text(f.$2),
                      selected: _filter == f.$1,
                      onSelected: (_) => setState(() => _filter = f.$1),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 8),
            Card(
              child: shown.isEmpty
                  ? const EmptyNote('مفيش حركات هنا.')
                  : Column(children: [for (final t in shown.take(200)) TxTile(t)]),
            ),
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text('الرسايل القديمة (قبل ما تشغّل القراءة) بتظهر في التقارير بس، ومش بتغيّر رصيدك.',
                  style: TextStyle(fontSize: 12)),
            ),
          ],
        ],
      ),
    );
  }
}
