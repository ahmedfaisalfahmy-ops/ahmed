import 'dart:convert';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'sms.dart';

/// Single source of truth. Every mutation goes through a method here,
/// which saves to disk and then notifies listeners.
class Store extends ChangeNotifier {
  Store._(this._prefs);
  final SharedPreferences _prefs;
  static const _key = 'khazna.v1';

  List<Account> accounts = [];
  List<Job> jobs = [];
  List<Person> people = [];
  List<Tx> txs = [];
  Set<String> handledSms = {};
  double goldGrams = 0;
  int goldPrice = 0; // piasters per gram
  int creditLimit = 0, creditDrawn = 0, creditPaid = 0;

  /// SMS auto-reading: 0 = off. Messages older than this only go to reports (history).
  int smsEnabledAt = 0;
  bool smsAsked = false;
  int lastScan = 0;
  bool get smsOn => smsEnabledAt > 0;

  static Future<Store> load() async {
    final prefs = await SharedPreferences.getInstance();
    final s = Store._(prefs);
    final raw = prefs.getString(_key);
    if (raw == null) {
      s._seedDefaults();
      await s._persist();
    } else {
      try {
        s._fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } on FormatException catch (e) {
        debugPrint('khazna: corrupt data, starting fresh: $e');
        s._seedDefaults();
      }
    }
    return s;
  }

  void _seedDefaults() {
    accounts = [
      Account(id: _id(), name: 'كاش في المحفظة', type: AccType.cash),
      Account(id: _id(), name: 'فودافون كاش', type: AccType.wallet),
      Account(id: _id(), name: 'إنستاباي', type: AccType.wallet),
      Account(id: _id(), name: 'البنك', type: AccType.bank),
      Account(id: _id(), name: 'تحت البلاطة', type: AccType.savings),
    ];
    jobs = [Job(id: _id(), name: 'شغلي الأساسي')];
  }

  static final _rnd = Random();
  static String _id() =>
      DateTime.now().microsecondsSinceEpoch.toRadixString(36) + _rnd.nextInt(1 << 20).toRadixString(36);

  Map<String, dynamic> _toJson() => {
        'accounts': accounts.map((e) => e.toJson()).toList(),
        'jobs': jobs.map((e) => e.toJson()).toList(),
        'people': people.map((e) => e.toJson()).toList(),
        'txs': txs.map((e) => e.toJson()).toList(),
        'sms': handledSms.toList(),
        'goldG': goldGrams,
        'goldP': goldPrice,
        'cl': creditLimit,
        'cd': creditDrawn,
        'cp': creditPaid,
        'smsOn': smsEnabledAt,
        'smsAsked': smsAsked,
        'scan': lastScan,
      };

  void _fromJson(Map<String, dynamic> j) {
    List<Map<String, dynamic>> list(String k) =>
        ((j[k] as List?) ?? const []).cast<Map<String, dynamic>>();
    accounts = list('accounts').map(Account.fromJson).toList();
    jobs = list('jobs').map(Job.fromJson).toList();
    people = list('people').map(Person.fromJson).toList();
    txs = list('txs').map(Tx.fromJson).toList();
    handledSms = ((j['sms'] as List?) ?? const []).cast<String>().toSet();
    goldGrams = (j['goldG'] as num?)?.toDouble() ?? 0;
    goldPrice = (j['goldP'] as int?) ?? 0;
    creditLimit = (j['cl'] as int?) ?? 0;
    creditDrawn = (j['cd'] as int?) ?? 0;
    creditPaid = (j['cp'] as int?) ?? 0;
    smsEnabledAt = (j['smsOn'] as int?) ?? 0;
    smsAsked = (j['smsAsked'] as bool?) ?? false;
    lastScan = (j['scan'] as int?) ?? 0;
  }

  Future<void> _persist() => _prefs.setString(_key, jsonEncode(_toJson()));

  Future<void> _commit() async {
    await _persist();
    notifyListeners();
  }

  // ---------- derived ----------
  int sumOf(AccType t) => accounts.where((a) => a.type == t).fold(0, (s, a) => s + a.bal);
  int get onHand => sumOf(AccType.cash) + sumOf(AccType.wallet) + sumOf(AccType.bank);
  int get savings => sumOf(AccType.savings);
  int get goldValue => (goldGrams * goldPrice).round();
  int get receivable => people.where((p) => p.owesMe).fold(0, (s, p) => s + p.remaining);
  int get payable => people.where((p) => !p.owesMe).fold(0, (s, p) => s + p.remaining);
  int get creditDue => creditDrawn - creditPaid;
  int get net => onHand + savings + goldValue + receivable - payable - creditDue;

  Account? account(String? id) {
    for (final a in accounts) {
      if (a.id == id) return a;
    }
    return null;
  }

  Job? job(String? id) {
    for (final j in jobs) {
      if (j.id == id) return j;
    }
    return null;
  }

  // ---------- transactions ----------
  Future<void> addTx({
    required TxKind kind,
    required int amt,
    required String accId,
    String? toAccId,
    String? jobId,
    String? cat,
    String note = '',
    DateTime? date,
    String? smsKey,
  }) {
    final t = Tx(
      id: _id(),
      kind: kind,
      amt: amt,
      accId: accId,
      toAccId: toAccId,
      jobId: jobId,
      cat: cat,
      note: note,
      date: date ?? DateTime.now(),
    );
    txs.add(t);
    _apply(t, 1);
    if (smsKey != null) handledSms.add(smsKey);
    return _commit();
  }

  void _apply(Tx t, int dir) {
    if (t.noBal) return;
    final a = account(t.accId);
    switch (t.kind) {
      case TxKind.income:
        a?.bal += dir * t.amt;
      case TxKind.expense:
        a?.bal -= dir * t.amt;
      case TxKind.transfer:
        a?.bal -= dir * t.amt;
        account(t.toAccId)?.bal += dir * t.amt;
    }
  }

  Future<void> deleteTx(Tx t) {
    txs.removeWhere((x) => x.id == t.id);
    _apply(t, -1);
    return _commit();
  }

  /// Puts a deleted transaction back (for Undo).
  Future<void> restoreTx(Tx t) {
    txs.add(t);
    _apply(t, 1);
    return _commit();
  }

  /// Changes what a transaction belongs to (job or personal category) and its note.
  Future<void> retagTx(Tx t, {String? jobId, String? cat, required String note}) {
    final i = txs.indexWhere((x) => x.id == t.id);
    if (i >= 0) txs[i] = t.copyWith(jobId: jobId, cat: cat, note: note, clearTag: true);
    return _commit();
  }

  // ---------- SMS ----------
  Future<void> setSms({required bool on}) {
    smsAsked = true;
    smsEnabledAt = on ? DateTime.now().millisecondsSinceEpoch : 0;
    return _commit();
  }

  Future<void> markSmsAsked() {
    smsAsked = true;
    return _commit();
  }

  Account _accountFor(SmsSource s) {
    for (final a in accounts) {
      if (a.smsKey == s.key) return a;
    }
    for (final a in accounts) {
      if (a.smsKey == null && a.type == s.type && (a.name.contains(s.name) || s.name.contains(a.name))) {
        a.smsKey = s.key;
        return a;
      }
    }
    if (s.type == AccType.bank) {
      for (final a in accounts) {
        if (a.smsKey == null && a.name == 'البنك') {
          a
            ..smsKey = s.key
            ..name = s.name;
          return a;
        }
      }
    }
    final a = Account(id: _id(), name: s.name, type: s.type, smsKey: s.key);
    accounts.add(a);
    return a;
  }

  /// Records every new bank / wallet SMS automatically. Returns how many transactions were added.
  Future<int> importSms(List<(SmsMsg, ParsedSms)> items) async {
    items.sort((a, b) => a.$1.date.compareTo(b.$1.date));
    var added = 0;
    for (final (m, p) in items) {
      if (handledSms.contains(m.key)) continue;
      handledSms.add(m.key);
      final acc = _accountFor(p.source);
      final ms = m.date.millisecondsSinceEpoch;
      final kind = p.income ? TxKind.income : TxKind.expense;
      // The same operation often sends two SMS (e.g. InstaPay + the bank). Keep the first.
      final dup = txs.any((t) =>
          t.auto &&
          t.amt == p.amount &&
          t.kind == kind &&
          t.accId != acc.id &&
          t.date.difference(m.date).inMinutes.abs() <= 3);
      if (!dup) {
        final t = Tx(
          id: _id(),
          kind: kind,
          amt: p.amount,
          accId: acc.id,
          date: m.date,
          cat: p.cat,
          note: p.party ?? '',
          label: p.label,
          auto: true,
          noBal: ms < smsEnabledAt || ms < acc.balAt,
        );
        txs.add(t);
        _apply(t, 1);
        added++;
      }
      final b = p.balance;
      if (b != null && ms >= acc.balAt) {
        acc
          ..bal = b
          ..balAt = ms;
      }
    }
    lastScan = DateTime.now().millisecondsSinceEpoch;
    await _commit();
    return added;
  }

  // ---------- accounts ----------
  Future<void> saveAccount({Account? existing, required String name, required AccType type, required int bal}) {
    if (existing == null) {
      accounts.add(Account(id: _id(), name: name, type: type, bal: bal, balAt: DateTime.now().millisecondsSinceEpoch));
    } else {
      if (existing.bal != bal) existing.balAt = DateTime.now().millisecondsSinceEpoch;
      existing
        ..name = name
        ..type = type
        ..bal = bal;
    }
    return _commit();
  }

  Future<void> deleteAccount(Account a) {
    accounts.removeWhere((x) => x.id == a.id);
    return _commit();
  }

  Future<void> setGold(double grams, int price) {
    goldGrams = grams;
    goldPrice = price;
    return _commit();
  }

  // ---------- credit card ----------
  Future<void> setCreditLimit(int v) {
    creditLimit = v;
    return _commit();
  }

  Future<void> creditDraw(int amt) {
    creditDrawn += amt;
    return _commit();
  }

  /// Paying the card moves money out of [accId].
  Future<void> creditPay(int amt, String accId) {
    creditPaid += amt;
    account(accId)?.bal -= amt;
    return _commit();
  }

  // ---------- people ----------
  Future<void> addPerson(String name, bool owesMe, int total) {
    people.add(Person(id: _id(), name: name, owesMe: owesMe, total: total));
    return _commit();
  }

  /// A payment towards what's owed; money enters or leaves [accId].
  Future<void> personPay(Person p, int amt, String? accId) {
    p.paid += amt;
    final a = account(accId);
    if (a != null) a.bal += p.owesMe ? amt : -amt;
    return _commit();
  }

  /// More debt on top (lent again / borrowed again).
  Future<void> personAdd(Person p, int amt, String? accId) {
    p.total += amt;
    final a = account(accId);
    if (a != null) a.bal += p.owesMe ? -amt : amt;
    return _commit();
  }

  Future<void> deletePerson(Person p) {
    people.removeWhere((x) => x.id == p.id);
    return _commit();
  }

  // ---------- jobs ----------
  Future<void> addJob(String name) {
    jobs.add(Job(id: _id(), name: name));
    return _commit();
  }

  Future<void> renameJob(Job j, String name) {
    j.name = name;
    return _commit();
  }
}

class StoreScope extends InheritedNotifier<Store> {
  const StoreScope({super.key, required Store store, required super.child}) : super(notifier: store);

  static Store of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;

  static Store read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
