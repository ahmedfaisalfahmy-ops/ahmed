/// Money is stored as integer piasters (قروش): 100 = 1 جنيه.
library;

const _arabic = '٠١٢٣٤٥٦٧٨٩';
const _persian = '۰۱۲۳۴۵۶۷۸۹';

/// Converts Arabic/Persian digits and separators to ASCII.
String normDigits(String s) {
  final b = StringBuffer();
  for (final ch in s.split('')) {
    var i = _arabic.indexOf(ch);
    if (i < 0) i = _persian.indexOf(ch);
    if (i >= 0) {
      b.write(i);
    } else if (ch == '٫') {
      b.write('.');
    } else if (ch == '٬') {
      b.write(',');
    } else {
      b.write(ch);
    }
  }
  return b.toString();
}

/// Formats piasters as "12,500" or "12,500.50".
String fmt(int piasters, {bool sign = false}) {
  final neg = piasters < 0;
  final v = piasters.abs();
  final pounds = (v ~/ 100).toString();
  final rest = v % 100;
  final b = StringBuffer();
  for (var i = 0; i < pounds.length; i++) {
    if (i > 0 && (pounds.length - i) % 3 == 0) b.write(',');
    b.write(pounds[i]);
  }
  var r = b.toString();
  if (rest != 0) r += '.${rest.toString().padLeft(2, '0')}';
  if (neg) return '-$r';
  return sign ? '+$r' : r;
}

/// Parses user input (any digits) into piasters, or null.
int? parseMoney(String s) {
  final t = normDigits(s).replaceAll(',', '').replaceAll(' ', '').trim();
  if (t.isEmpty) return null;
  final d = double.tryParse(t);
  if (d == null || d.isNaN || d.isInfinite) return null;
  return (d * 100).round();
}

/// Piasters → plain editable text (no separators).
String toInput(int piasters) {
  if (piasters % 100 == 0) return (piasters ~/ 100).toString();
  return (piasters / 100).toStringAsFixed(2);
}
