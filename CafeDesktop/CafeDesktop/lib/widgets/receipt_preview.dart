import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/models/money.dart';
import '../core/pdf_export.dart';

/// Образец данных чека для конструктора. Используется живой preview в
/// диалоге настроек, а также кнопкой «Тест печати» в `PdfExport`.
class _SampleItem {
  const _SampleItem(this.name, this.qty, this.subtotal);
  final String name;
  final double qty;
  final double subtotal;
}

const List<_SampleItem> _sampleItems = [
  _SampleItem('Плов с курицей', 2, 80),
  _SampleItem('Чай чёрный', 1, 8),
  _SampleItem('Хлеб', 3, 6),
];

/// Живой просмотр чека на основе [ReceiptPrefs]. Рендер максимально близок к
/// PDF-экспорту (`PdfExport.printReceipt`): моноширинный шрифт, центрированная
/// шапка, таблица позиций, итоги, подвал «Спасибо». Ширина блока подбирается
/// под `paperWidth` (58 мм / 80 мм / A4 → ~210 мм).
class ReceiptPreview extends StatelessWidget {
  const ReceiptPreview({
    super.key,
    required this.prefs,
    this.orgName = 'CaféOS',
    this.tableLabel = '№ 4',
    this.waiterName = 'Мырат Мырадов',
    this.receiptNumber = 'R-2024-000123',
    this.orderId = 123,
  });

  final ReceiptPrefs prefs;
  final String orgName;
  final String tableLabel;
  final String waiterName;
  final String receiptNumber;
  final int orderId;

  @override
  Widget build(BuildContext context) {
    // Подбираем ширину «бумажки» под ленту. Логические пиксели ≈ мм * 3.6.
    double paperWidth;
    switch (prefs.paperWidth) {
      case '58':
        paperWidth = 220;
        break;
      case '80':
        paperWidth = 300;
        break;
      default:
        paperWidth = 360;
    }
    final isNarrow = prefs.isNarrow;

    final cs = Theme.of(context).colorScheme;
    final mono = const TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: ['Courier New', 'Courier', 'DejaVu Sans Mono'],
      fontSize: 11,
      height: 1.2,
      color: Colors.black87,
    );
    final bold = mono.copyWith(fontWeight: FontWeight.w700);
    final big = mono.copyWith(
      fontSize: isNarrow ? 14 : 18,
      fontWeight: FontWeight.w700,
    );
    final sub = mono.copyWith(fontSize: isNarrow ? 9 : 10);

    final df = DateFormat('yyyy-MM-dd HH:mm');
    final now = df.format(DateTime.now());
    final cur = prefs.currency.isEmpty ? 'm' : prefs.currency;

    final items = _sampleItems;
    final subtotal = items.fold<double>(0, (s, it) => s + it.subtotal);
    const discount = 10.0;
    const serviceFee = 0.0;
    final total = subtotal - discount + serviceFee;

    Widget center(String text, [TextStyle? style]) =>
        Center(child: Text(text, textAlign: TextAlign.center, style: style ?? mono));

    Widget logo() {
      if (!prefs.showLogo) return const SizedBox.shrink();
      if (prefs.logoPath.isEmpty) return const SizedBox.shrink();
      try {
        final f = File(prefs.logoPath);
        if (!f.existsSync()) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Center(
            child: Image.file(
              f,
              height: isNarrow ? 36 : 56,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        );
      } catch (_) {
        return const SizedBox.shrink();
      }
    }

    Widget itemRow(_SampleItem it) {
      // 4 / 1.5 / 2 — те же пропорции, что и в PDF.
      final qtyTxt = it.qty == it.qty.toInt() ? '${it.qty.toInt()}' : '${it.qty}';
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 8, child: Text(it.name, style: mono)),
            Expanded(
                flex: 3,
                child: Text(qtyTxt,
                    textAlign: TextAlign.right, style: mono)),
            Expanded(
                flex: 4,
                child: Text('${formatMoney(it.subtotal, suffix: '')} $cur',
                    textAlign: TextAlign.right, style: mono)),
          ],
        ),
      );
    }

    Widget totalLine(String label, String value, {bool emphasized = false}) {
      final s = emphasized ? big : bold;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 1),
        child: Row(children: [
          Expanded(child: Text(label, style: s)),
          Text(value, style: s),
        ]),
      );
    }

    Widget metaRow(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 1),
          child: Row(children: [
            SizedBox(width: isNarrow ? 70 : 90, child: Text(label, style: bold)),
            Expanded(child: Text(value, style: mono)),
          ]),
        );

    Widget divider() => const Padding(
          padding: EdgeInsets.symmetric(vertical: 4),
          child: DottedLine(),
        );

    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(16),
      alignment: Alignment.topCenter,
      child: SingleChildScrollView(
        child: Container(
          width: paperWidth,
          padding: EdgeInsets.symmetric(
              horizontal: isNarrow ? 10 : 16, vertical: isNarrow ? 12 : 18),
          decoration: BoxDecoration(
            color: const Color(0xFFFDFDF5),
            borderRadius: BorderRadius.circular(2),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x33000000), blurRadius: 8, offset: Offset(0, 2)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              logo(),
              center(orgName, big),
              if (prefs.titleSub.isNotEmpty) center(prefs.titleSub, sub),
              if (prefs.showAddress && prefs.address.isNotEmpty)
                center(prefs.address, sub),
              if (prefs.showPhone && prefs.phone.isNotEmpty)
                center('тел. ${prefs.phone}', sub),
              const SizedBox(height: 4),
              center('Чек $receiptNumber', sub),
              divider(),
              metaRow('Заказ №', '$orderId'),
              if (prefs.showTable && tableLabel.isNotEmpty)
                metaRow('Стол', tableLabel),
              if (prefs.showWaiter && waiterName.isNotEmpty)
                metaRow('Официант', waiterName),
              metaRow('Дата', now),
              metaRow('Оплата', 'Наличные'),
              const SizedBox(height: 6),
              Container(
                color: const Color(0xFFEDEDE3),
                padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
                child: Row(children: [
                  Expanded(flex: 8, child: Text('Блюдо', style: bold)),
                  Expanded(
                      flex: 3,
                      child: Text('Кол-во',
                          textAlign: TextAlign.right, style: bold)),
                  Expanded(
                      flex: 4,
                      child: Text('Сумма',
                          textAlign: TextAlign.right, style: bold)),
                ]),
              ),
              ...items.map(itemRow),
              divider(),
              totalLine('Подытог',
                  '${formatMoney(subtotal, suffix: '')} $cur'),
              if (discount > 0)
                totalLine('Скидка',
                    '− ${formatMoney(discount, suffix: '')} $cur'),
              if (serviceFee > 0)
                totalLine('Сервисный сбор',
                    '+ ${formatMoney(serviceFee, suffix: '')} $cur'),
              totalLine('ИТОГО', '${formatMoney(total, suffix: '')} $cur',
                  emphasized: true),
              const SizedBox(height: 10),
              if (prefs.showThanks && prefs.thanks.isNotEmpty)
                center(prefs.thanks, bold),
            ],
          ),
        ),
      ),
    );
  }
}

/// Простая пунктирная линия для имитации разделителей термопечати.
class DottedLine extends StatelessWidget {
  const DottedLine({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (_, c) {
      const dashWidth = 4.0;
      const gap = 3.0;
      final count = (c.maxWidth / (dashWidth + gap)).floor();
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(
          count,
          (_) => const SizedBox(
            width: dashWidth,
            height: 1,
            child: DecoratedBox(
                decoration: BoxDecoration(color: Colors.black54)),
          ),
        ),
      );
    });
  }
}
