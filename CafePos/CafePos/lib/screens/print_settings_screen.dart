import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../services/receipt_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Настройки печати / шаблона чека. Хранит данные в shared_preferences.
class PrintSettingsScreen extends StatefulWidget {
  const PrintSettingsScreen({super.key});

  @override
  State<PrintSettingsScreen> createState() => _PrintSettingsScreenState();
}

class _PrintSettingsScreenState extends State<PrintSettingsScreen> {
  ReceiptSettings? _s;
  final _header = TextEditingController();
  final _sub = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _footer = TextEditingController();
  final _currency = TextEditingController();
  PaperWidth _paper = PaperWidth.mm80;
  bool _auto = false;
  bool _loading = true;
  String _printerUrl = '';
  String _printerName = '';
  List<Printer> _printers = const [];
  bool _printersLoading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await ReceiptSettings.load();
    setState(() {
      _s = s;
      _paper = s.paperWidth;
      _auto = s.autoPrint;
      _header.text = s.header;
      _sub.text = s.subHeader;
      _address.text = s.address;
      _phone.text = s.phone;
      _footer.text = s.footer;
      _currency.text = s.currency;
      _printerUrl = s.printerUrl;
      _printerName = s.printerName;
      _loading = false;
    });
    _refreshPrinters();
  }

  Future<void> _refreshPrinters() async {
    setState(() => _printersLoading = true);
    final list = await ReceiptPrinter.listPrinters();
    if (!mounted) return;
    setState(() {
      _printers = list;
      _printersLoading = false;
    });
  }

  Future<void> _save() async {
    final next = _s!.copyWith(
      paperWidth: _paper,
      autoPrint: _auto,
      header: _header.text.trim(),
      subHeader: _sub.text.trim(),
      address: _address.text.trim(),
      phone: _phone.text.trim(),
      footer: _footer.text.trim(),
      currency: _currency.text.trim().isEmpty ? 'm' : _currency.text.trim(),
      printerUrl: _printerUrl,
      printerName: _printerName,
    );
    await next.save();
    setState(() => _s = next);
    if (!mounted) return;
    showToast(context, 'Настройки сохранены');
  }

  Future<void> _testPrint() async {
    final current = ReceiptSettings(
      paperWidth: _paper,
      autoPrint: _auto,
      header: _header.text,
      subHeader: _sub.text,
      address: _address.text,
      phone: _phone.text,
      footer: _footer.text,
      currency: _currency.text.isEmpty ? 'm' : _currency.text,
      printerUrl: _printerUrl,
      printerName: _printerName,
    );
    final data = ReceiptData(
      receiptNumber: 'TEST-0001',
      dateTime: DateTime.now(),
      waiterName: 'Тестовый кассир',
      tableNumber: 5,
      orderType: 'dine_in',
      paymentMethod: 'cash',
      clientName: null,
      items: const [
        ReceiptLine(name: 'Капучино', quantity: 2, price: 35, total: 70),
        ReceiptLine(name: 'Чизкейк', quantity: 1, price: 55, total: 55),
      ],
      subtotal: 125,
      discount: 0,
      serviceFee: 0,
      total: 125,
      received: 150,
      change: 25,
    );
    try {
      await ReceiptPrinter.print(data, current);
    } catch (e) {
      if (!mounted) return;
      showToast(context, 'Ошибка печати: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.gold));
    }
    return Padding(
      padding: const EdgeInsets.all(24),
      child: ListView(
        children: [
          const Text('Внешний вид',
              style: TextStyle(
                  color: AppColors.gold,
                  fontSize: 18,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          // Переключатель темы — light / dark / system. Одинаков с
          // десктопной версией, чтобы стиль на разных рабочих местах
          // совпадал.
          Consumer<AppThemeController>(
            builder: (_, ctl, __) => Row(
              children: [
                Text('Тема', style: TextStyle(color: AppColors.text)),
                const SizedBox(width: 16),
                SegmentedButton<ThemeMode>(
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text('Авто'),
                      icon: Icon(Icons.auto_mode_outlined),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      label: Text('Светлая'),
                      icon: Icon(Icons.light_mode_outlined),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      label: Text('Тёмная'),
                      icon: Icon(Icons.dark_mode_outlined),
                    ),
                  ],
                  selected: {ctl.mode},
                  onSelectionChanged: (s) => ctl.set(s.first),
                ),
              ],
            ),
          ),
          Divider(color: AppColors.border2, height: 32),
          const Text('Принтер',
              style: TextStyle(
                  color: AppColors.gold,
                  fontSize: 18,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          Row(
            children: [
              Text('Ширина ленты',
                  style: TextStyle(color: AppColors.text)),
              const SizedBox(width: 16),
              SegmentedButton<PaperWidth>(
                segments: const [
                  ButtonSegment(value: PaperWidth.mm58, label: Text('58 мм')),
                  ButtonSegment(value: PaperWidth.mm80, label: Text('80 мм')),
                ],
                selected: {_paper},
                onSelectionChanged: (s) => setState(() => _paper = s.first),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            title: Text('Автоматически печатать чек при оплате',
                style: TextStyle(color: AppColors.text)),
            subtitle: Text(
              'Если выключено — чек сохраняется в PDF в папке документов.',
              style: TextStyle(color: AppColors.textDim, fontSize: 12),
            ),
            value: _auto,
            activeColor: AppColors.gold,
            onChanged: (v) => setState(() => _auto = v),
          ),
          const SizedBox(height: 12),
          // Принтер по умолчанию. Если выбран конкретный принтер —
          // PDF уходит туда напрямую без системного диалога. Если
          // «Системный диалог» — каждый раз показывается окно выбора
          // (как раньше).
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 160,
                child: Text('Принтер по умолчанию',
                    style: TextStyle(color: AppColors.text)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<String>(
                      value: _printerUrl.isEmpty ? '' : _printerUrl,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text(
                              'Системный диалог (выбирать при печати)'),
                        ),
                        for (final p in _printers)
                          DropdownMenuItem(
                            value: p.url,
                            child: Text(
                              p.name.isEmpty ? p.url : p.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) {
                        setState(() {
                          _printerUrl = v ?? '';
                          if (_printerUrl.isEmpty) {
                            _printerName = '';
                          } else {
                            final found = _printers.firstWhere(
                              (e) => e.url == _printerUrl,
                              orElse: () => Printer(url: _printerUrl),
                            );
                            _printerName = found.name;
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed:
                              _printersLoading ? null : _refreshPrinters,
                          icon: _printersLoading
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.gold))
                              : const Icon(Icons.refresh, size: 18),
                          label: const Text('Обновить список'),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'POS-58/80, Canon, HP, Epson и т.п. — выберите '
                            'из списка чтобы печатать без диалога.',
                            style: TextStyle(
                                color: AppColors.textDim, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          Divider(color: AppColors.border2, height: 32),
          const Text('Шапка и подвал чека',
              style: TextStyle(
                  color: AppColors.gold,
                  fontSize: 18,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          _field('Название заведения', _header),
          _field('Подзаголовок', _sub),
          _field('Адрес', _address),
          _field('Телефон', _phone),
          _field('Подвал (благодарность)', _footer),
          _field('Валюта (символ)', _currency),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.gold,
                    foregroundColor: Colors.black,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: _save,
                  icon: const Icon(Icons.save),
                  label: const Text('Сохранить'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.text,
                    side: BorderSide(color: AppColors.border2),
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: _testPrint,
                  icon: const Icon(Icons.print_outlined),
                  label: const Text('Пробная печать'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _field(String label, TextEditingController c) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: c,
        style: TextStyle(color: AppColors.text),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: AppColors.textDim),
          filled: true,
          fillColor: AppColors.surface2,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: AppColors.border2),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: AppColors.border2),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: AppColors.gold),
          ),
        ),
      ),
    );
  }
}
