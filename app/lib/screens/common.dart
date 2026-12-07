import 'package:flutter/material.dart';

import '../models.dart';
import '../money.dart';
import '../store.dart';
import 'sheets.dart';

const kIn = Color(0xFF138A5E);
const kOut = Color(0xFFC0392B);

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(4, 20, 4, 8),
      child: Row(children: [
        Expanded(child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

class StatBox extends StatelessWidget {
  const StatBox({super.key, required this.label, required this.value, this.color});
  final String label;
  final int value;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(fmt(value), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color)),
        ),
      ]),
    );
  }
}

class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(16),
        child: Text(text, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      );
}

String dateLabel(DateTime d) => '${d.day}/${d.month}';

/// One transaction row; tap to classify, long-press deletes with Undo.
class TxTile extends StatelessWidget {
  const TxTile(this.t, {super.key});
  final Tx t;
  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final acc = store.account(t.accId)?.name ?? '—';
    String tag;
    IconData icon;
    Color color;
    String sign;
    switch (t.kind) {
      case TxKind.income:
        tag = store.job(t.jobId)?.name ?? t.cat ?? (t.auto ? 'مش متصنّفة' : 'دخل');
        icon = Icons.south_west;
        color = kIn;
        sign = '+';
      case TxKind.expense:
        tag = store.job(t.jobId)?.name ?? t.cat ?? (t.auto ? 'مش متصنّفة' : 'مصروف');
        icon = Icons.north_east;
        color = kOut;
        sign = '-';
      case TxKind.transfer:
        tag = 'تحويل إلى ${store.account(t.toAccId)?.name ?? '—'}';
        icon = Icons.swap_horiz;
        color = Theme.of(context).colorScheme.onSurfaceVariant;
        sign = '';
    }
    return ListTile(
      leading: CircleAvatar(backgroundColor: color.withValues(alpha: .14), child: Icon(icon, color: color, size: 20)),
      title: Text(
        [if (t.label != null) t.label!, if (t.note.isNotEmpty) t.note].join(' · ').ifEmpty(tag),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text('$tag · $acc · ${dateLabel(t.date)}${t.noBal ? ' · قديمة' : ''}',
          maxLines: 1, overflow: TextOverflow.ellipsis),
      onTap: t.kind == TxKind.transfer ? null : () => showRetagSheet(context, t),
      trailing: Text('$sign${fmt(t.amt)}', style: TextStyle(fontWeight: FontWeight.w800, color: color, fontSize: 15)),
      onLongPress: () async {
        final messenger = ScaffoldMessenger.of(context);
        await store.deleteTx(t);
        messenger.showSnackBar(SnackBar(
          content: const Text('اتمسحت الحركة'),
          action: SnackBarAction(label: 'رجّعها', onPressed: () => store.restoreTx(t)),
        ));
      },
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}
