import 'package:intl/intl.dart';

/// Удобный typedef: суммы в приложении — `double` манатов.
typedef Money = double;

final _money = NumberFormat('#,##0.00', 'ru_RU');

/// Символ валюты, используемый во всём UI. Совпадает с PyQt-версией
/// (латинская «m», Azerbaijani manat). Можно переопределить, изменив
/// [currencySymbol] — напр. через настройки из `receipt_currency`.
String currencySymbol = 'm';

String formatMoney(Money value, {String? suffix}) =>
    '${_money.format(value)} ${suffix ?? currencySymbol}';
