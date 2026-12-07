import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'sms.dart';
import 'store.dart';

/// Reads new inbox SMS and records them. Safe to call often (on open and on resume).
class SmsSync {
  static bool _busy = false;

  /// Number of new transactions, or null if reading is off / not allowed.
  static Future<int?> run(Store s) async {
    if (!s.smsOn || _busy) return null;
    _busy = true;
    try {
      if (!await SmsReader.hasPermission()) return null;
      final since = s.lastScan == 0
          ? DateTime.now().subtract(const Duration(days: 60))
          : DateTime.fromMillisecondsSinceEpoch(s.lastScan).subtract(const Duration(days: 2));
      final msgs = await SmsReader.inbox(since);
      final items = <(SmsMsg, ParsedSms)>[];
      for (final m in msgs) {
        if (s.handledSms.contains(m.key)) continue;
        final p = parseSms(m.address, m.body);
        if (p != null) items.add((m, p));
      }
      return await s.importSms(items);
    } on PlatformException catch (e) {
      debugPrint('khazna sms sync: $e');
      return null;
    } finally {
      _busy = false;
    }
  }
}
