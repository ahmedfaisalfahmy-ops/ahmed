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
  Account({required this.id, required this.name, required this.type, this.bal = 0});
  final String id;
  String name;
  AccType type;
  int bal;

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'type': type.name, 'bal': bal};
  factory Account.fromJson(Map<String, dynamic> j) => Account(
        id: j['id'] as String,
        name: j['name'] as String,
        type: AccType.values.byName(j['type'] as String),
        bal: j['bal'] as int,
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
      );
}
