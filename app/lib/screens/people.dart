import 'package:flutter/material.dart';

import '../models.dart';
import '../money.dart';
import '../store.dart';
import 'common.dart';
import 'sheets.dart';

class PeopleScreen extends StatelessWidget {
  const PeopleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final mine = s.people.where((p) => p.owesMe).toList();
    final theirs = s.people.where((p) => !p.owesMe).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      children: [
        Row(children: [
          Expanded(child: StatBox(label: 'ليك برا', value: s.receivable, color: kIn)),
          const SizedBox(width: 10),
          Expanded(child: StatBox(label: 'عليك', value: s.payable, color: kOut)),
        ]),
        SectionTitle('ليك عند الناس',
            trailing: TextButton.icon(
                onPressed: () => showNewPersonSheet(context), icon: const Icon(Icons.person_add_alt), label: const Text('ضيف'))),
        Card(child: mine.isEmpty ? const EmptyNote('مفيش حد عليه فلوس ليك.') : Column(children: [for (final p in mine) _PersonTile(p)])),
        const SectionTitle('عليك للناس'),
        Card(child: theirs.isEmpty ? const EmptyNote('مش عليك فلوس لحد.') : Column(children: [for (final p in theirs) _PersonTile(p)])),
      ],
    );
  }
}

class _PersonTile extends StatelessWidget {
  const _PersonTile(this.p);
  final Person p;
  @override
  Widget build(BuildContext context) {
    final c = p.owesMe ? kIn : kOut;
    final cs = Theme.of(context).colorScheme;
    final done = p.remaining <= 0;
    return ListTile(
      onTap: () => showPersonSheet(context, p),
      leading: CircleAvatar(
        backgroundColor: c.withValues(alpha: .14),
        child: Text(p.name.isEmpty ? '?' : p.name.characters.first, style: TextStyle(color: c, fontWeight: FontWeight.w800)),
      ),
      title: Text(p.name),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${p.owesMe ? 'المفروض يدفع' : 'المفروض تدفع'} ${fmt(p.total)} · اتدفع ${fmt(p.paid)}',
            style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 4),
        LinearProgressIndicator(
          value: p.total == 0 ? 0 : (p.paid / p.total).clamp(0.0, 1.0),
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
        ),
      ]),
      trailing: Text(done ? 'خلصان' : fmt(p.remaining),
          style: TextStyle(fontWeight: FontWeight.w800, color: done ? cs.onSurfaceVariant : c, fontSize: 15)),
    );
  }
}
