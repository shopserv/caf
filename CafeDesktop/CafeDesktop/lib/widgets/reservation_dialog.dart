import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Результат заполнения формы брони стола.
class ReservationData {
  const ReservationData({
    required this.name,
    this.phone,
    this.plannedAt,
  });
  final String name;
  final String? phone;

  /// Локальное время (без часового пояса). При отправке на сервер
  /// сериализуется в `toIso8601String()`.
  final DateTime? plannedAt;

  String? get plannedAtIso => plannedAt?.toIso8601String();
}

/// Универсальный диалог брони стола: имя, телефон, отдельные поля для
/// даты и времени. Возвращает `ReservationData` либо `null`, если
/// пользователь отменил.
Future<ReservationData?> showReservationDialog(
  BuildContext context, {
  required int tableNumber,
  String? initialName,
  String? initialPhone,
  DateTime? initialAt,
}) {
  return showDialog<ReservationData>(
    context: context,
    builder: (_) => _ReservationDialog(
      tableNumber: tableNumber,
      initialName: initialName,
      initialPhone: initialPhone,
      initialAt: initialAt,
    ),
  );
}

class _ReservationDialog extends StatefulWidget {
  const _ReservationDialog({
    required this.tableNumber,
    this.initialName,
    this.initialPhone,
    this.initialAt,
  });

  final int tableNumber;
  final String? initialName;
  final String? initialPhone;
  final DateTime? initialAt;

  @override
  State<_ReservationDialog> createState() => _ReservationDialogState();
}

class _ReservationDialogState extends State<_ReservationDialog> {
  late final TextEditingController _name =
      TextEditingController(text: widget.initialName ?? '');
  late final TextEditingController _phone =
      TextEditingController(text: widget.initialPhone ?? '');
  DateTime? _date; // только дата
  TimeOfDay? _time; // только время

  @override
  void initState() {
    super.initState();
    final init = widget.initialAt;
    if (init != null) {
      _date = DateTime(init.year, init.month, init.day);
      _time = TimeOfDay(hour: init.hour, minute: init.minute);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final initial = _date ?? now;
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickTime() async {
    final initial = _time ??
        TimeOfDay.fromDateTime(
            DateTime.now().add(const Duration(hours: 1)));
    final t = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (t != null) setState(() => _time = t);
  }

  DateTime? _composedAt() {
    if (_date == null || _time == null) return null;
    return DateTime(_date!.year, _date!.month, _date!.day, _time!.hour,
        _time!.minute);
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('dd.MM.yyyy');
    return AlertDialog(
      title: Text('Бронь стола #${widget.tableNumber}'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Имя гостя *',
                hintText: 'Мырат Мырадов',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Телефон (опционально)',
                hintText: '+993 64 035 45 67',
              ),
            ),
            const SizedBox(height: 16),
            const Text('Время прихода (опционально)',
                style: TextStyle(fontWeight: FontWeight.w500)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.event_outlined),
                    label: Text(_date == null
                        ? 'Дата'
                        : dateFmt.format(_date!)),
                    onPressed: _pickDate,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.access_time),
                    label: Text(_time == null
                        ? 'Время'
                        : '${_time!.hour.toString().padLeft(2, '0')}:${_time!.minute.toString().padLeft(2, '0')}'),
                    onPressed: _pickTime,
                  ),
                ),
                if (_date != null || _time != null)
                  IconButton(
                    tooltip: 'Сбросить',
                    onPressed: () => setState(() {
                      _date = null;
                      _time = null;
                    }),
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
            if ((_date == null) ^ (_time == null))
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Укажите и дату, и время — иначе поле сохранено не будет.',
                  style: TextStyle(color: Colors.orange, fontSize: 12),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: () {
            final name = _name.text.trim();
            if (name.isEmpty) return;
            Navigator.of(context).pop(ReservationData(
              name: name,
              phone: _phone.text.trim().isEmpty
                  ? null
                  : _phone.text.trim(),
              plannedAt: _composedAt(),
            ));
          },
          child: const Text('Забронировать'),
        ),
      ],
    );
  }
}
