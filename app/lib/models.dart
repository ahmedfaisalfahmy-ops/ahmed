enum AccType { cash, wallet, bank, savings }

const accTypeLabel = {
  AccType.cash: 'كاش',
  AccType.wallet: 'محفظة',
  AccType.bank: 'بنك',
  AccType.savings: 'تحويش',
};

enum TxKind { income, expense, transfer }

const kCats = ['أكل', 'علاج', 'مواصلات', 'أقساط', 'جمعية', 'فواتير', 'بيت', 'لبس', 'تانية'];

class Account {
  Account({required this.id, required this.name, required this.type, this.bal = 0, this.smsKey, this.balAt = 0});
  final String id;
  String name;
  AccType type;
  int bal;

  /// Which SMS source feeds this account (see kSources), if any.
  String? smsKey;

  /// When [bal] was last set to a known truth (manual edit or SMS balance), ms since epoch.
  int balAt;

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'type': type.name, 'bal': bal, 'sms': smsKey, 'balAt': balAt};
  factory Account.fromJson(Map<String, dynamic> j) => Account(
        id: j['id'] as String,
        name: j['name'] as String,
        type: AccType.values.byName(j['type'] as String),
        bal: j['bal'] as int,
        smsKey: j['sms'] as String?,
        balAt: (j['balAt'] as int?) ?? 0,
      );
}

class Job {
  Job({required this.id, required this.name});
  final String id;
  String name;
  Map<String, dynamic> toJson() => {'id': id, 'name': name};
  factory Job.fromJson(Map<String, dynamic> j) => Job(id: j['id'] as String, name: j['name'] as String);
}

/// Someone who owes me ([owesMe] = true) or whom I owe.
class Person {
  Person({required this.id, required this.name, required this.owesMe, this.total = 0, this.paid = 0});
  final String id;
  String name;
  bool owesMe;
  int total;
  int paid;
  int get remaining => total - paid;

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'owesMe': owesMe, 'total': total, 'paid': paid};
  factory Person.fromJson(Map<String, dynamic> j) => Person(
        id: j['id'] as String,
        name: j['name'] as String,
        owesMe: j['owesMe'] as bool,
        total: j['total'] as int,
        paid: j['paid'] as int,
      );
}

class Tx {
  Tx({
    required this.id,
    required this.kind,
    required this.amt,
    required this.accId,
    required this.date,
    this.toAccId,
    this.jobId,
    this.cat,
    this.note = '',
    this.label,
    this.auto = false,
    this.noBal = false,
  });
  final String id;
  final TxKind kind;
  final int amt;
  final String accId;
  final String? toAccId;
  final String? jobId;
  final String? cat;
  final String note;
  final DateTime date;

  /// SMS kind: استلام، إرسال، شراء...
  final String? label;

  /// Recorded automatically from an SMS.
  final bool auto;

  /// History imported from old SMS: counts in reports, not in balances.
  final bool noBal;

  Tx copyWith({String? jobId, String? cat, String? note, bool clearTag = false}) => Tx(
        id: id,
        kind: kind,
        amt: amt,
        accId: accId,
        toAccId: toAccId,
        jobId: clearTag ? jobId : (jobId ?? this.jobId),
        cat: clearTag ? cat : (cat ?? this.cat),
        note: note ?? this.note,
        date: date,
        label: label,
        auto: auto,
        noBal: noBal,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'amt': amt,
        'acc': accId,
        'to': toAccId,
        'job': jobId,
        'cat': cat,
        'note': note,
        'd': date.millisecondsSinceEpoch,
        'lbl': label,
        'auto': auto,
        'nb': noBal,
      };
  factory Tx.fromJson(Map<String, dynamic> j) => Tx(
        id: j['id'] as String,
        kind: TxKind.values.byName(j['kind'] as String),
        amt: j['amt'] as int,
        accId: j['acc'] as String,
        toAccId: j['to'] as String?,
        jobId: j['job'] as String?,
        cat: j['cat'] as String?,
        note: (j['note'] as String?) ?? '',
        date: DateTime.fromMillisecondsSinceEpoch(j['d'] as int),
        label: j['lbl'] as String?,
        auto: (j['auto'] as bool?) ?? false,
        noBal: (j['nb'] as bool?) ?? false,
      );
}
