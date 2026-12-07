import 'package:flutter/material.dart';

import '../models.dart';
import '../money.dart';
import '../store.dart';

Future<void> _sheet(BuildContext context, Widget child) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: EdgeInsetsDirectional.fromSTEB(20, 0, 20, MediaQuery.viewInsetsOf(ctx).bottom + 20),
        child: SingleChildScrollView(child: child),
      ),
    );

class _Title extends StatelessWidget {
  const _Title(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Text(text, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
      );
}

class _MoneyField extends StatelessWidget {
  const _MoneyField(this.c, {this.label = 'المبلغ', this.autofocus = true});
  final TextEditingController c;
  final String label;
  final bool autofocus;
  @override
  Widget build(BuildContext context) => TextFormField(
        controller: c,
        autofocus: autofocus,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label, suffixText: 'جنيه'),
        validator: (v) {
          final p = parseMoney(v ?? '');
          if (p == null || p <= 0) return 'اكتب مبلغ صحيح';
          return null;
        },
      );
}

class _Actions extends StatelessWidget {
  const _Actions({required this.onSave, this.label = 'سجّل'});
  final VoidCallback onSave;
  final String label;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء'))),
          const SizedBox(width: 10),
          Expanded(flex: 2, child: FilledButton(onPressed: onSave, child: Text(label))),
        ]),
      );
}

const _gap = SizedBox(height: 12);

// ------------------------------------------------------------------ transaction
Future<void> showTxSheet(BuildContext context,
        {TxKind kind = TxKind.expense, int? amount, String? accId, String note = '', String? smsKey}) =>
    _sheet(context, _TxForm(kind: kind, amount: amount, accId: accId, note: note, smsKey: smsKey));

class _TxForm extends StatefulWidget {
  const _TxForm({required this.kind, this.amount, this.accId, this.note = '', this.smsKey});
  final TxKind kind;
  final int? amount;
  final String? accId;
  final String note;
  final String? smsKey;
  @override
  State<_TxForm> createState() => _TxFormState();
}

class _TxFormState extends State<_TxForm> {
  final _form = GlobalKey<FormState>();
  late final _amt = TextEditingController(text: widget.amount == null ? '' : toInput(widget.amount!));
  late final _note = TextEditingController(text: widget.note);
  late TxKind _kind = widget.kind;
  String? _acc, _to, _tag;
  DateTime _date = DateTime.now();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = StoreScope.read(context);
    _acc ??= widget.accId ?? (s.accounts.isEmpty ? null : s.accounts.first.id);
    _tag ??= s.jobs.isEmpty ? 'c:${kCats.first}' : 'j:${s.jobs.first.id}';
  }

  @override
  void dispose() {
    _amt.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final s = StoreScope.read(context);
    final nav = Navigator.of(context);
    final tag = _tag ?? '';
    final isJob = tag.startsWith('j:');
    await s.addTx(
      kind: _kind,
      amt: parseMoney(_amt.text)!,
      accId: _acc!,
      toAccId: _kind == TxKind.transfer ? _to : null,
      jobId: _kind != TxKind.transfer && isJob ? tag.substring(2) : null,
      cat: _kind != TxKind.transfer && !isJob ? tag.substring(2) : null,
      note: _note.text.trim(),
      date: _date,
      smsKey: widget.smsKey,
    );
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final accItems = [for (final a in s.accounts) DropdownMenuItem(value: a.id, child: Text(a.name))];
    final tagItems = [
      for (final j in s.jobs) DropdownMenuItem(value: 'j:${j.id}', child: Text('شغلانة: ${j.name}')),
      for (final c in kCats) DropdownMenuItem(value: 'c:$c', child: Text('شخصي: $c')),
    ];
    if (s.accounts.isEmpty) return const Padding(padding: EdgeInsets.all(20), child: Text('ضيف مكان للفلوس الأول من «فلوسي».'));
    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Title(widget.smsKey != null ? 'الرسالة دي تبع إيه؟' : 'سجّل حركة'),
        SegmentedButton<TxKind>(
          segments: const [
            ButtonSegment(value: TxKind.expense, label: Text('طالع')),
            ButtonSegment(value: TxKind.income, label: Text('داخل')),
            ButtonSegment(value: TxKind.transfer, label: Text('تحويل')),
          ],
          selected: {_kind},
          onSelectionChanged: (v) => setState(() => _kind = v.first),
        ),
        _gap,
        _MoneyField(_amt, autofocus: widget.amount == null),
        _gap,
        DropdownButtonFormField<String>(
          value: _acc,
          items: accItems,
          decoration: InputDecoration(labelText: _kind == TxKind.income ? 'دخل فين' : 'من فين'),
          onChanged: (v) => setState(() => _acc = v),
        ),
        _gap,
        if (_kind == TxKind.transfer)
          DropdownButtonFormField<String>(
            value: _to,
            items: accItems,
            decoration: const InputDecoration(labelText: 'راح فين'),
            validator: (v) => v == null || v == _acc ? 'اختار مكان تاني' : null,
            onChanged: (v) => setState(() => _to = v),
          )
        else
          DropdownButtonFormField<String>(
            value: _tag,
            items: tagItems,
            decoration: const InputDecoration(labelText: 'تبع إيه'),
            onChanged: (v) => setState(() => _tag = v),
          ),
        _gap,
        TextFormField(controller: _note, decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)')),
        _gap,
        OutlinedButton.icon(
          icon: const Icon(Icons.event),
          label: Text('التاريخ: ${_date.day}/${_date.month}/${_date.year}'),
          onPressed: () async {
            final d = await showDatePicker(
              context: context,
              initialDate: _date,
              firstDate: DateTime(2020),
              lastDate: DateTime.now().add(const Duration(days: 365)),
            );
            if (d != null && mounted) setState(() => _date = d);
          },
        ),
        _Actions(onSave: _save),
      ]),
    );
  }
}

// ------------------------------------------------------------------ account
Future<void> showAccountSheet(BuildContext context, [Account? a]) => _sheet(context, _AccountForm(a));

class _AccountForm extends StatefulWidget {
  const _AccountForm(this.a);
  final Account? a;
  @override
  State<_AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends State<_AccountForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.a?.name ?? '');
  late final _bal = TextEditingController(text: widget.a == null ? '' : toInput(widget.a!.bal));
  late AccType _type = widget.a?.type ?? AccType.cash;

  @override
  void dispose() {
    _name.dispose();
    _bal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.a;
    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Title(a == null ? 'مكان جديد للفلوس' : 'عدّل ${a.name}'),
        TextFormField(
          controller: _name,
          decoration: const InputDecoration(labelText: 'الاسم', hintText: 'مثلًا: بنك مصر'),
          validator: (v) => (v ?? '').trim().isEmpty ? 'اكتب اسم' : null,
        ),
        _gap,
        DropdownButtonFormField<AccType>(
          value: _type,
          decoration: const InputDecoration(labelText: 'النوع'),
          items: [for (final t in AccType.values) DropdownMenuItem(value: t, child: Text(accTypeLabel[t]!))],
          onChanged: (v) => setState(() => _type = v ?? _type),
        ),
        _gap,
        TextFormField(
          controller: _bal,
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          decoration: const InputDecoration(labelText: 'اللي فيه دلوقتي', suffixText: 'جنيه'),
          validator: (v) => parseMoney(v ?? '') == null ? 'اكتب رقم' : null,
        ),
        _Actions(
          label: 'احفظ',
          onSave: () async {
            if (!_form.currentState!.validate()) return;
            final nav = Navigator.of(context);
            await StoreScope.read(context)
                .saveAccount(existing: a, name: _name.text.trim(), type: _type, bal: parseMoney(_bal.text)!);
            nav.pop();
          },
        ),
        if (a != null)
          TextButton(
            onPressed: () async {
              final nav = Navigator.of(context);
              await StoreScope.read(context).deleteAccount(a);
              nav.pop();
            },
            child: const Text('امسح المكان ده', style: TextStyle(color: Colors.red)),
          ),
      ]),
    );
  }
}

// ------------------------------------------------------------------ gold
Future<void> showGoldSheet(BuildContext context) => _sheet(context, const _GoldForm());

class _GoldForm extends StatefulWidget {
  const _GoldForm();
  @override
  State<_GoldForm> createState() => _GoldFormState();
}

class _GoldFormState extends State<_GoldForm> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _g, _p;

  @override
  void initState() {
    super.initState();
    final s = StoreScope.read(context);
    _g = TextEditingController(text: s.goldGrams == 0 ? '' : s.goldGrams.toString());
    _p = TextEditingController(text: s.goldPrice == 0 ? '' : toInput(s.goldPrice));
  }

  @override
  void dispose() {
    _g.dispose();
    _p.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Title('الدهب'),
          TextFormField(
            controller: _g,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'كام جرام', suffixText: 'جرام'),
            validator: (v) => double.tryParse(normDigits(v ?? '')) == null ? 'اكتب رقم' : null,
          ),
          _gap,
          _MoneyField(_p, label: 'سعر الجرام النهارده', autofocus: false),
          _Actions(
            label: 'احفظ',
            onSave: () async {
              if (!_form.currentState!.validate()) return;
              final nav = Navigator.of(context);
              await StoreScope.read(context).setGold(double.parse(normDigits(_g.text)), parseMoney(_p.text)!);
              nav.pop();
            },
          ),
        ]),
      );
}

// ------------------------------------------------------------------ credit
Future<void> showCreditSheet(BuildContext context) => _sheet(context, const _CreditForm());

enum _CreditOp { pay, draw, limit }

class _CreditForm extends StatefulWidget {
  const _CreditForm();
  @override
  State<_CreditForm> createState() => _CreditFormState();
}

class _CreditFormState extends State<_CreditForm> {
  final _form = GlobalKey<FormState>();
  final _amt = TextEditingController();
  _CreditOp _op = _CreditOp.pay;
  String? _acc;

  @override
  void dispose() {
    _amt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    _acc ??= s.accounts.isEmpty ? null : s.accounts.first.id;
    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const _Title('الكارت الائتماني'),
        SegmentedButton<_CreditOp>(
          segments: const [
            ButtonSegment(value: _CreditOp.pay, label: Text('سدّدت')),
            ButtonSegment(value: _CreditOp.draw, label: Text('سحبت')),
            ButtonSegment(value: _CreditOp.limit, label: Text('الحد')),
          ],
          selected: {_op},
          onSelectionChanged: (v) => setState(() => _op = v.first),
        ),
        _gap,
        _MoneyField(_amt, label: _op == _CreditOp.limit ? 'حد الكارت' : 'المبلغ'),
        if (_op == _CreditOp.pay) ...[
          _gap,
          DropdownButtonFormField<String>(
            value: _acc,
            decoration: const InputDecoration(labelText: 'سدّدت من'),
            items: [for (final a in s.accounts) DropdownMenuItem(value: a.id, child: Text(a.name))],
            onChanged: (v) => setState(() => _acc = v),
          ),
        ],
        _Actions(onSave: () async {
          if (!_form.currentState!.validate()) return;
          final nav = Navigator.of(context);
          final v = parseMoney(_amt.text)!;
          switch (_op) {
            case _CreditOp.pay:
              await s.creditPay(v, _acc ?? '');
            case _CreditOp.draw:
              await s.creditDraw(v);
            case _CreditOp.limit:
              await s.setCreditLimit(v);
          }
          nav.pop();
        }),
      ]),
    );
  }
}

// ------------------------------------------------------------------ people
Future<void> showNewPersonSheet(BuildContext context) => _sheet(context, const _NewPersonForm());

class _NewPersonForm extends StatefulWidget {
  const _NewPersonForm();
  @override
  State<_NewPersonForm> createState() => _NewPersonFormState();
}

class _NewPersonFormState extends State<_NewPersonForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _amt = TextEditingController();
  bool _owesMe = true;

  @override
  void dispose() {
    _name.dispose();
    _amt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Title('شخص أو عميل جديد'),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('ليا عنده')),
              ButtonSegment(value: false, label: Text('عليا له')),
            ],
            selected: {_owesMe},
            onSelectionChanged: (v) => setState(() => _owesMe = v.first),
          ),
          _gap,
          TextFormField(
            controller: _name,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'الاسم'),
            validator: (v) => (v ?? '').trim().isEmpty ? 'اكتب اسم' : null,
          ),
          _gap,
          _MoneyField(_amt, autofocus: false),
          _Actions(
            label: 'ضيف',
            onSave: () async {
              if (!_form.currentState!.validate()) return;
              final nav = Navigator.of(context);
              await StoreScope.read(context).addPerson(_name.text.trim(), _owesMe, parseMoney(_amt.text)!);
              nav.pop();
            },
          ),
        ]),
      );
}

Future<void> showPersonSheet(BuildContext context, Person p) => _sheet(context, _PersonForm(p));

class _PersonForm extends StatefulWidget {
  const _PersonForm(this.p);
  final Person p;
  @override
  State<_PersonForm> createState() => _PersonFormState();
}

class _PersonFormState extends State<_PersonForm> {
  final _form = GlobalKey<FormState>();
  final _amt = TextEditingController();
  bool _pay = true;
  String? _acc = '';

  @override
  void dispose() {
    _amt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final p = widget.p;
    final cs = Theme.of(context).colorScheme;
    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Title(p.name),
        Text(
          '${p.owesMe ? 'المفروض يدفعلك' : 'المفروض تدفعله'} ${fmt(p.total)} · اتدفع ${fmt(p.paid)} · باقي ${fmt(p.remaining)}',
          style: TextStyle(color: cs.onSurfaceVariant),
        ),
        _gap,
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: true, label: Text(p.owesMe ? 'دفعلي' : 'دفعتله')),
            ButtonSegment(value: false, label: Text(p.owesMe ? 'سلّفته تاني' : 'استلفت تاني')),
          ],
          selected: {_pay},
          onSelectionChanged: (v) => setState(() => _pay = v.first),
        ),
        _gap,
        _MoneyField(_amt),
        _gap,
        DropdownButtonFormField<String>(
          value: _acc,
          decoration: const InputDecoration(labelText: 'الفلوس دخلت / طلعت من'),
          items: [
            const DropdownMenuItem(value: '', child: Text('مش من حساباتي')),
            for (final a in s.accounts) DropdownMenuItem(value: a.id, child: Text(a.name)),
          ],
          onChanged: (v) => setState(() => _acc = v),
        ),
        _Actions(onSave: () async {
          if (!_form.currentState!.validate()) return;
          final nav = Navigator.of(context);
          final v = parseMoney(_amt.text)!;
          final acc = (_acc ?? '').isEmpty ? null : _acc;
          if (_pay) {
            await s.personPay(p, v, acc);
          } else {
            await s.personAdd(p, v, acc);
          }
          nav.pop();
        }),
        TextButton(
          onPressed: () async {
            final nav = Navigator.of(context);
            await s.deletePerson(p);
            nav.pop();
          },
          child: const Text('امسح الشخص ده', style: TextStyle(color: Colors.red)),
        ),
      ]),
    );
  }
}

// ------------------------------------------------------------------ jobs
Future<void> showJobSheet(BuildContext context, [Job? j]) => _sheet(context, _JobForm(j));

class _JobForm extends StatefulWidget {
  const _JobForm(this.j);
  final Job? j;
  @override
  State<_JobForm> createState() => _JobFormState();
}

class _JobFormState extends State<_JobForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.j?.name ?? '');

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Title(widget.j == null ? 'شغلانة جديدة' : 'غيّر اسم الشغلانة'),
          TextFormField(
            controller: _name,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'اسم الشغلانة', hintText: 'مثلًا: التشطيبات'),
            validator: (v) => (v ?? '').trim().isEmpty ? 'اكتب اسم' : null,
          ),
          _Actions(
            label: 'احفظ',
            onSave: () async {
              if (!_form.currentState!.validate()) return;
              final nav = Navigator.of(context);
              final s = StoreScope.read(context);
              if (widget.j == null) {
                await s.addJob(_name.text.trim());
              } else {
                await s.renameJob(widget.j!, _name.text.trim());
              }
              nav.pop();
            },
          ),
        ]),
      );
}

// ------------------------------------------------------------------ classify
Future<void> showRetagSheet(BuildContext context, Tx t) => _sheet(context, _RetagForm(t));

class _RetagForm extends StatefulWidget {
  const _RetagForm(this.t);
  final Tx t;
  @override
  State<_RetagForm> createState() => _RetagFormState();
}

class _RetagFormState extends State<_RetagForm> {
  late final _note = TextEditingController(text: widget.t.note);
  late String _tag = widget.t.jobId != null
      ? 'j:${widget.t.jobId}'
      : widget.t.cat != null
          ? 'c:${widget.t.cat}'
          : '';

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final t = widget.t;
    final cs = Theme.of(context).colorScheme;
    final items = [
      const DropdownMenuItem(value: '', child: Text('مش متصنّفة')),
      for (final j in s.jobs) DropdownMenuItem(value: 'j:${j.id}', child: Text('شغلانة: ${j.name}')),
      for (final c in kCats) DropdownMenuItem(value: 'c:$c', child: Text('شخصي: $c')),
    ];
    if (!items.any((i) => i.value == _tag)) _tag = '';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Title('${t.kind == TxKind.income ? 'داخل' : 'طالع'} ${fmt(t.amt)} جنيه'),
      Text(
        [
          if (t.label != null) t.label!,
          s.account(t.accId)?.name ?? '',
          '${t.date.day}/${t.date.month}/${t.date.year}',
          if (t.auto) 'من رسالة',
        ].where((e) => e.isNotEmpty).join(' · '),
        style: TextStyle(color: cs.onSurfaceVariant),
      ),
      _gap,
      DropdownButtonFormField<String>(
        value: _tag,
        items: items,
        decoration: const InputDecoration(labelText: 'تبع إيه'),
        onChanged: (v) => setState(() => _tag = v ?? ''),
      ),
      _gap,
      TextFormField(controller: _note, decoration: const InputDecoration(labelText: 'ملاحظة')),
      _Actions(
        label: 'احفظ',
        onSave: () async {
          final nav = Navigator.of(context);
          await s.retagTx(
            t,
            jobId: _tag.startsWith('j:') ? _tag.substring(2) : null,
            cat: _tag.startsWith('c:') ? _tag.substring(2) : null,
            note: _note.text.trim(),
          );
          nav.pop();
        },
      ),
    ]);
  }
}
