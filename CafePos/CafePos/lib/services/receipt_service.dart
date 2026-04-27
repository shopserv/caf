import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';

/// Ширина чековой ленты.
enum PaperWidth { mm58, mm80 }

extension PaperWidthX on PaperWidth {
  double get mm => this == PaperWidth.mm58 ? 58.0 : 80.0;
  String get label => this == PaperWidth.mm58 ? '58 мм' : '80 мм';
  static PaperWidth fromString(String? v) =>
      v == '58' ? PaperWidth.mm58 : PaperWidth.mm80;
  String get storage => this == PaperWidth.mm58 ? '58' : '80';
}

/// Настройки печати, хранятся в shared_preferences.
class ReceiptSettings {
  final PaperWidth paperWidth;
  final bool autoPrint;
  final String header;
  final String subHeader;
  final String address;
  final String phone;
  final String footer;
  final String currency;
  /// URL/имя принтера по умолчанию (как `Printer.url`).
  /// Если пусто — печать открывает системный диалог.
  /// Иначе — этот принтер получает PDF напрямую без диалога.
  final String printerUrl;
  /// Читаемое имя принтера — только для отображения в UI.
  final String printerName;

  const ReceiptSettings({
    required this.paperWidth,
    required this.autoPrint,
    required this.header,
    required this.subHeader,
    required this.address,
    required this.phone,
    required this.footer,
    required this.currency,
    this.printerUrl = '',
    this.printerName = '',
  });

  static const _keyPaper = 'print.paper_width';
  static const _keyAuto = 'print.auto_print';
  static const _keyHeader = 'receipt.header';
  static const _keySub = 'receipt.sub';
  static const _keyAddress = 'receipt.address';
  static const _keyPhone = 'receipt.phone';
  static const _keyFooter = 'receipt.footer';
  static const _keyCurrency = 'receipt.currency';
  static const _keyPrinterUrl = 'print.printer_url';
  static const _keyPrinterName = 'print.printer_name';

  static Future<ReceiptSettings> load() async {
    final p = await SharedPreferences.getInstance();
    return ReceiptSettings(
      paperWidth: PaperWidthX.fromString(p.getString(_keyPaper) ?? '80'),
      autoPrint: p.getBool(_keyAuto) ?? false,
      header: p.getString(_keyHeader) ?? 'CaféOS',
      subHeader: p.getString(_keySub) ?? '',
      address: p.getString(_keyAddress) ?? '',
      phone: p.getString(_keyPhone) ?? '',
      footer: p.getString(_keyFooter) ?? 'Спасибо за визит!',
      currency: p.getString(_keyCurrency) ?? 'm',
      printerUrl: p.getString(_keyPrinterUrl) ?? '',
      printerName: p.getString(_keyPrinterName) ?? '',
    );
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_keyPaper, paperWidth.storage);
    await p.setBool(_keyAuto, autoPrint);
    await p.setString(_keyHeader, header);
    await p.setString(_keySub, subHeader);
    await p.setString(_keyAddress, address);
    await p.setString(_keyPhone, phone);
    await p.setString(_keyFooter, footer);
    await p.setString(_keyCurrency, currency);
    await p.setString(_keyPrinterUrl, printerUrl);
    await p.setString(_keyPrinterName, printerName);
  }

  ReceiptSettings copyWith({
    PaperWidth? paperWidth,
    bool? autoPrint,
    String? header,
    String? subHeader,
    String? address,
    String? phone,
    String? footer,
    String? currency,
    String? printerUrl,
    String? printerName,
  }) =>
      ReceiptSettings(
        paperWidth: paperWidth ?? this.paperWidth,
        autoPrint: autoPrint ?? this.autoPrint,
        header: header ?? this.header,
        subHeader: subHeader ?? this.subHeader,
        address: address ?? this.address,
        phone: phone ?? this.phone,
        footer: footer ?? this.footer,
        currency: currency ?? this.currency,
        printerUrl: printerUrl ?? this.printerUrl,
        printerName: printerName ?? this.printerName,
      );
}

/// Данные для построения чека — собираются из `OrderInfo` и способа оплаты.
class ReceiptData {
  final String receiptNumber;
  final DateTime dateTime;
  final String? waiterName;
  final int? tableNumber;
  final String orderType;
  final String paymentMethod;
  final String? clientName;
  final List<ReceiptLine> items;
  final double subtotal;
  final double discount;
  final double serviceFee;
  final double total;
  final double? received;
  final double? change;

  const ReceiptData({
    required this.receiptNumber,
    required this.dateTime,
    required this.waiterName,
    required this.tableNumber,
    required this.orderType,
    required this.paymentMethod,
    required this.clientName,
    required this.items,
    required this.subtotal,
    required this.discount,
    required this.serviceFee,
    required this.total,
    this.received,
    this.change,
  });

  factory ReceiptData.fromOrder(
    OrderInfo order, {
    required String paymentMethod,
    double? received,
    double? change,
    // Если на экране оплаты применили ручную скидку, передаём её сюда —
    // в БД она уже сохранится `payOrder`, но `OrderInfo` (загруженный
    // ДО оплаты) ещё хранит старую сумму. Чтобы чек показал
    // правильный «Итого», используем переданное значение.
    double? discountAmount,
  }) {
    final items = order.items
        .where((i) => !i.isCancelled)
        .map((i) => ReceiptLine(
              name: i.name,
              quantity: i.quantity,
              price: i.price,
              total: i.subtotal,
            ))
        .toList();
    final subtotal = items.fold<double>(0, (a, i) => a + i.total);
    final today = DateFormat('yyyyMMdd').format(DateTime.now());
    final disc = discountAmount ?? order.discountAmount;
    return ReceiptData(
      receiptNumber: '$today-${order.orderNumber}',
      dateTime: DateTime.now(),
      waiterName: order.waiterName,
      tableNumber: order.tableNumber,
      orderType: order.orderType,
      paymentMethod: paymentMethod,
      clientName: order.clientName,
      items: items,
      subtotal: subtotal,
      discount: disc,
      serviceFee: 0,
      total: subtotal - disc,
      received: received,
      change: change,
    );
  }
}

class ReceiptLine {
  final String name;
  final int quantity;
  final double price;
  final double total;
  const ReceiptLine({
    required this.name,
    required this.quantity,
    required this.price,
    required this.total,
  });
}

const Map<String, String> _payNames = {
  'cash': 'Наличные',
  'card': 'Карта',
  'transfer': 'Перевод',
  'debt': 'В долг',
  'free': 'Бесплатно',
};

/// Построение PDF-документа чека. Узкая страница = термолента.
Future<pw.Document> buildReceiptPdf({
  required ReceiptData data,
  required ReceiptSettings settings,
  bool kitchen = false,
}) async {
  // Для термобумаги ширина ~ paper_mm, высота — авто (мы укажем большую,
  // обрежется при печати; для предпросмотра примем ~ содержимое).
  final paperMm = settings.paperWidth.mm;
  final pageFormat = PdfPageFormat(
    paperMm * PdfPageFormat.mm,
    297 * PdfPageFormat.mm, // рендерим до A4, печать на термопринтере сама
                            // обрежет по длине бумаги.
    marginAll: 4 * PdfPageFormat.mm,
  );
  final font = await PdfGoogleFonts.notoSansRegular();
  final fontBold = await PdfGoogleFonts.notoSansBold();

  final df = DateFormat('yyyy-MM-dd  HH:mm');
  final currency = settings.currency;

  final doc = pw.Document();
  doc.addPage(
    pw.Page(
      pageFormat: pageFormat,
      theme: pw.ThemeData.withFont(base: font, bold: fontBold),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Center(child: pw.Text(settings.header,
              style: pw.TextStyle(font: fontBold, fontSize: 14))),
          if (settings.subHeader.isNotEmpty)
            pw.Center(child: pw.Text(settings.subHeader,
                style: const pw.TextStyle(fontSize: 8))),
          if (settings.address.isNotEmpty)
            pw.Center(child: pw.Text(settings.address,
                style: const pw.TextStyle(fontSize: 8))),
          if (settings.phone.isNotEmpty)
            pw.Center(child: pw.Text('тел.: ${settings.phone}',
                style: const pw.TextStyle(fontSize: 8))),
          pw.SizedBox(height: 4),
          if (kitchen)
            pw.Center(
              child: pw.Text('КУХНЯ — #${data.receiptNumber}',
                  style: pw.TextStyle(font: fontBold, fontSize: 13)),
            )
          else
            _kv('Чек №', data.receiptNumber, fontBold),
          _kv('Дата', df.format(data.dateTime), fontBold),
          if (data.waiterName != null && data.waiterName!.isNotEmpty)
            _kv('Официант', data.waiterName!, fontBold),
          if (data.tableNumber != null)
            _kv('Стол', '#${data.tableNumber}', fontBold),
          if (data.orderType == 'takeaway')
            _kv('Тип', 'Навынос', fontBold),
          pw.SizedBox(height: 3),
          pw.Divider(height: 1, borderStyle: pw.BorderStyle.dashed),
          pw.SizedBox(height: 3),
          // Позиции
          pw.Table(
            columnWidths: {
              0: const pw.FlexColumnWidth(4),
              1: const pw.FlexColumnWidth(1),
              2: const pw.FlexColumnWidth(2),
            },
            children: [
              for (final it in data.items)
                pw.TableRow(children: [
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 1),
                    child: pw.Text(it.name,
                        style: const pw.TextStyle(fontSize: 9)),
                  ),
                  pw.Text('x${it.quantity}',
                      style: const pw.TextStyle(fontSize: 9),
                      textAlign: pw.TextAlign.center),
                  pw.Text(
                    kitchen
                        ? ''
                        : '${it.total.toStringAsFixed(2)} $currency',
                    style: const pw.TextStyle(fontSize: 9),
                    textAlign: pw.TextAlign.right,
                  ),
                ]),
            ],
          ),
          pw.SizedBox(height: 3),
          pw.Divider(height: 1, borderStyle: pw.BorderStyle.dashed),
          if (!kitchen) ...[
            pw.SizedBox(height: 3),
            _kv('Подытог',
                '${data.subtotal.toStringAsFixed(2)} $currency', fontBold),
            if (data.discount > 0)
              _kv('Скидка',
                  '-${data.discount.toStringAsFixed(2)} $currency', fontBold),
            if (data.serviceFee > 0)
              _kv('Сервис',
                  '+${data.serviceFee.toStringAsFixed(2)} $currency', fontBold),
            pw.SizedBox(height: 2),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('ИТОГО',
                    style: pw.TextStyle(font: fontBold, fontSize: 12)),
                pw.Text('${data.total.toStringAsFixed(2)} $currency',
                    style: pw.TextStyle(font: fontBold, fontSize: 12)),
              ],
            ),
            pw.SizedBox(height: 3),
            _kv('Оплата',
                _payNames[data.paymentMethod] ?? data.paymentMethod, fontBold),
            if (data.clientName != null && data.clientName!.isNotEmpty)
              _kv('Клиент', data.clientName!, fontBold),
            if (data.received != null)
              _kv('Получено',
                  '${data.received!.toStringAsFixed(2)} $currency', fontBold),
            if (data.change != null && data.change! > 0)
              _kv('Сдача',
                  '${data.change!.toStringAsFixed(2)} $currency', fontBold),
            pw.SizedBox(height: 6),
            if (settings.footer.isNotEmpty)
              pw.Center(
                child: pw.Text(settings.footer,
                    style: const pw.TextStyle(fontSize: 8)),
              ),
          ],
        ],
      ),
    ),
  );
  return doc;
}

pw.Widget _kv(String k, String v, pw.Font bold) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 1),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(k,
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
        pw.Text(v, style: pw.TextStyle(fontSize: 9, font: bold)),
      ],
    ),
  );
}

/// Печать или сохранение чека. Если [autoPrintOnly] — печатает тихо на
/// последний выбранный принтер, иначе открывает системный диалог.
class ReceiptPrinter {
  /// Напечатать чек. Если в настройках выбран конкретный
  /// принтер (`printerUrl` непустой) — PDF уходит туда
  /// напрямую без системного диалога. Иначе —
  /// открывается диалог выбора принтера.
  static Future<bool> print(
    ReceiptData data,
    ReceiptSettings settings, {
    bool kitchen = false,
  }) async {
    final doc = await buildReceiptPdf(
        data: data, settings: settings, kitchen: kitchen);
    final name = kitchen
        ? 'Kitchen-${data.receiptNumber}'
        : 'Receipt-${data.receiptNumber}';
    final format = PdfPageFormat(
      settings.paperWidth.mm * PdfPageFormat.mm,
      297 * PdfPageFormat.mm,
    );
    if (settings.printerUrl.isNotEmpty) {
      try {
        return await Printing.directPrintPdf(
          printer: Printer(
            url: settings.printerUrl,
            name: settings.printerName.isEmpty
                ? settings.printerUrl
                : settings.printerName,
          ),
          onLayout: (_) async => doc.save(),
          name: name,
          format: format,
        );
      } catch (_) {
        // Если прямая печать не сработала — фолбэк на диалог.
      }
    }
    return Printing.layoutPdf(
      onLayout: (_) async => doc.save(),
      name: name,
      format: format,
    );
  }

  /// Список доступных системных принтеров для UI выбора в
  /// настройках печати. На системах без службы печати —
  /// пустой список.
  static Future<List<Printer>> listPrinters() async {
    try {
      return await Printing.listPrinters();
    } catch (_) {
      return const [];
    }
  }

  /// Сохранить PDF-файл чека и вернуть путь.
  static Future<String> saveAsPdf(
    ReceiptData data,
    ReceiptSettings settings, {
    bool kitchen = false,
  }) async {
    final doc = await buildReceiptPdf(
        data: data, settings: settings, kitchen: kitchen);
    final dir = await getApplicationDocumentsDirectory();
    final sub = Directory('${dir.path}${Platform.pathSeparator}CafeOS-Receipts');
    if (!sub.existsSync()) sub.createSync(recursive: true);
    final name = kitchen
        ? 'kitchen-${data.receiptNumber}.pdf'
        : 'receipt-${data.receiptNumber}.pdf';
    final file = File('${sub.path}${Platform.pathSeparator}$name');
    await file.writeAsBytes(await doc.save());
    return file.path;
  }

  /// Вспомогательный метод: если в настройках `autoPrint=true` И
  /// выбран принтер — печатаем напрямую (тихо, без диалога). Если
  /// `autoPrint=true`, но принтер не выбран — открываем системный
  /// диалог печати (в нём же можно «Сохранить как PDF»). Если
  /// `autoPrint=false` — только сохраняем PDF на диск, без всяких
  /// диалогов и звуков.
  static Future<void> handlePayment(
    ReceiptData data,
    ReceiptSettings settings,
  ) async {
    if (settings.autoPrint) {
      try {
        await print(data, settings);
        return;
      } catch (_) {
        // падаем к сохранению в PDF, чтобы чек не потерялся
      }
    }
    try {
      await saveAsPdf(data, settings);
    } catch (_) {
      // ни напечатать ни сохранить — молча проглотим; ошибку
      // вызывающий код уже показал бы через ScaffoldMessenger.
    }
  }
}

/// Заглушка чтобы линтер не тревожил неиспользуемый импорт rootBundle —
/// оставим для будущих шаблонов (логотип из assets).
// ignore: unused_element
Future<void> _noop() async => rootBundle.toString();
