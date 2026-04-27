import 'dart:io';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'api/dashboard_api.dart';
import 'api/shift_api.dart';
import 'models/money.dart';
import 'models/order.dart';
import 'models/receipt.dart';
import 'models/report.dart';

/// Настройки чека (ключи совпадают с PyQt QSettings + KV-сервером).
///
/// Создаётся из `Map<String,String>` полученной из `GET /hr/settings`
/// (см. `SettingsApi.list()`). Все поля опциональны — при отсутствии
/// применяются безопасные значения по-умолчанию.
class ReceiptPrefs {
  const ReceiptPrefs({
    this.paperWidth = '80',
    this.showLogo = true,
    this.showAddress = true,
    this.showPhone = true,
    this.showWaiter = true,
    this.showTable = true,
    this.showThanks = true,
    this.titleSub = '',
    this.address = '',
    this.phone = '',
    this.thanks = 'Спасибо за посещение!',
    this.logoPath = '',
    this.currency = 'm',
    this.printerUrl = '',
    this.printerName = '',
  });

  final String paperWidth; // 58 | 80 | A4
  final bool showLogo;
  final bool showAddress;
  final bool showPhone;
  final bool showWaiter;
  final bool showTable;
  final bool showThanks;
  final String titleSub;
  final String address;
  final String phone;
  final String thanks;
  final String logoPath;
  final String currency;
  /// URL принтера (formats: ipp://…, файл-устройство и т.д.). Если задан,
  /// `_send`/`printReceipt` печатают напрямую без диалога.
  final String printerUrl;
  /// Человекочитаемое имя принтера (для UI). Не используется для печати.
  final String printerName;

  /// Формат страницы PDF в зависимости от ширины ленты.
  ///
  /// Для термоленты (58/80 мм) высоту задаём конечной (3000 мм). Бесконечная
  /// высота `double.infinity` валит ассерт `pw.MultiPage` и `pw.Page`
  /// (см. `pdf` пакет, multi_page.dart:221), из-за чего падала печать чека.
  /// На реальной термопечати длина ленты «непрерывная» — драйвер сам режет
  /// по концу контента; запас в 3000 мм покрывает любой разумный чек.
  PdfPageFormat get pageFormat {
    switch (paperWidth) {
      case '58':
        return const PdfPageFormat(
            58 * PdfPageFormat.mm, 3000 * PdfPageFormat.mm,
            marginAll: 4 * PdfPageFormat.mm);
      case '80':
        return const PdfPageFormat(
            80 * PdfPageFormat.mm, 3000 * PdfPageFormat.mm,
            marginAll: 5 * PdfPageFormat.mm);
      default:
        return PdfPageFormat.a4;
    }
  }

  bool get isNarrow => paperWidth == '58' || paperWidth == '80';

  static bool _bool(String? raw, {bool def = false}) {
    if (raw == null || raw.isEmpty) return def;
    final s = raw.toLowerCase();
    return s == '1' || s == 'true' || s == 'yes' || s == 'on';
  }

  factory ReceiptPrefs.fromKv(Map<String, String> kv) => ReceiptPrefs(
        paperWidth: (kv['paper_width']?.isNotEmpty ?? false)
            ? kv['paper_width']!
            : '80',
        showLogo: _bool(kv['chk_logo'], def: true),
        showAddress: _bool(kv['chk_address'], def: true),
        showPhone: _bool(kv['chk_phone'], def: true),
        showWaiter: _bool(kv['chk_waiter'], def: true),
        showTable: _bool(kv['chk_table'], def: true),
        showThanks: _bool(kv['chk_thanks'], def: true),
        titleSub: kv['receipt_title_sub'] ?? '',
        address:
            kv['receipt_address'] ?? kv['cafe_address'] ?? '',
        phone: kv['receipt_phone'] ?? kv['cafe_phone'] ?? '',
        thanks: kv['receipt_thanks']?.isNotEmpty == true
            ? kv['receipt_thanks']!
            : (kv['receipt_footer']?.isNotEmpty == true
                ? kv['receipt_footer']!
                : 'Спасибо за посещение!'),
        logoPath: kv['receipt_logo_path'] ?? '',
        currency: kv['receipt_currency']?.isNotEmpty == true
            ? kv['receipt_currency']!
            : (kv['currency']?.isNotEmpty == true
                ? kv['currency']!
                : 'm'),
        // Если в настройках стоит «всегда системный диалог», очищаем
        // printerUrl для печати чека — `_send` тогда покажет диалог,
        // а не будет молча гнать на сохранённый принтер.
        printerUrl: _bool(kv['print_use_dialog'])
            ? ''
            : (kv['printer_url'] ?? ''),
        printerName: kv['printer_name'] ?? '',
      );
}

/// Сервис PDF-экспорта для админки. Все отчёты строятся через `pdf`
/// + `printing`, печатаются в системный диалог Windows (можно выбрать
/// «Microsoft Print to PDF» для сохранения).
class PdfExport {
  // Глобальные настройки печати, заполняются при загрузке настроек
  // (см. `printingDefaultsSyncProvider` в `core/api/settings_api.dart`).
  // Используются `_send`, когда конкретный `printerUrl` не указан —
  // отчёты (Z-отчёт, дневной/период, список заказов, кухонный талон)
  // тогда тоже идут напрямую на выбранный принтер, а не в системный
  // диалог. Если включён `print_use_dialog`, [_defaultUseDialog]=true
  // и `_send` всегда показывает диалог.
  static String _defaultPrinterUrl = '';
  static bool _defaultUseDialog = false;

  /// Установить глобальные дефолты печати (вызывается из провайдера
  /// при загрузке настроек). Передавать `printerUrl=''` корректно —
  /// тогда отчёты пойдут в системный диалог.
  static void setPrintingDefaults({
    required String printerUrl,
    required bool useDialog,
  }) {
    _defaultPrinterUrl = printerUrl;
    _defaultUseDialog = useDialog;
  }

  /// Z-отчёт по смене: шапка + агрегаты + разбивка по способам оплаты.
  static Future<void> printShiftReport({
    required DashboardSnapshot data,
    required ShiftStatus shift,
    String orgName = 'CaféOS',
  }) async {
    final fonts = await _fonts();
    final df = DateFormat('yyyy-MM-dd HH:mm');
    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: fonts.$1, bold: fonts.$2),
        margin: const pw.EdgeInsets.all(28),
        build: (_) => [
          _header(orgName, 'Z-отчёт по смене', fonts.$2),
          pw.SizedBox(height: 6),
          _metaRow('Дата', data.date.isEmpty ? '—' : data.date, fonts.$2),
          _metaRow('Статус смены', shift.isOpen ? 'ОТКРЫТА' : 'ЗАКРЫТА',
              fonts.$2),
          if (shift.openedBy != null && shift.openedBy!.isNotEmpty)
            _metaRow('Открыл', shift.openedBy!, fonts.$2),
          if (shift.openedAt != null && shift.openedAt!.isNotEmpty)
            _metaRow(
                'Начало', df.format(
                DateTime.tryParse(shift.openedAt!) ?? DateTime.now()),
                fonts.$2),
          pw.SizedBox(height: 14),
          _sectionTitle('Основные показатели', fonts.$2),
          _kpiTable(data, fonts.$2),
          pw.SizedBox(height: 14),
          _sectionTitle('Разбивка по оплатам', fonts.$2),
          _paymentTable(data, fonts.$2),
          pw.SizedBox(height: 14),
          _sectionTitle('Задолженности', fonts.$2),
          _debtsTable(data, fonts.$2),
          pw.SizedBox(height: 20),
          pw.Divider(height: 1),
          pw.SizedBox(height: 4),
          pw.Text('Итого к внесению в кассу: ${_fm(data.cash)} m',
              style: pw.TextStyle(font: fonts.$2, fontSize: 12)),
          pw.SizedBox(height: 32),
          _signatureRow(fonts.$2),
          _footer(fonts.$1),
        ],
      ),
    );
    await _send(doc, 'Z-report-${data.date}');
  }

  /// Дневной финансовый отчёт (выручка / оплаты / долги / расходы /
  /// чистая прибыль).
  static Future<void> printDailyFinance({
    required DashboardSnapshot data,
    String orgName = 'CaféOS',
  }) async {
    final fonts = await _fonts();
    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: fonts.$1, bold: fonts.$2),
        margin: const pw.EdgeInsets.all(28),
        build: (_) => [
          _header(orgName, 'Дневной финансовый отчёт', fonts.$2),
          _metaRow('Дата', data.date.isEmpty ? '—' : data.date, fonts.$2),
          _metaRow('Чеков пробито', data.ordersCount.toString(), fonts.$2),
          pw.SizedBox(height: 14),
          _sectionTitle('Выручка', fonts.$2),
          _kpiTable(data, fonts.$2),
          pw.SizedBox(height: 10),
          _sectionTitle('Оплаты', fonts.$2),
          _paymentTable(data, fonts.$2),
          pw.SizedBox(height: 10),
          _sectionTitle('Расходы и прибыль', fonts.$2),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            columnWidths: const {
              0: pw.FlexColumnWidth(3),
              1: pw.FlexColumnWidth(1),
            },
            children: [
              _trow('Расходы', _fm(data.totalExpenses), fonts.$2),
              _trow('Скидки', _fm(data.totalDiscounts), fonts.$2),
              _trow('Чистая прибыль',
                  _fm(data.netProfit), fonts.$2, emphasized: true),
            ],
          ),
          pw.SizedBox(height: 14),
          _sectionTitle('Задолженности на конец дня', fonts.$2),
          _debtsTable(data, fonts.$2),
          _footer(fonts.$1),
        ],
      ),
    );
    await _send(doc, 'finance-${data.date}');
  }

  /// Список заказов за период. Принимает уже загруженные `OrderDTO`.
  static Future<void> printOrdersList({
    required List<OrderDTO> orders,
    required String periodFrom,
    required String periodTo,
    String orgName = 'CaféOS',
    String scope = 'Все',
  }) async {
    final fonts = await _fonts();
    final doc = pw.Document();
    final total = orders.fold<double>(
        0, (a, o) => a + o.finalAmount);
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: fonts.$1, bold: fonts.$2),
        margin: const pw.EdgeInsets.all(24),
        build: (_) => [
          _header(orgName, 'Заказы за период', fonts.$2),
          _metaRow('Период', '$periodFrom — $periodTo', fonts.$2),
          _metaRow('Фильтр', scope, fonts.$2),
          _metaRow('Всего заказов', orders.length.toString(), fonts.$2),
          _metaRow('Общая сумма', '${_fm(total)} m', fonts.$2),
          pw.SizedBox(height: 12),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
            columnWidths: const {
              0: pw.FlexColumnWidth(1),
              1: pw.FlexColumnWidth(1.2),
              2: pw.FlexColumnWidth(2.4),
              3: pw.FlexColumnWidth(2.2),
              4: pw.FlexColumnWidth(1.6),
              5: pw.FlexColumnWidth(1.8),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                children: [
                  _th('№', fonts.$2),
                  _th('Стол', fonts.$2),
                  _th('Официант', fonts.$2),
                  _th('Статус', fonts.$2),
                  _th('Оплата', fonts.$2),
                  _th('Сумма', fonts.$2, align: pw.TextAlign.right),
                ],
              ),
              for (final o in orders)
                pw.TableRow(children: [
                  _td('#${o.orderNumber}', fonts.$1),
                  _td(
                      o.table != null
                          ? '${o.table!.number}'
                          : '—',
                      fonts.$1),
                  _td(o.waiter?.fullName ?? '—', fonts.$1),
                  _td(_statusLabel(o.status), fonts.$1),
                  _td(_payLabel(o.paymentMethod?.api), fonts.$1),
                  _td('${_fm(o.finalAmount)} m', fonts.$1,
                      align: pw.TextAlign.right),
                ]),
            ],
          ),
          _footer(fonts.$1),
        ],
      ),
    );
    await _send(doc, 'orders-$periodFrom-$periodTo');
  }

  /// Чек оплаченного заказа. Если передан [prefs], применяются все настройки
  /// чека (логотип/адрес/телефон/ширина ленты/валюта/текст «Спасибо»/...) —
  /// иначе используются безопасные значения по-умолчанию (A4, orgName,
  /// currency="m"). Ключи в KV совпадают с PyQt — см. [ReceiptPrefs.fromKv].
  static Future<void> printReceipt({
    required Receipt receipt,
    String orgName = 'CaféOS',
    String currency = 'm',
    ReceiptPrefs? prefs,
    String? tableLabel,
    /// Принудительно открыть диалог печати/сохранения, игнорируя
    /// `printer_url` из настроек. Используется кнопкой «Сохранить PDF».
    bool forceDialog = false,
    /// Сохранить чек как PDF-файл (через системный share-диалог), не
    /// печатать. Перебивает [forceDialog].
    bool saveAsPdf = false,
  }) async {
    final fonts = await _fonts();
    final df = DateFormat('yyyy-MM-dd HH:mm');
    final p = prefs ?? const ReceiptPrefs();
    final cur = prefs != null ? p.currency : currency;
    final doc = pw.Document();

    // Опциональный логотип — читаем файл с диска (Windows/Linux/macOS).
    pw.MemoryImage? logo;
    if (p.showLogo && p.logoPath.isNotEmpty) {
      try {
        final f = File(p.logoPath);
        if (await f.exists()) {
          logo = pw.MemoryImage(await f.readAsBytes());
        }
      } catch (_) {
        logo = null;
      }
    }

    final isNarrow = p.isNarrow;

    pw.Widget buildBody() => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            if (logo != null)
              pw.Center(
                child: pw.Container(
                  height: isNarrow ? 40 : 56,
                  child: pw.Image(logo),
                ),
              ),
            if (logo != null) pw.SizedBox(height: 4),
            pw.Center(
              child: pw.Text(orgName,
                  style: pw.TextStyle(
                      font: fonts.$2, fontSize: isNarrow ? 14 : 20)),
            ),
            if (p.titleSub.isNotEmpty)
              pw.Center(
                child: pw.Text(p.titleSub,
                    style: pw.TextStyle(
                        fontSize: isNarrow ? 9 : 11)),
              ),
            if (p.showAddress && p.address.isNotEmpty)
              pw.Center(
                child: pw.Text(p.address,
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(fontSize: isNarrow ? 8 : 10)),
              ),
            if (p.showPhone && p.phone.isNotEmpty)
              pw.Center(
                child: pw.Text('тел. ${p.phone}',
                    style: pw.TextStyle(fontSize: isNarrow ? 8 : 10)),
              ),
            pw.SizedBox(height: 4),
            pw.Center(
              child: pw.Text('Чек ${receipt.receiptNumber}',
                  style: pw.TextStyle(fontSize: isNarrow ? 9 : 11)),
            ),
            pw.Divider(height: 10),
            _metaRow('Заказ №', receipt.orderId.toString(), fonts.$2),
            if (p.showTable && tableLabel != null && tableLabel.isNotEmpty)
              _metaRow('Стол', tableLabel, fonts.$2),
            if (p.showWaiter && receipt.waiterName != null)
              _metaRow('Официант', receipt.waiterName!, fonts.$2),
            if (receipt.createdAt != null)
              _metaRow('Дата', df.format(receipt.createdAt!.toLocal()),
                  fonts.$2),
            if (receipt.clientName != null && receipt.clientName!.isNotEmpty)
              _metaRow('Клиент', receipt.clientName!, fonts.$2),
            _metaRow('Оплата', _payLabel(receipt.paymentMethod), fonts.$2),
            pw.SizedBox(height: 8),
            pw.Table(
              columnWidths: const {
                0: pw.FlexColumnWidth(4),
                1: pw.FlexColumnWidth(1.5),
                2: pw.FlexColumnWidth(2),
              },
              children: [
                pw.TableRow(
                  decoration:
                      const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    _th('Блюдо', fonts.$2),
                    _th('Кол-во', fonts.$2, align: pw.TextAlign.right),
                    _th('Сумма', fonts.$2, align: pw.TextAlign.right),
                  ],
                ),
                for (final it in receipt.items)
                  pw.TableRow(children: [
                    _td(it.name, fonts.$1),
                    _td(_qty(it.quantity), fonts.$1,
                        align: pw.TextAlign.right),
                    _td('${_fm(it.subtotal)} $cur', fonts.$1,
                        align: pw.TextAlign.right),
                  ]),
              ],
            ),
            pw.Divider(height: 10),
            _totalLine('Подытог', '${_fm(receipt.subtotal)} $cur', fonts.$2),
            if (receipt.discount > 0)
              _totalLine(
                  'Скидка', '− ${_fm(receipt.discount)} $cur', fonts.$2),
            if (receipt.serviceFee > 0)
              _totalLine('Сервисный сбор',
                  '+ ${_fm(receipt.serviceFee)} $cur', fonts.$2),
            _totalLine('ИТОГО', '${_fm(receipt.total)} $cur', fonts.$2,
                emphasized: true),
            pw.SizedBox(height: 12),
            if (p.showThanks && p.thanks.isNotEmpty)
              pw.Center(
                child: pw.Text(p.thanks,
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                        font: fonts.$2,
                        fontSize: isNarrow ? 10 : 11)),
              ),
          ],
        );

    if (isNarrow) {
      doc.addPage(
        pw.MultiPage(
          pageFormat: p.pageFormat,
          theme: pw.ThemeData.withFont(base: fonts.$1, bold: fonts.$2),
          margin: const pw.EdgeInsets.symmetric(
              horizontal: 4 * PdfPageFormat.mm,
              vertical: 4 * PdfPageFormat.mm),
          build: (_) => [buildBody()],
        ),
      );
    } else {
      doc.addPage(
        pw.Page(
          pageFormat: p.pageFormat,
          theme: pw.ThemeData.withFont(base: fonts.$1, bold: fonts.$2),
          margin: const pw.EdgeInsets.all(32),
          build: (_) => buildBody(),
        ),
      );
    }
    final fileName = 'receipt-${receipt.receiptNumber}';
    if (saveAsPdf) {
      await _sharePdf(doc, fileName);
    } else {
      await _send(doc, fileName,
          format: p.pageFormat,
          printerUrl: p.printerUrl,
          forceDialog: forceDialog);
    }
  }

  /// Тестовый чек на основе фиктивного заказа. Используется конструктором
  /// чеков в Настройках, чтобы оператор мог распечатать пример без
  /// реального заказа в БД.
  static Future<void> printSampleReceipt({
    required ReceiptPrefs prefs,
    String orgName = 'CaféOS',
  }) async {
    final sample = Receipt(
      id: 0,
      orderId: 123,
      receiptNumber: 'R-SAMPLE-001',
      items: const [
        ReceiptItem(
            name: 'Плов с курицей', quantity: 2, price: 40, subtotal: 80),
        ReceiptItem(name: 'Чай чёрный', quantity: 1, price: 8, subtotal: 8),
        ReceiptItem(name: 'Хлеб', quantity: 3, price: 2, subtotal: 6),
      ],
      subtotal: 94,
      discount: 10,
      serviceFee: 0,
      total: 84,
      paymentMethod: 'cash',
      dayDate: DateFormat('yyyy-MM-dd').format(DateTime.now()),
      waiterId: 1,
      waiterName: 'Мырат Мырадов',
      clientName: 'Тест',
      createdAt: DateTime.now(),
    );
    await printReceipt(
      receipt: sample,
      orgName: orgName,
      prefs: prefs,
      tableLabel: '4',
    );
  }

  /// KOT (Kitchen Order Ticket) — талон для кухни без цен.
  static Future<void> printKitchenTicket({
    required OrderDTO order,
    String orgName = 'CaféOS',
  }) async {
    final fonts = await _fonts();
    final df = DateFormat('HH:mm');
    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: fonts.$1, bold: fonts.$2),
        margin: const pw.EdgeInsets.all(28),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Center(
              child: pw.Text('КУХНЯ',
                  style: pw.TextStyle(font: fonts.$2, fontSize: 28)),
            ),
            pw.SizedBox(height: 6),
            pw.Center(
              child: pw.Text('Заказ #${order.orderNumber}',
                  style: pw.TextStyle(font: fonts.$2, fontSize: 18)),
            ),
            pw.Divider(height: 14),
            _metaRow(
                order.table != null && order.table!.isCabin
                    ? 'Место'
                    : 'Стол',
                order.table != null
                    ? order.table!.displayLabel
                    : (order.type == OrderType.takeaway ? 'Навынос' : '—'),
                fonts.$2),
            if (order.waiter != null)
              _metaRow('Официант', order.waiter!.fullName, fonts.$2),
            _metaRow('Время', df.format(DateTime.now()), fonts.$2),
            if (order.comment != null && order.comment!.isNotEmpty)
              _metaRow('Комментарий', order.comment!, fonts.$2),
            pw.SizedBox(height: 14),
            pw.Divider(height: 1),
            pw.SizedBox(height: 8),
            for (final it in order.items.where((i) => !i.isCancelled))
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 4),
                child: pw.Row(
                  children: [
                    pw.SizedBox(
                      width: 50,
                      child: pw.Text('×${_qty(it.quantity)}',
                          style: pw.TextStyle(font: fonts.$2, fontSize: 18)),
                    ),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(it.name,
                              style: pw.TextStyle(
                                  font: fonts.$2, fontSize: 14)),
                          if (it.comment != null && it.comment!.isNotEmpty)
                            pw.Text('— ${it.comment!}',
                                style: const pw.TextStyle(
                                    fontSize: 10, color: PdfColors.grey700)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
    await _send(doc, 'kitchen-${order.orderNumber}');
  }

  static pw.Widget _totalLine(String k, String v, pw.Font bold,
          {bool emphasized = false}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(k,
                style: pw.TextStyle(
                    font: emphasized ? bold : null,
                    fontSize: emphasized ? 13 : 11)),
            pw.Text(v,
                style: pw.TextStyle(
                    font: emphasized ? bold : null,
                    fontSize: emphasized ? 13 : 11)),
          ],
        ),
      );

  static String _qty(double q) =>
      q.truncateToDouble() == q ? q.toStringAsFixed(0) : q.toStringAsFixed(2);

  /// Отчёт за день (выручка / прибыль / оплаты / официанты / топ блюд).
  static Future<void> printDayReport({
    required DayReport r,
    String orgName = 'CaféOS',
  }) async {
    final fonts = await _fonts();
    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: fonts.$1, bold: fonts.$2),
        margin: const pw.EdgeInsets.all(28),
        build: (_) => [
          _header(orgName, 'Отчёт за день', fonts.$2),
          _metaRow('Дата', r.date, fonts.$2),
          _metaRow('Чеков', r.ordersCount.toString(), fonts.$2),
          _metaRow('Активных заказов', r.activeOrders.toString(), fonts.$2),
          pw.SizedBox(height: 12),
          _sectionTitle('Основные показатели', fonts.$2),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            columnWidths: const {
              0: pw.FlexColumnWidth(3),
              1: pw.FlexColumnWidth(1),
            },
            children: [
              _trow('Выручка', _fm(r.totalRevenue), fonts.$2,
                  emphasized: true),
              _trow('Чистая прибыль', _fm(r.netProfit), fonts.$2,
                  emphasized: true),
              _trow('Средний чек', _fm(r.avgCheck), fonts.$2),
              _trow('Скидки', _fm(r.totalDiscounts), fonts.$2),
              _trow('Сервисный сбор', _fm(r.serviceFeeTotal), fonts.$2),
              _trow('В долг', _fm(r.totalDebt), fonts.$2),
              _trow('Расходы', _fm(r.totalExpenses), fonts.$2),
            ],
          ),
          pw.SizedBox(height: 12),
          _sectionTitle('Оплаты', fonts.$2),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            columnWidths: const {
              0: pw.FlexColumnWidth(3),
              1: pw.FlexColumnWidth(1),
            },
            children: [
              _trow('Наличные', _fm(r.cash), fonts.$2),
              _trow('Карта', _fm(r.card), fonts.$2),
              _trow('Перевод', _fm(r.transfer), fonts.$2),
              _trow('Заказов в зале', r.dineCount.toString(), fonts.$2),
              _trow('Навынос', r.takeawayCount.toString(), fonts.$2),
            ],
          ),
          if (r.byWaiter.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            _sectionTitle('По официантам', fonts.$2),
            pw.Table(
              border:
                  pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
              columnWidths: const {
                0: pw.FlexColumnWidth(4),
                1: pw.FlexColumnWidth(1.2),
                2: pw.FlexColumnWidth(2),
              },
              children: [
                pw.TableRow(
                  decoration:
                      const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    _th('Имя', fonts.$2),
                    _th('Заказов', fonts.$2,
                        align: pw.TextAlign.right),
                    _th('Выручка', fonts.$2, align: pw.TextAlign.right),
                  ],
                ),
                for (final w in r.byWaiter)
                  pw.TableRow(children: [
                    _td(w.name, fonts.$1),
                    _td(w.orders.toString(), fonts.$1,
                        align: pw.TextAlign.right),
                    _td(_fm(w.revenue), fonts.$1,
                        align: pw.TextAlign.right),
                  ]),
              ],
            ),
          ],
          if (r.topDishes.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            _sectionTitle('Топ блюд', fonts.$2),
            pw.Table(
              border:
                  pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
              columnWidths: const {
                0: pw.FlexColumnWidth(4),
                1: pw.FlexColumnWidth(1.3),
              },
              children: [
                pw.TableRow(
                  decoration:
                      const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    _th('Блюдо', fonts.$2),
                    _th('Кол-во', fonts.$2, align: pw.TextAlign.right),
                  ],
                ),
                for (final d in r.topDishes.take(15))
                  pw.TableRow(children: [
                    _td(d.name, fonts.$1),
                    _td(_qty(d.count), fonts.$1,
                        align: pw.TextAlign.right),
                  ]),
              ],
            ),
          ],
          _footer(fonts.$1),
        ],
      ),
    );
    await _send(doc, 'day-report-${r.date}');
  }

  /// Отчёт по сотрудникам за период.
  static Future<void> printPeriodReport({
    required String from,
    required String to,
    required ExpensesReport expenses,
    required List<EmployeeSummary> employees,
    String orgName = 'CaféOS',
  }) async {
    final fonts = await _fonts();
    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: fonts.$1, bold: fonts.$2),
        margin: const pw.EdgeInsets.all(24),
        build: (_) => [
          _header(orgName, 'Отчёт за период', fonts.$2),
          _metaRow('Период', '$from — $to', fonts.$2),
          pw.SizedBox(height: 12),
          _sectionTitle('Расходы', fonts.$2),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            columnWidths: const {
              0: pw.FlexColumnWidth(3),
              1: pw.FlexColumnWidth(1),
            },
            children: [
              _trow('Зарплаты', _fm(expenses.salary), fonts.$2),
              _trow('Авансы', _fm(expenses.advance), fonts.$2),
              _trow('Премии', _fm(expenses.bonus), fonts.$2),
              _trow('Штрафы', _fm(expenses.penalty), fonts.$2),
              _trow('Итого', _fm(expenses.totalExpense), fonts.$2,
                  emphasized: true),
            ],
          ),
          if (employees.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            _sectionTitle('Сотрудники', fonts.$2),
            pw.Table(
              border:
                  pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
              columnWidths: const {
                0: pw.FlexColumnWidth(3),
                1: pw.FlexColumnWidth(1),
                2: pw.FlexColumnWidth(1),
                3: pw.FlexColumnWidth(1.4),
                4: pw.FlexColumnWidth(1.4),
                5: pw.FlexColumnWidth(1.4),
                6: pw.FlexColumnWidth(1.4),
              },
              children: [
                pw.TableRow(
                  decoration:
                      const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    _th('Имя', fonts.$2),
                    _th('Зак.', fonts.$2, align: pw.TextAlign.right),
                    _th('Столов', fonts.$2, align: pw.TextAlign.right),
                    _th('Выручка', fonts.$2, align: pw.TextAlign.right),
                    _th('Начисл.', fonts.$2, align: pw.TextAlign.right),
                    _th('Выплач.', fonts.$2, align: pw.TextAlign.right),
                    _th('Остаток', fonts.$2, align: pw.TextAlign.right),
                  ],
                ),
                for (final e in employees)
                  pw.TableRow(children: [
                    _td(e.name, fonts.$1),
                    _td(e.ordersCount.toString(), fonts.$1,
                        align: pw.TextAlign.right),
                    _td(e.tablesServed.toString(), fonts.$1,
                        align: pw.TextAlign.right),
                    _td(_fm(e.revenue), fonts.$1,
                        align: pw.TextAlign.right),
                    _td(_fm(e.earned), fonts.$1,
                        align: pw.TextAlign.right),
                    _td(_fm(e.paid), fonts.$1,
                        align: pw.TextAlign.right),
                    _td(_fm(e.balance), fonts.$1,
                        align: pw.TextAlign.right),
                  ]),
              ],
            ),
          ],
          _footer(fonts.$1),
        ],
      ),
    );
    await _send(doc, 'period-report-$from-$to');
  }

  /// Отчёт «Аналитика» за N дней: KPI + серия «выручка/прибыль/заказы»
  /// по дням + топ блюд.
  static Future<void> printAnalyticsReport({
    required int days,
    required List<DayReport> series,
    String orgName = 'CaféOS',
  }) async {
    if (series.isEmpty) return;
    final fonts = await _fonts();
    final doc = pw.Document();
    final revenue =
        series.fold<double>(0, (a, d) => a + d.totalRevenue.toDouble());
    final profit =
        series.fold<double>(0, (a, d) => a + d.netProfit.toDouble());
    final orders = series.fold<int>(0, (a, d) => a + d.ordersCount);
    // Агрегируем топ блюд по всему периоду.
    final dishMap = <String, double>{};
    for (final d in series) {
      for (final t in d.topDishes) {
        dishMap[t.name] = (dishMap[t.name] ?? 0) + t.count;
      }
    }
    final top = dishMap.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: fonts.$1, bold: fonts.$2),
        margin: const pw.EdgeInsets.all(24),
        build: (_) => [
          _header(orgName, 'Аналитика за $days дн.', fonts.$2),
          _metaRow('Период',
              '${series.first.date} — ${series.last.date}', fonts.$2),
          pw.SizedBox(height: 12),
          _sectionTitle('Итого за период', fonts.$2),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            columnWidths: const {
              0: pw.FlexColumnWidth(3),
              1: pw.FlexColumnWidth(1),
            },
            children: [
              _trow('Выручка', _fm(revenue), fonts.$2, emphasized: true),
              _trow('Чистая прибыль', _fm(profit), fonts.$2,
                  emphasized: true),
              _trow('Всего заказов', orders.toString(), fonts.$2),
              _trow('Средняя выручка в день',
                  _fm(revenue / series.length), fonts.$2),
            ],
          ),
          pw.SizedBox(height: 12),
          _sectionTitle('По дням', fonts.$2),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
            columnWidths: const {
              0: pw.FlexColumnWidth(2),
              1: pw.FlexColumnWidth(1.6),
              2: pw.FlexColumnWidth(1.6),
              3: pw.FlexColumnWidth(1),
            },
            children: [
              pw.TableRow(
                decoration:
                    const pw.BoxDecoration(color: PdfColors.grey200),
                children: [
                  _th('Дата', fonts.$2),
                  _th('Выручка', fonts.$2, align: pw.TextAlign.right),
                  _th('Прибыль', fonts.$2, align: pw.TextAlign.right),
                  _th('Заказов', fonts.$2, align: pw.TextAlign.right),
                ],
              ),
              for (final d in series)
                pw.TableRow(children: [
                  _td(d.date, fonts.$1),
                  _td(_fm(d.totalRevenue), fonts.$1,
                      align: pw.TextAlign.right),
                  _td(_fm(d.netProfit), fonts.$1,
                      align: pw.TextAlign.right),
                  _td(d.ordersCount.toString(), fonts.$1,
                      align: pw.TextAlign.right),
                ]),
            ],
          ),
          if (top.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            _sectionTitle('Топ блюд', fonts.$2),
            pw.Table(
              border:
                  pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
              columnWidths: const {
                0: pw.FlexColumnWidth(4),
                1: pw.FlexColumnWidth(1.3),
              },
              children: [
                pw.TableRow(
                  decoration:
                      const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    _th('Блюдо', fonts.$2),
                    _th('Кол-во', fonts.$2,
                        align: pw.TextAlign.right),
                  ],
                ),
                for (final e in top.take(20))
                  pw.TableRow(children: [
                    _td(e.key, fonts.$1),
                    _td(_qty(e.value), fonts.$1,
                        align: pw.TextAlign.right),
                  ]),
              ],
            ),
          ],
          _footer(fonts.$1),
        ],
      ),
    );
    await _send(doc,
        'analytics-$days-${series.first.date}-${series.last.date}');
  }

  // ---------- внутренняя кухня ----------

  static Future<(pw.Font, pw.Font)> _fonts() async => (
        await PdfGoogleFonts.notoSansRegular(),
        await PdfGoogleFonts.notoSansBold(),
      );

  static pw.Widget _header(String org, String title, pw.Font bold) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(org, style: pw.TextStyle(font: bold, fontSize: 14)),
            pw.Text(
                'Сформировано: '
                '${DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now())}',
                style: const pw.TextStyle(
                    fontSize: 9, color: PdfColors.grey700)),
          ],
        ),
        pw.SizedBox(height: 4),
        pw.Text(title, style: pw.TextStyle(font: bold, fontSize: 20)),
        pw.Divider(height: 12),
      ],
    );
  }

  static pw.Widget _sectionTitle(String s, pw.Font bold) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 6),
        child: pw.Text(s, style: pw.TextStyle(font: bold, fontSize: 12)),
      );

  static pw.Widget _metaRow(String k, String v, pw.Font bold) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 1),
        child: pw.Row(children: [
          pw.SizedBox(
              width: 120,
              child: pw.Text(k,
                  style: const pw.TextStyle(
                      fontSize: 10, color: PdfColors.grey700))),
          pw.Text(v, style: pw.TextStyle(font: bold, fontSize: 10)),
        ]),
      );

  static pw.Widget _kpiTable(DashboardSnapshot d, pw.Font bold) {
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
      columnWidths: const {
        0: pw.FlexColumnWidth(3),
        1: pw.FlexColumnWidth(1),
      },
      children: [
        _trow('Выручка (оплачено)', _fm(d.totalRevenue), bold, emphasized: true),
        _trow('Активные заказы', d.activeOrdersCount.toString(), bold),
        _trow('Средний чек', _fm(d.avgCheck), bold),
        _trow('Скидки', _fm(d.totalDiscounts), bold),
      ],
    );
  }

  static pw.Widget _paymentTable(DashboardSnapshot d, pw.Font bold) {
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
      columnWidths: const {
        0: pw.FlexColumnWidth(3),
        1: pw.FlexColumnWidth(1),
      },
      children: [
        _trow('Наличные', _fm(d.cash), bold),
        _trow('Карта', _fm(d.card), bold),
        _trow('Перевод', _fm(d.transfer), bold),
      ],
    );
  }

  static pw.Widget _debtsTable(DashboardSnapshot d, pw.Font bold) {
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
      columnWidths: const {
        0: pw.FlexColumnWidth(3),
        1: pw.FlexColumnWidth(1),
      },
      children: [
        _trow('Клиенты нам должны', _fm(d.clientDebtTotal), bold),
        _trow('Мы должны поставщикам', _fm(d.supplierDebtTotal), bold),
      ],
    );
  }

  static pw.TableRow _trow(String k, String v, pw.Font bold,
      {bool emphasized = false}) {
    return pw.TableRow(children: [
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        child: pw.Text(k,
            style: pw.TextStyle(fontSize: 10, font: emphasized ? bold : null)),
      ),
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        child: pw.Text(v,
            style: pw.TextStyle(
                fontSize: 10, font: emphasized ? bold : null),
            textAlign: pw.TextAlign.right),
      ),
    ]);
  }

  static pw.Widget _signatureRow(pw.Font bold) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          _signBlock('Кассир', bold),
          _signBlock('Администратор', bold),
        ],
      );

  static pw.Widget _signBlock(String role, pw.Font bold) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Container(width: 180, height: 1, color: PdfColors.black),
        pw.SizedBox(height: 2),
        pw.Text(role,
            style: pw.TextStyle(
                font: bold, fontSize: 10, color: PdfColors.grey700)),
      ],
    );
  }

  static pw.Widget _footer(pw.Font font) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 14),
      child: pw.Text('CaféOS — автоматически сгенерировано',
          style: pw.TextStyle(
              font: font, fontSize: 8, color: PdfColors.grey600)),
    );
  }

  static pw.Widget _th(String s, pw.Font bold,
          {pw.TextAlign align = pw.TextAlign.left}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: pw.Text(s,
            style: pw.TextStyle(font: bold, fontSize: 9),
            textAlign: align),
      );

  static pw.Widget _td(String s, pw.Font font,
          {pw.TextAlign align = pw.TextAlign.left}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        child: pw.Text(s,
            style: pw.TextStyle(font: font, fontSize: 9), textAlign: align),
      );

  static String _fm(Money m) =>
      NumberFormat('#,##0.00', 'ru_RU').format(m.toDouble());

  static String _statusLabel(OrderStatus s) {
    switch (s) {
      case OrderStatus.newOrder:
        return 'Новый';
      case OrderStatus.cooking:
        return 'В готовке';
      case OrderStatus.ready:
        return 'Готов';
      case OrderStatus.paid:
        return 'Оплачен';
      case OrderStatus.debt:
        return 'В долг';
      case OrderStatus.free:
        return 'Бесплатно';
      case OrderStatus.cancelled:
        return 'Отменён';
    }
  }

  static String _payLabel(String? p) {
    switch (p) {
      case 'cash':
        return 'Наличные';
      case 'card':
        return 'Карта';
      case 'transfer':
        return 'Перевод';
      case 'debt':
        return 'В долг';
      case 'free':
        return 'Бесплатно';
      default:
        return '—';
    }
  }

  /// Универсальная отправка PDF на печать.
  ///
  /// Если в настройках выбран конкретный принтер (`printer_url`) — печатаем
  /// напрямую без системного диалога. Иначе показываем стандартный
  /// диалог печати (там же можно выбрать «Сохранить как PDF»).
  /// При [forceDialog]=true диалог показывается всегда, независимо
  /// от настроек — это используется кнопкой «Сохранить PDF».
  static Future<void> _send(
    pw.Document doc,
    String name, {
    PdfPageFormat? format,
    String? printerUrl,
    bool forceDialog = false,
  }) async {
    final fmt = format ?? PdfPageFormat.a4;
    // Принудительно диалог: либо по запросу вызывающего кода
    // (кнопка «Сохранить PDF»), либо если в настройках стоит
    // `print_use_dialog=1`.
    final dialog = forceDialog || _defaultUseDialog;
    // URL принтера: явно переданный имеет приоритет, иначе берём
    // глобальный дефолт из настроек. Пустая строка → системный диалог.
    final url = (printerUrl != null && printerUrl.isNotEmpty)
        ? printerUrl
        : _defaultPrinterUrl;
    if (!dialog && url.isNotEmpty) {
      try {
        await Printing.directPrintPdf(
          printer: Printer(url: url),
          onLayout: (_) async => doc.save(),
          name: name,
          format: fmt,
        );
        return;
      } catch (_) {
        // Если прямая печать не сработала (драйвер недоступен / IP-принтер
        // выключен) — fallback на системный диалог печати.
      }
    }
    await Printing.layoutPdf(
      onLayout: (_) async => doc.save(),
      name: name,
      format: fmt,
    );
  }

  /// Сохранить документ как PDF через диалог «share/save».
  static Future<void> _sharePdf(pw.Document doc, String name) async {
    final bytes = await doc.save();
    await Printing.sharePdf(bytes: bytes, filename: '$name.pdf');
  }

  /// Список доступных системных принтеров (для UI выбора в настройках).
  /// На системах без службы печати возвращает пустой список.
  static Future<List<Printer>> listPrinters() async {
    try {
      return await Printing.listPrinters();
    } catch (_) {
      return const [];
    }
  }
}
