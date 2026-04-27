import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../core/api/settings_api.dart';
import '../../core/pdf_export.dart';

/// Простой диалог «Настройка печати»: выбор принтера + способа печати +
/// тестовая печать. Это отдельный пункт в настройках (а «Конструктор чеков»
/// продолжает отвечать за оформление чека: ширину, логотип, заголовки и т.д.).
class PrintDeviceDialog extends ConsumerStatefulWidget {
  const PrintDeviceDialog({super.key});

  @override
  ConsumerState<PrintDeviceDialog> createState() => _PrintDeviceDialogState();
}

class _PrintDeviceDialogState extends ConsumerState<PrintDeviceDialog> {
  String _printerUrl = '';
  String _printerName = '';
  bool _autoPrint = false;
  bool _useDialog = false; // true = всегда системный диалог печати
  List<Printer> _printers = const [];
  bool _loading = true;
  bool _saving = false;
  bool _testing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final api = ref.read(settingsApiProvider);
      final all = await api.list();
      final list = await PdfExport.listPrinters();
      if (!mounted) return;
      setState(() {
        _printerUrl = all['printer_url'] ?? '';
        _printerName = all['printer_name'] ?? '';
        _autoPrint = (all['auto_print'] ?? '0') == '1';
        _useDialog = (all['print_use_dialog'] ?? '0') == '1';
        _printers = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _refreshPrinters() async {
    setState(() => _loading = true);
    final list = await PdfExport.listPrinters();
    if (!mounted) return;
    setState(() {
      _printers = list;
      _loading = false;
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final api = ref.read(settingsApiProvider);
      await api.set('printer_url', _printerUrl);
      await api.set('printer_name', _printerName);
      await api.set('auto_print', _autoPrint ? '1' : '0');
      await api.set('print_use_dialog', _useDialog ? '1' : '0');
      // Сбрасываем кеши настроек, иначе `pay_dialog` продолжит читать
      // старое значение `auto_print` и после оплаты будет показывать
      // диалог-просмотр чека вместо тихой печати.
      ref.invalidate(allSettingsProvider);
      ref.invalidate(receiptPrefsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Сохранено')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _testPrint() async {
    setState(() => _testing = true);
    try {
      final api = ref.read(settingsApiProvider);
      final kv = await api.list();
      // Подменяем printer_url согласно текущему выбору в диалоге, чтобы
      // тестовая печать ушла на тот принтер, который пользователь
      // только что выбрал, даже если ещё не нажал «Сохранить».
      final patched = Map<String, String>.from(kv);
      patched['printer_url'] = _useDialog ? '' : _printerUrl;
      patched['printer_name'] = _printerName;
      final prefs = ReceiptPrefs.fromKv(patched);
      await PdfExport.printSampleReceipt(
        prefs: prefs,
        orgName: kv['cafe_name']?.isNotEmpty == true
            ? kv['cafe_name']!
            : 'CaféOS',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ошибка печати: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: _loading
              ? const SizedBox(
                  height: 200,
                  child: Center(child: CircularProgressIndicator()),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.print_outlined),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Настройка печати',
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.w600),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Закрыть',
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_error != null) ...[
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: cs.errorContainer,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          _error!,
                          style: TextStyle(color: cs.onErrorContainer),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Text(
                      'Принтер по умолчанию',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: _resolveValue(),
                            isExpanded: true,
                            decoration: const InputDecoration(
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: _items(),
                            onChanged: _useDialog
                                ? null
                                : (v) {
                                    if (v == null) return;
                                    setState(() {
                                      if (v == '__none') {
                                        _printerUrl = '';
                                        _printerName = '';
                                      } else {
                                        final p = _printers.firstWhere(
                                            (x) => x.url == v,
                                            orElse: () => Printer(url: v));
                                        _printerUrl = p.url;
                                        _printerName = p.name;
                                      }
                                    });
                                  },
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          tooltip: 'Обновить список',
                          onPressed: _refreshPrinters,
                          icon: const Icon(Icons.refresh),
                        ),
                      ],
                    ),
                    if (_printerName.isNotEmpty &&
                        !_printers.any((p) => p.url == _printerUrl)) ...[
                      const SizedBox(height: 4),
                      Text(
                        '$_printerName (недоступен сейчас)',
                        style: TextStyle(color: cs.error, fontSize: 12),
                      ),
                    ],
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _useDialog,
                      onChanged: (v) => setState(() => _useDialog = v),
                      title: const Text('Всегда показывать системный диалог'),
                      subtitle: const Text(
                          'Если выключено — печать сразу на выбранный принтер'),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _autoPrint,
                      onChanged: (v) => setState(() => _autoPrint = v),
                      title: const Text('Печать без подтверждения'),
                      subtitle: const Text(
                          'После закрытия заказа чек уходит на принтер сразу, '
                          'окно оплаты закрывается автоматически'),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: cs.secondaryContainer.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline,
                              size: 18, color: cs.onSecondaryContainer),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Для термопринтера (POS, 58/80 мм) выберите '
                              'ширину ленты в «Конструкторе чека». Для '
                              'обычного офисного принтера (Canon, HP, '
                              'Epson и т.п.) поставьте там же «A4».',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: cs.onSecondaryContainer),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: _testing ? null : _testPrint,
                          icon: _testing
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.print),
                          label: const Text('Тестовая печать'),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: _saving
                              ? null
                              : () => Navigator.of(context).pop(),
                          child: const Text('Отмена'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          onPressed: _saving ? null : _save,
                          icon: _saving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white))
                              : const Icon(Icons.save),
                          label: const Text('Сохранить'),
                        ),
                      ],
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  String _resolveValue() {
    if (_printerUrl.isEmpty) return '__none';
    if (_printers.any((p) => p.url == _printerUrl)) return _printerUrl;
    return _printerUrl; // отображаем как есть, чтобы не сбросить выбор
  }

  List<DropdownMenuItem<String>> _items() {
    final out = <DropdownMenuItem<String>>[
      const DropdownMenuItem(
        value: '__none',
        child: Text('Системный диалог печати'),
      ),
    ];
    for (final p in _printers) {
      out.add(DropdownMenuItem(
        value: p.url,
        child: Text(p.name, overflow: TextOverflow.ellipsis),
      ));
    }
    if (_printerUrl.isNotEmpty &&
        !_printers.any((p) => p.url == _printerUrl)) {
      out.add(DropdownMenuItem(
        value: _printerUrl,
        child: Text('$_printerName (недоступен)',
            style: const TextStyle(fontStyle: FontStyle.italic)),
      ));
    }
    return out;
  }
}
