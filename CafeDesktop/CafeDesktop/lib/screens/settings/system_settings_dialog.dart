import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/settings_api.dart';
import '../../core/theme.dart';
import '../../core/layout.dart';

/// Диалог «Система» — налоги, смена, уведомления (портирует соотв. раздел
/// PyQt-настроек). Ключи KV совпадают с именами в PyQt/QSettings.
///
/// Сервер: `GET/PUT /hr/settings/{key}`.
class SystemSettingsDialog extends ConsumerStatefulWidget {
  const SystemSettingsDialog({super.key});

  @override
  ConsumerState<SystemSettingsDialog> createState() =>
      _SystemSettingsDialogState();
}

class _SystemSettingsDialogState extends ConsumerState<SystemSettingsDialog> {
  late final TextEditingController _taxPct;
  late final TextEditingController _shiftStart;
  late final TextEditingController _shiftAutoCloseHour;
  bool _ntfLowStock = true;
  bool _ntfNewOrder = true;
  bool _ntfDebt = true;
  bool _autoCloseShift = false;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _taxPct = TextEditingController();
    _shiftStart = TextEditingController();
    _shiftAutoCloseHour = TextEditingController();
    _load();
  }

  @override
  void dispose() {
    _taxPct.dispose();
    _shiftStart.dispose();
    _shiftAutoCloseHour.dispose();
    super.dispose();
  }

  static bool _bool(String? raw, {bool def = false}) {
    if (raw == null || raw.isEmpty) return def;
    final s = raw.toLowerCase();
    return s == '1' || s == 'true' || s == 'yes' || s == 'on';
  }

  Future<void> _load() async {
    try {
      final all = await ref.read(settingsApiProvider).list();
      if (!mounted) return;
      setState(() {
        _taxPct.text = all['tax_pct'] ?? '';
        _shiftStart.text = all['shift_start'] ?? '09:00';
        _shiftAutoCloseHour.text = all['shift_auto_close_hour'] ?? '23';
        _autoCloseShift = _bool(all['shift_auto_close']);
        _ntfLowStock = _bool(all['ntf_low_stock'], def: true);
        _ntfNewOrder = _bool(all['ntf_new_order'], def: true);
        _ntfDebt = _bool(all['ntf_debt'], def: true);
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

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final api = ref.read(settingsApiProvider);
      Future<void> set(String k, String v) => api.set(k, v);
      await Future.wait([
        set('tax_pct', _taxPct.text.trim()),
        set('shift_start', _shiftStart.text.trim()),
        set('shift_auto_close', _autoCloseShift ? '1' : '0'),
        set('shift_auto_close_hour', _shiftAutoCloseHour.text.trim()),
        set('ntf_low_stock', _ntfLowStock ? '1' : '0'),
        set('ntf_new_order', _ntfNewOrder ? '1' : '0'),
        set('ntf_debt', _ntfDebt ? '1' : '0'),
      ]);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop(true);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      ref.invalidate(allSettingsProvider);
      messenger.showSnackBar(
        const SnackBar(content: Text('Системные настройки сохранены')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка сохранения: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: adaptiveDialogConstraints(context, maxWidth: 560, maxHeight: 700),
        child: Column(
          children: [
            AppBar(
              title: const Text('Система'),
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
                      : _buildBody(),
            ),
            if (!_loading && _error == null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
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
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save_outlined),
                      label: const Text('Сохранить'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      children: [
        const Text('Налоги', style: AppTextStyles.h3),
        const SizedBox(height: 8),
        TextField(
          controller: _taxPct,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
          ],
          decoration: const InputDecoration(
            labelText: 'Ставка налога, %',
            helperText:
                'Добавляется к цене при расчёте (0 — выключить)',
          ),
        ),
        const SizedBox(height: 20),
        const Text('Смена', style: AppTextStyles.h3),
        const SizedBox(height: 8),
        TextField(
          controller: _shiftStart,
          decoration: const InputDecoration(
            labelText: 'Начало смены (HH:MM)',
            hintText: '09:00',
          ),
        ),
        const SizedBox(height: 10),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          title: const Text('Автоматически закрывать смену ночью'),
          value: _autoCloseShift,
          onChanged: (v) => setState(() => _autoCloseShift = v ?? false),
        ),
        if (_autoCloseShift)
          TextField(
            controller: _shiftAutoCloseHour,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9]')),
            ],
            decoration: const InputDecoration(
              labelText: 'Час авто-закрытия (0-23)',
              hintText: '23',
            ),
          ),
        const SizedBox(height: 20),
        const Text('Уведомления', style: AppTextStyles.h3),
        const SizedBox(height: 8),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          title: const Text('Низкий остаток на складе'),
          value: _ntfLowStock,
          onChanged: (v) => setState(() => _ntfLowStock = v ?? false),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          title: const Text('Новый заказ с другого терминала'),
          value: _ntfNewOrder,
          onChanged: (v) => setState(() => _ntfNewOrder = v ?? false),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          title: const Text('Напоминание о долге'),
          value: _ntfDebt,
          onChanged: (v) => setState(() => _ntfDebt = v ?? false),
        ),
      ],
    );
  }
}
