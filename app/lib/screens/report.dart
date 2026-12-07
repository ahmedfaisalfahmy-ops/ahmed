import 'package:flutter/material.dart';

import '../models.dart';
import '../money.dart';
import '../store.dart';
import 'common.dart';
import 'sheets.dart';

const _months = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});
  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  String _filter = 'all'; // all | me | jobId

  void _shift(int d) => setState(() => _month = DateTime(_month.year, _month.month + d));

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final inMonth = s.txs.where((t) => t.date.year == _month.year && t.date.month == _month.month).toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    final jobRows = [
      for (final j in s.jobs)
        () {
          final t = inMonth.where((x) => x.jobId == j.id);
          final i = t.where((x) => x.kind == TxKind.income).fold(0, (a, x) => a + x.amt);
          final o = t.where((x) => x.kind == TxKind.expense).fold(0, (a, x) => a + x.amt);
          return (j, i, o);
        }(),
    ];
    final personal = <String, int>{};
    for (final t in inMonth) {
      if (t.jobId == null && t.kind == TxKind.expense) {
        final k = t.cat ?? 'مش متصنّفة';
        personal[k] = (personal[k] ?? 0) + t.amt;
      }
    }
    final personalIncome =
        inMonth.where((t) => t.jobId == null && t.kind == TxKind.income).fold(0, (a, t) => a + t.amt);
    final cats = personal.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final maxCat = cats.isEmpty ? 1 : cats.first.value;
    final profit = jobRows.fold(0, (a, r) => a + r.$2 - r.$3);
    final persT = personal.values.fold(0, (a, v) => a + v);
    final net = profit + personalIncome - persT;

    final list = inMonth.where((t) => _filter == 'all'
        ? true
        : _filter == 'me'
            ? t.jobId == null
            : t.jobId == _filter);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
      children: [
        Row(children: [
          IconButton(onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_right), tooltip: 'الشهر اللي فات'),
          Expanded(
            child: Text('${_months[_month.month - 1]} ${_month.year}',
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ),
          IconButton(onPressed: () => _shift(1), icon: const Icon(Icons.chevron_left), tooltip: 'الشهر الجاي'),
        ]),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(20)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('صافي أرباحك بعد كل المصاريف', style: TextStyle(color: cs.onPrimaryContainer)),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(fmt(net),
                  style: TextStyle(fontSize: 38, fontWeight: FontWeight.w900, color: net >= 0 ? cs.onPrimaryContainer : kOut)),
            ),
            const SizedBox(height: 6),
            Text('أرباح الشغلانات ${fmt(profit)} · مصاريفك الشخصية ${fmt(persT)}'
                '${personalIncome > 0 ? ' · دخل تاني ${fmt(personalIncome)}' : ''}',
                style: TextStyle(color: cs.onPrimaryContainer, fontSize: 13)),
          ]),
        ),
        SectionTitle('أرباح كل شغلانة',
            trailing: TextButton.icon(
                onPressed: () => showJobSheet(context), icon: const Icon(Icons.add), label: const Text('شغلانة'))),
        Card(
          child: Column(children: [
            for (final r in jobRows)
              ListTile(
                onLongPress: () => showJobSheet(context, r.$1),
                title: Text(r.$1.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('دخل ${fmt(r.$2)} · صرف ${fmt(r.$3)}'),
                trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(fmt(r.$2 - r.$3),
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: r.$2 - r.$3 >= 0 ? kIn : kOut)),
                  const Text('كسب', style: TextStyle(fontSize: 11)),
                ]),
              ),
          ]),
        ),
        const SectionTitle('مصاريفك الشخصية'),
        Card(
          child: cats.isEmpty
              ? const EmptyNote('مفيش مصاريف شخصية الشهر ده.')
              : Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(children: [
                    for (final c in cats)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Expanded(child: Text(c.key, style: const TextStyle(fontWeight: FontWeight.w700))),
                            Text(fmt(c.value), style: const TextStyle(fontWeight: FontWeight.w800)),
                          ]),
                          const SizedBox(height: 4),
                          LinearProgressIndicator(value: c.value / maxCat, minHeight: 7, borderRadius: BorderRadius.circular(4)),
                        ]),
                      ),
                  ]),
                ),
        ),
        const SectionTitle('حركات الشهر'),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final f in [('all', 'الكل'), ...s.jobs.map((j) => (j.id, j.name)), ('me', 'شخصي')])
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
          child: list.isEmpty
              ? const EmptyNote('مفيش حركات هنا.')
              : Column(children: [for (final t in list) TxTile(t)]),
        ),
      ],
    );
  }
}
