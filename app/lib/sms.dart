import 'package:flutter/services.dart';

import 'models.dart';
import 'money.dart';

class SmsMsg {
  SmsMsg(this.address, this.body, this.date);
  final String address;
  final String body;
  final DateTime date;
  String get key => '$address|${date.millisecondsSinceEpoch}';
}

/// Native bridge (see android MainActivity.kt).
class SmsReader {
  static const _ch = MethodChannel('khazna/sms');

  static Future<bool> hasPermission() async {
    try {
      return await _ch.invokeMethod<bool>('hasPermission') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<bool> requestPermission() async {
    try {
      return await _ch.invokeMethod<bool>('requestPermission') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Inbox messages newer than [since].
  static Future<List<SmsMsg>> inbox(DateTime since) async {
    final list = await _ch.invokeListMethod<Map<Object?, Object?>>(
            'inbox', {'since': since.millisecondsSinceEpoch}) ??
        const [];
    return list
        .map((m) => SmsMsg(
              (m['address'] as String?) ?? '',
              (m['body'] as String?) ?? '',
              DateTime.fromMillisecondsSinceEpoch((m['date'] as int?) ?? 0),
            ))
        .toList();
  }
}

// ---------------------------------------------------------------- sources

/// A bank or wallet we can recognise from the sender name or the text.
class SmsSource {
  const SmsSource(this.key, this.name, this.type, this.pattern);
  final String key;
  final String name;
  final AccType type;
  final String pattern; // regex over sender + body
}

const kSources = [
  SmsSource('vf', 'فودافون كاش', AccType.wallet, r'vf-?cash|vodafone|فودافون'),
  SmsSource('et', 'اتصالات كاش', AccType.wallet, r'etisalat|e&\s?cash|اتصالات كاش|اي آند'),
  SmsSource('or', 'أورنج كاش', AccType.wallet, r'orange|اورنج|أورنج'),
  SmsSource('we', 'وي باي', AccType.wallet, r'we\s?pay|وي باي'),
  SmsSource('nbe', 'البنك الأهلي', AccType.bank, r'\bnbe\b|ahly|الأهلي|الاهلي'),
  SmsSource('bm', 'بنك مصر', AccType.bank, r'banque\s?misr|\bbm\b|bmisr|بنك مصر'),
  SmsSource('cib', 'CIB', AccType.bank, r'\bcib\b|التجاري الدولي'),
  SmsSource('qnb', 'QNB', AccType.bank, r'\bqnb\b'),
  SmsSource('aaib', 'البنك العربي الأفريقي', AccType.bank, r'aaib|العربي الافريقي|العربي الأفريقي'),
  SmsSource('hsbc', 'HSBC', AccType.bank, r'hsbc'),
  SmsSource('alex', 'بنك الإسكندرية', AccType.bank, r'alex\s?bank|الاسكندرية|الإسكندرية'),
  SmsSource('bdc', 'بنك القاهرة', AccType.bank, r'\bbdc\b|banque du caire|بنك القاهرة'),
  SmsSource('adib', 'مصرف أبوظبي الإسلامي', AccType.bank, r'adib|ابوظبي|أبوظبي'),
  SmsSource('faisal', 'بنك فيصل', AccType.bank, r'faisal|فيصل'),
  SmsSource('saib', 'بنك saib', AccType.bank, r'\bsaib\b'),
  SmsSource('aib', 'المصرف المتحد / العربي', AccType.bank, r'\baib\b|ubeg|المصرف المتحد'),
  SmsSource('insta', 'إنستاباي', AccType.wallet, r'insta\s?pay|انستاباي|إنستاباي|انستا باي'),
];

SmsSource detectSource(String address, String body) {
  final hay = '$address $body';
  // Sender name wins over words inside the text.
  for (final s in kSources) {
    if (RegExp(s.pattern, caseSensitive: false).hasMatch(address)) return s;
  }
  for (final s in kSources) {
    if (RegExp(s.pattern, caseSensitive: false).hasMatch(hay)) return s;
  }
  final clean = address.trim().isEmpty ? 'رسايل تانية' : address.trim();
  return SmsSource('addr:${clean.toLowerCase()}', clean, AccType.bank, '');
}

// ---------------------------------------------------------------- parsing

class ParsedSms {
  ParsedSms({
    required this.amount,
    required this.income,
    required this.label,
    required this.source,
    this.balance,
    this.party,
    this.cat,
  });
  final int amount; // piasters
  final bool income;
  final String label; // استلام، إرسال، شراء، سحب، إيداع، رسوم، دفع، استرداد
  final SmsSource source;
  final int? balance; // balance after the transaction, if the SMS says it
  final String? party; // who / where
  final String? cat; // guessed personal category
}

const _num = r'(\d[\d,]*(?:\.\d+)?)';
const _cur = r'(?:ج\.?\s?م|جم|جنيه|جنية|EGP|LE|L\.E)';
final _amtAfter = RegExp('$_num\\s*$_cur', caseSensitive: false);
final _amtBefore = RegExp('$_cur\\s*:?\\s*$_num', caseSensitive: false);
final _balance = RegExp(
    '(?:الرصيد|رصيدك|رصيد|available\\s*balance|avail\\.?\\s*bal|balance|bal\\.?)'
    '(?:\\s*(?:الحالي|المتاح|المتبقي|الجديد|هو|is))*\\s*[:=\\-]?\\s*(?:$_cur)?\\s*:?\\s*$_num\\s*(?:$_cur)?',
    caseSensitive: false);

final _skip = RegExp(
    r'otp|كود|رمز|كلمة السر|password|verification|تحقق|تفعيل|فشل|فشلت|غير ناجح|مرفوض|declined|failed|rejected|لم تتم',
    caseSensitive: false);
final _money = RegExp(
    r'خصم|سحب|تحويل|حولت|حوّلت|شراء|دفع|استلام|استلمت|إيداع|ايداع|إضافة|اضافة|أضيف|اضيف|وارد|مدين|دائن|رسوم|'
    r'debited|credited|purchase|transfer|withdraw|received|sent|deposit|payment|refund|pos',
    caseSensitive: false);

// Order matters: first match wins.
final _labels = <(String, bool, RegExp)>[
  ('استرداد', true, RegExp(r'استرداد|استرجاع|refund|reversal', caseSensitive: false)),
  ('رسوم', false, RegExp(r'رسوم|عمولة|\bfees?\b', caseSensitive: false)),
  ('سحب', false, RegExp(r'سحب|atm|withdraw', caseSensitive: false)),
  ('استلام', true,
      RegExp(r'استلام|استلمت|تحويل وارد|حوالة واردة|وارد|received|credited|تم إضافة|تم اضافة|أضيف|اضيف|دائن', caseSensitive: false)),
  ('إيداع', true, RegExp(r'إيداع|ايداع|deposit', caseSensitive: false)),
  ('شراء', false, RegExp(r'شراء|purchase|\bpos\b|\bat\b|مشتريات|لدى|عند', caseSensitive: false)),
  ('دفع', false, RegExp(r'دفع|سداد|فاتورة|payment|bill', caseSensitive: false)),
  ('إرسال', false, RegExp(r'تحويل|حولت|حوّلت|ارسال|إرسال|sent|transfer|مدين|debited|خصم', caseSensitive: false)),
];

final _party = RegExp(
    r'(?:إلى|الى|لـ|لصالح|من|لدى|عند|\bto\b|\bfrom\b|\bat\b)\s+([^\s.,،]+(?:\s+[^\s.,،\d]+){0,2})',
    caseSensitive: false);

const _catWords = <String, String>{
  r'صيدلي|pharma|مستشفى|hospital|عيادة|clinic|معمل|lab': 'علاج',
  r'بنزين|وقود|fuel|petrol|وطنية|موبيل|توتال|شل|uber|careem|اوبر|كريم|swvl|indrive': 'مواصلات',
  r'ماركت|market|carrefour|كارفور|hyper|هايبر|طلبات|talabat|مطعم|restaurant|كافيه|cafe|بقالة|فتح الله|خير زمان|سعودي|اولاد رجب|elmenus|breadfast': 'أكل',
  r'كهرباء|مياه|غاز|انترنت|internet|فاتورة|bill|we\b|اتصالات|فودافون|اورنج': 'فواتير',
  r'ملابس|fashion|zara|defacto|lc waikiki|ماكس|max': 'لبس',
};

/// Reads a bank / wallet SMS. Returns null for OTPs, promos, failed operations and non-money texts.
ParsedSms? parseSms(String address, String body) {
  final t = normDigits(body);
  if (_skip.hasMatch(t) || !_money.hasMatch(t)) return null;

  int? balance;
  var rest = t;
  final bm = _balance.firstMatch(t);
  if (bm != null) {
    balance = parseMoney(bm.group(1)!);
    rest = t.replaceRange(bm.start, bm.end, ' ');
  }

  final am = _amtAfter.firstMatch(rest) ?? _amtBefore.firstMatch(rest);
  if (am == null) return null;
  final amount = parseMoney(am.group(1)!);
  if (amount == null || amount <= 0) return null;

  var label = 'إرسال';
  var income = false;
  for (final (l, inc, re) in _labels) {
    if (re.hasMatch(rest)) {
      label = l;
      income = inc;
      break;
    }
  }

  String? party = _party.firstMatch(rest)?.group(1)?.trim();
  if (party != null && (party.length < 2 || RegExp(r'^\*+\d*$').hasMatch(party))) party = null;

  String? cat;
  if (!income && (label == 'شراء' || label == 'دفع')) {
    for (final e in _catWords.entries) {
      if (RegExp(e.key, caseSensitive: false).hasMatch(t)) {
        cat = e.value;
        break;
      }
    }
  }

  return ParsedSms(
    amount: amount,
    income: income,
    label: label,
    source: detectSource(address, t),
    balance: balance,
    party: party,
    cat: cat,
  );
}
