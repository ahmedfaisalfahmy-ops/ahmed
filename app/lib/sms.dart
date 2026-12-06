import 'package:flutter/services.dart';

import 'money.dart';

class SmsMsg {
  SmsMsg(this.address, this.body, this.date);
  final String address;
  final String body;
  final DateTime date;
  String get key => '$address|${date.millisecondsSinceEpoch}';
}

class ParsedSms {
  ParsedSms(this.amount, this.income);
  final int amount; // piasters
  final bool income;
}

/// Native bridge (see android MainActivity.kt).
class SmsReader {
  static const _ch = MethodChannel('khazna/sms');

  static Future<bool> requestPermission() async {
    try {
      return await _ch.invokeMethod<bool>('requestPermission') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<List<SmsMsg>> inbox() async {
    final list = await _ch.invokeListMethod<Map<Object?, Object?>>('inbox') ?? const [];
    return list
        .map((m) => SmsMsg(
              (m['address'] as String?) ?? '',
              (m['body'] as String?) ?? '',
              DateTime.fromMillisecondsSinceEpoch((m['date'] as int?) ?? 0),
            ))
        .toList();
  }
}

final _after = RegExp(r'(\d[\d,]*(?:\.\d+)?)\s*(?:ج\.?\s?م|جم|جنيه|EGP|LE|L\.E)', caseSensitive: false);
final _before = RegExp(r'(?:EGP|LE|L\.E|ج\.?\s?م|جنيه)\s*:?\s*(\d[\d,]*(?:\.\d+)?)', caseSensitive: false);
final _incomeWords = RegExp(
    r'استلام|استلمت|إيداع|ايداع|إضافة|اضافة|وارد|اضيف|أضيف|credited|received|deposit',
    caseSensitive: false);
final _moneyWords = RegExp(
    r'خصم|سحب|تحويل|شراء|دفع|استلام|إيداع|ايداع|إضافة|اضافة|وارد|رصيد|debited|credited|purchase|transfer|withdraw',
    caseSensitive: false);

/// Pulls amount and direction out of a bank / wallet SMS, or null if it isn't one.
ParsedSms? parseSms(String body) {
  final t = normDigits(body);
  if (!_moneyWords.hasMatch(t)) return null;
  final m = _after.firstMatch(t) ?? _before.firstMatch(t);
  if (m == null) return null;
  final amt = parseMoney(m.group(1)!);
  if (amt == null || amt <= 0) return null;
  return ParsedSms(amt, _incomeWords.hasMatch(t));
}
