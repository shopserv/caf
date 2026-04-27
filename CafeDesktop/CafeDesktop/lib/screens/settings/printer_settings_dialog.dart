import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../core/api/settings_api.dart';
import '../../core/pdf_export.dart';
import '../../core/theme.dart';
import '../../widgets/receipt_preview.dart';
import '../../core/layout.dart';

/// Конструктор чеков. Слева — форма настроек, справа — живой preview
/// (термолента 58/80 мм или A4) с примером заказа. Любое изменение поля
/// мгновенно отображается в preview, что заменяет «слепое» сохранение.
///
/// Ключи KV совпадают с PyQt (QSettings):
/// paper_width, auto_print, print_preview, print_kitchen,
/// chk_logo/address/phone/waiter/table/thanks,
/// receipt_title_sub, receipt_address, receipt_phone, receipt_thanks,
/// receipt_logo_path, receipt_currency.
///
/// Значения хранятся на сервере через `PUT /hr/settings/{key}`; PDF-экспорт
/// (`pdf_export.dart`) читает эти же ключи перед формированием чека.
class PrinterSettingsDialog extends ConsumerStatefulWidget {
  const PrinterSettingsDialog({super.key});

  @override
  ConsumerState<PrinterSettingsDialog> createState() =>
      _PrinterSettingsDialogState();
}

class _PrinterSettingsDialogState
    extends ConsumerState<PrinterSettingsDialog> {
  static const _widthOptions = ['58', '80', 'A4'];

  String _paperWidth = '80';
  bool _autoPrint = false;
  bool _printPreview = true;
  bool _printKitchen = false;
  // Принтер по умолчанию: пустой URL = «Системный диалог печати».
  String _printerUrl = '';
  String _printerName = '';
  List<Printer> _availablePrinters = const [];
  bool _printersLoaded = false;
  bool _showLogo = true;
  bool _showAddress = true;
  bool _showPhone = true;
  bool _showWaiter = true;
  bool _showTable = true;
  bool _showThanks = true;

  late final TextEditingController _titleSub;
  late final TextEditingController _address;
  late final TextEditingController _phone;
  late final TextEditingController _thanks;
  late final TextEditingController _logoPath;
  late final TextEditingController _currency;
  late final TextEditingController _orgName;

  bool _loading = true;
  bool _saving = false;
  bool _testing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _titleSub = TextEditingController();
    _address = TextEditingController();
    _phone = TextEditingController();
    _thanks = TextEditingController();
    _logoPath = TextEditingController();
    _currency = TextEditingController();
    _orgName = TextEditingController();
    // Перерисовываем preview на каждое изменение текста.
    for (final c in [
      _titleSub,
      _address,
      _phone,
      _thanks,
      _logoPath,
      _currency,
      _orgName,
    ]) {
      c.addListener(() {
        if (mounted) setState(() {});
      });
    }
    _load();
    _loadPrinters();
  }

  Future<void> _loadPrinters() async {
    final list = await PdfExport.listPrinters();
    if (!mounted) return;
    setState(() {
      _availablePrinters = list;
      _printersLoaded = true;
    });
  }

  @override
  void dispose() {
    _titleSub.dispose();
    _address.dispose();
    _phone.dispose();
    _thanks.dispose();
    _logoPath.dispose();
    _currency.dispose();
    _orgName.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final api = ref.read(settingsApiProvider);
      final all = await api.list();
      if (!mounted) return;
      setState(() {
        _paperWidth = _widthOptions.contains(all['paper_width'])
            ? all['paper_width']!
            : '80';
        _autoPrint = _bool(all['auto_print']);
        _printPreview = _bool(all['print_preview'], def: true);
        _printKitchen = _bool(all['print_kitchen']);
        _printerUrl = all['printer_url'] ?? '';
        _printerName = all['printer_name'] ?? '';
        _showLogo = _bool(all['chk_logo'], def: true);
        _showAddress = _bool(all['chk_address'], def: true);
        _showPhone = _bool(all['chk_phone'], def: true);
        _showWaiter = _bool(all['chk_waiter'], def: true);
        _showTable = _bool(all['chk_table'], def: true);
        _showThanks = _bool(all['chk_thanks'], def: true);
        _titleSub.text = all['receipt_title_sub'] ?? '';
        _address.text =
            all['receipt_address'] ?? all['cafe_address'] ?? '';
        _phone.text = all['receipt_phone'] ?? all['cafe_phone'] ?? '';
        _thanks.text = all['receipt_thanks'] ?? 'Спасибо за посещение!';
        _logoPath.text = all['receipt_logo_path'] ?? '';
        _currency.text =
            all['receipt_currency'] ?? all['currency'] ?? 'm';
        _orgName.text = all['cafe_name'] ?? 'CaféOS';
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

  static bool _bool(String? raw, {bool def = false}) {
    if (raw == null || raw.isEmpty) return def;
    final s = raw.toLowerCase();
    return s == '1' || s == 'true' || s == 'yes' || s == 'on';
  }

  /// Текущее состояние формы → ReceiptPrefs для preview/тестовой печати.
  ReceiptPrefs _currentPrefs() => ReceiptPrefs(
        paperWidth: _paperWidth,
        showLogo: _showLogo,
        showAddress: _showAddress,
        showPhone: _showPhone,
        showWaiter: _showWaiter,
        showTable: _showTable,
        showThanks: _showThanks,
        titleSub: _titleSub.text,
        address: _address.text,
        phone: _phone.text,
        thanks: _thanks.text,
        logoPath: _logoPath.text,
        currency: _currency.text.isEmpty ? 'm' : _currency.text,
        printerUrl: _printerUrl,
        printerName: _printerName,
      );

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final api = ref.read(settingsApiProvider);
      Future<void> set(String key, String value) => api.set(key, value);
      await Future.wait([
        set('paper_width', _paperWidth),
        set('auto_print', _autoPrint ? '1' : '0'),
        set('print_preview', _printPreview ? '1' : '0'),
        set('print_kitchen', _printKitchen ? '1' : '0'),
        set('printer_url', _printerUrl),
        set('printer_name', _printerName),
        set('chk_logo', _showLogo ? '1' : '0'),
        set('chk_address', _showAddress ? '1' : '0'),
        set('chk_phone', _showPhone ? '1' : '0'),
        set('chk_waiter', _showWaiter ? '1' : '0'),
        set('chk_table', _showTable ? '1' : '0'),
        set('chk_thanks', _showThanks ? '1' : '0'),
        set('receipt_title_sub', _titleSub.text.trim()),
        set('receipt_address', _address.text.trim()),
        set('receipt_phone', _phone.text.trim()),
        set('receipt_thanks', _thanks.text.trim()),
        set('receipt_logo_path', _logoPath.text.trim()),
        set('receipt_currency', _currency.text.trim()),
      ]);
      if (!mounted) return;
      // Закрываем диалог ДО инвалидации — иначе родительский экран
      // начинает rebuild во время анимации закрытия.
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop(true);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      ref.invalidate(allSettingsProvider);
      ref.invalidate(receiptPrefsProvider);
      messenger.showSnackBar(
        const SnackBar(content: Text('Настройки чека сохранены')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка сохранения: $e')));
    }
  }

  /// Печать тестового чека через стандартный диалог печати.
  /// Используем тот же путь кода, что и реальный чек: `PdfExport`
  /// генерирует PDF с применёнными prefs.
  Future<void> _testPrint() async {
    setState(() => _testing = true);
    try {
      await PdfExport.printSampleReceipt(
        prefs: _currentPrefs(),
        orgName: _orgName.text.isEmpty ? 'CaféOS' : _orgName.text,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка печати: $e')));
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: adaptiveDialogConstraints(context, maxWidth: 1200, maxHeight: 820),
        child: Column(
          children: [
            AppBar(
              title: const Text('Настройки печати'),
              automaticallyImplyLeading: false,
              actions: [
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(child: Text(_error!))
                      : _buildSplitBody(),
            ),
            if (!_loading && _error == null) _buildFooter(context),
          ],
        ),
      ),
    );
  }

  Widget _buildFooter(BuildContext context) => Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            OutlinedButton.icon(
              onPressed: _saving || _testing ? null : _testPrint,
              icon: _testing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.print_outlined),
              label: const Text('Печать тестового чека'),
            ),
            const Spacer(),
            TextButton(
              onPressed: _saving ? null : () => Navigator.of(context).pop(),
              child: const Text('Отмена'),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: const Text('Сохранить'),
            ),
          ],
        ),
      );

  Widget _buildSplitBody() {
    return LayoutBuilder(builder: (_, c) {
      final wide = c.maxWidth > 880;
      final form = _buildForm();
      final preview = _buildPreview();
      if (!wide) {
        // Узкое окно — preview уезжает вниз, чтобы не ломать форму.
        return ListView(children: [
          form,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text('Предпросмотр чека', style: AppTextStyles.h3),
          ),
          SizedBox(height: 480, child: preview),
        ]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(flex: 6, child: form),
        const VerticalDivider(width: 1),
        Expanded(
          flex: 5,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(children: [
                Text('Предпросмотр', style: AppTextStyles.h3),
                const Spacer(),
                Text('Сейчас: $_paperWidth ${_paperWidth == 'A4' ? '' : 'мм'}',
                    style: AppTextStyles.captionOf(context)),
              ]),
            ),
            Expanded(child: preview),
          ]),
        ),
      ]);
    });
  }

  Widget _buildPreview() => ReceiptPreview(
        prefs: _currentPrefs(),
        orgName: _orgName.text.isEmpty ? 'CaféOS' : _orgName.text,
      );

  Future<void> _pickLogo() async {
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['png', 'jpg', 'jpeg'],
        dialogTitle: 'Выбрать логотип',
      );
      final path = res?.files.single.path;
      if (path == null || !mounted) return;
      setState(() => _logoPath.text = path);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Не удалось открыть: $e')));
    }
  }

  Widget _buildForm() {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      children: [
        const Text('Принтер', style: AppTextStyles.h3),
        const SizedBox(height: 8),
        _buildPrinterPicker(),
        const SizedBox(height: 16),
        const Text('Параметры печати', style: AppTextStyles.h3),
        const SizedBox(height: 8),
        InputDecorator(
          decoration: const InputDecoration(
            labelText: 'Ширина ленты / формат',
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _paperWidth,
              isDense: true,
              items: const [
                DropdownMenuItem(value: '58', child: Text('58 мм (термо)')),
                DropdownMenuItem(value: '80', child: Text('80 мм (термо)')),
                DropdownMenuItem(value: 'A4', child: Text('A4 (обычный)')),
              ],
              onChanged: (v) =>
                  setState(() => _paperWidth = v ?? _paperWidth),
            ),
          ),
        ),
        _check('Автоматически печатать чек при оплате', _autoPrint,
            (v) => setState(() => _autoPrint = v)),
        _check('Показывать предпросмотр перед печатью', _printPreview,
            (v) => setState(() => _printPreview = v)),
        _check('Печатать талон для кухни', _printKitchen,
            (v) => setState(() => _printKitchen = v)),
        const SizedBox(height: 16),
        const Text('Что показывать в чеке', style: AppTextStyles.h3),
        const SizedBox(height: 8),
        _check('Логотип', _showLogo, (v) => setState(() => _showLogo = v)),
        _check('Адрес', _showAddress, (v) => setState(() => _showAddress = v)),
        _check('Телефон', _showPhone, (v) => setState(() => _showPhone = v)),
        _check('Имя официанта', _showWaiter,
            (v) => setState(() => _showWaiter = v)),
        _check('Номер стола', _showTable,
            (v) => setState(() => _showTable = v)),
        _check('Текст «Спасибо»', _showThanks,
            (v) => setState(() => _showThanks = v)),
        const SizedBox(height: 16),
        const Text('Текст чека', style: AppTextStyles.h3),
        const SizedBox(height: 8),
        _tf(_titleSub, 'Подзаголовок',
            hint: 'напр. «Кафе-бар CaféOS»'),
        _tf(_address, 'Адрес',
            hint: 'г. Ашхабад, ул. ...', maxLines: 2),
        _tf(_phone, 'Телефон', hint: '+993 65 123 456'),
        _tf(_thanks, 'Текст «Спасибо»', maxLines: 2),
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _logoPath,
                  decoration: const InputDecoration(
                    labelText: 'Путь к логотипу (PNG/JPG)',
                    hintText: r'C:\CafeOS\logo.png',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'Выбрать файл…',
                icon: const Icon(Icons.folder_open_outlined),
                onPressed: _pickLogo,
              ),
              if (_logoPath.text.isNotEmpty)
                IconButton(
                  tooltip: 'Очистить',
                  icon: const Icon(Icons.clear),
                  onPressed: () => setState(() => _logoPath.clear()),
                ),
            ],
          ),
        ),
        _tf(_currency, 'Символ валюты', hint: 'm'),
      ],
    );
  }

  Widget _buildPrinterPicker() {
    if (!_printersLoaded) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: const [
            SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2)),
            SizedBox(width: 8),
            Text('Поиск доступных принтеров…'),
          ],
        ),
      );
    }
    // Если в настройках сохранён URL, которого нет в списке системы
    // (принтер выключен / переименован), всё равно держим его в значении.
    final currentInList =
        _availablePrinters.any((p) => p.url == _printerUrl);
    final items = <DropdownMenuItem<String>>[
      const DropdownMenuItem(
        value: '',
        child: Text('Системный диалог печати (по умолчанию)'),
      ),
      for (final p in _availablePrinters)
        DropdownMenuItem(
          value: p.url,
          child: Text(_printerLabel(p)),
        ),
      if (_printerUrl.isNotEmpty && !currentInList)
        DropdownMenuItem(
          value: _printerUrl,
          child: Text(
            _printerName.isNotEmpty
                ? '$_printerName (недоступен)'
                : '$_printerUrl (недоступен)',
          ),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InputDecorator(
          decoration: const InputDecoration(
            labelText: 'Принтер по умолчанию',
            helperText:
                'При выбранном принтере чек печатается без диалога. '
                '«Системный диалог печати» — показывает выбор каждый раз.',
            helperMaxLines: 3,
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _printerUrl,
              isDense: true,
              isExpanded: true,
              items: items,
              onChanged: (v) {
                final url = v ?? '';
                final p = _availablePrinters.firstWhere(
                  (e) => e.url == url,
                  orElse: () => Printer(url: url, name: _printerName),
                );
                setState(() {
                  _printerUrl = url;
                  _printerName = url.isEmpty ? '' : (p.name);
                });
              },
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            TextButton.icon(
              onPressed: _loadPrinters,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Обновить список'),
            ),
            if (_availablePrinters.isEmpty) ...[
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Принтеры не найдены — будет использован системный диалог.',
                  style: TextStyle(fontSize: 12, color: Colors.orange),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  String _printerLabel(Printer p) {
    final parts = <String>[
      if (p.name.isNotEmpty) p.name else p.url,
      if (p.isDefault) '(по умолчанию)',
    ];
    return parts.join(' ');
  }

  Widget _check(String label, bool value, ValueChanged<bool> onChanged) {
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(label),
      value: value,
      onChanged: (v) => onChanged(v ?? false),
      controlAffinity: ListTileControlAffinity.leading,
    );
  }

  Widget _tf(TextEditingController c, String label,
      {String? hint, int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: c,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
        ),
      ),
    );
  }
}
