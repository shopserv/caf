import 'package:intl/intl.dart';

/// Знак валюты — может приходить из настроек сервера (`receipt_currency`).
String currencySymbol = 'm';

final _moneyFmt = NumberFormat('#,##0.##', 'ru_RU');
final _numFmt = NumberFormat('#,##0.###', 'ru_RU');
final _dateFmt = DateFormat('dd.MM.yyyy');
final _dateTimeFmt = DateFormat('dd.MM.yyyy HH:mm');
final _timeFmt = DateFormat('HH:mm');

String formatMoney(num value) => '${_moneyFmt.format(value)} $currencySymbol';

/// Чистое число без валюты — для остатков на складе.
String formatNum(num value) => _numFmt.format(value);
String formatDate(DateTime d) => _dateFmt.format(d);
String formatDateTime(DateTime d) => _dateTimeFmt.format(d);
String formatTime(DateTime d) => _timeFmt.format(d);

String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
