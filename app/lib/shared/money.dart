import 'package:intl/intl.dart';
final _f = NumberFormat.currency(locale: 'en_NG', symbol: '₦', decimalDigits: 0);
String naira(num v) => _f.format(v);
