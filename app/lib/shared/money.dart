/// Naira with thousands separators, e.g. ₦12,500. Works on every platform (no locale data needed).
String naira(num v) {
  final n = v.round();
  final neg = n < 0;
  final s = n.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '${neg ? '-' : ''}₦$b';
}

/// Reads a whole number typed by staff ("12,500", "₦12500", "12500.0").
int parseNaira(String s) => (double.tryParse(s.replaceAll(RegExp(r'[^0-9.\-]'), '')) ?? 0).round();

/// Safe int read from Firestore (handles int, double, string, null).
int asInt(Object? v, [int fallback = 0]) => v is num ? v.round() : (v is String ? int.tryParse(v) ?? fallback : fallback);
