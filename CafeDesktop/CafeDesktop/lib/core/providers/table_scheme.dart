import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/settings_api.dart';

/// Позиция стола на схеме зала (относительные доли [0..1] от размера холста).
class TableSlot {
  const TableSlot({required this.x, required this.y});
  final double x;
  final double y;

  TableSlot copyWith({double? x, double? y}) =>
      TableSlot(x: x ?? this.x, y: y ?? this.y);

  Map<String, dynamic> toJson() => {'x': x, 'y': y};

  factory TableSlot.fromJson(Map<String, dynamic> j) => TableSlot(
        x: (j['x'] as num?)?.toDouble() ?? 0.5,
        y: (j['y'] as num?)?.toDouble() ?? 0.5,
      );
}

/// Схема = карта { tableId → TableSlot }.
///
/// Хранится на сервере как KV-настройка `table_scheme_v1` (JSON-строка),
/// чтобы Дашборд видел те же позиции, что задал админ. На клиенте есть
/// fallback в SharedPreferences — если сервер недоступен, используется
/// последний загруженный снимок.
class TableScheme {
  const TableScheme(this.slots);
  final Map<int, TableSlot> slots;

  bool get isEmpty => slots.isEmpty;
  bool get isNotEmpty => slots.isNotEmpty;

  TableScheme setSlot(int id, TableSlot s) =>
      TableScheme({...slots, id: s});

  TableScheme removeSlot(int id) {
    final next = {...slots};
    next.remove(id);
    return TableScheme(next);
  }

  Map<String, dynamic> toJson() =>
      {for (final e in slots.entries) e.key.toString(): e.value.toJson()};

  factory TableScheme.fromJson(Map<String, dynamic> j) => TableScheme({
        for (final e in j.entries)
          int.tryParse(e.key) ?? 0:
              TableSlot.fromJson(Map<String, dynamic>.from(e.value as Map))
      }..removeWhere((k, _) => k == 0));

  static const empty = TableScheme({});
}

class TableSchemeNotifier extends StateNotifier<TableScheme> {
  TableSchemeNotifier(this._ref) : super(TableScheme.empty) {
    _load();
  }

  final Ref _ref;

  static const _spKey = 'cafeos.tables_layout.v1'; // локальный кэш
  static const _serverKey = 'table_scheme_v1'; // ключ KV на сервере
  Timer? _saveDebounce;

  /// Сначала пробуем сервер; если он не отвечает — берём кэш SharedPreferences,
  /// чтобы не показать пустую схему при сетевой ошибке.
  Future<void> _load() async {
    final api = _ref.read(settingsApiProvider);
    String? raw;
    try {
      raw = await api.get(_serverKey);
    } catch (_) {
      raw = null;
    }
    if (raw == null || raw.isEmpty) {
      try {
        final sp = await SharedPreferences.getInstance();
        raw = sp.getString(_spKey);
      } catch (_) {}
    }
    if (raw == null || raw.isEmpty) return;
    try {
      state = TableScheme.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      // ignore — оставляем empty
    }
  }

  Future<void> setSlot(int id, TableSlot s) async {
    state = state.setSlot(id, s);
    _scheduleSave();
  }

  Future<void> removeSlot(int id) async {
    state = state.removeSlot(id);
    _scheduleSave();
  }

  Future<void> clearAll() async {
    state = TableScheme.empty;
    _scheduleSave();
  }

  /// Перетаскивание генерирует много событий — дебаунсим запись на сервер,
  /// чтобы не спамить PUT во время drag-drop.
  void _scheduleSave() {
    _saveDebounce?.cancel();
    _saveDebounce =
        Timer(const Duration(milliseconds: 350), () => _persist());
  }

  Future<void> _persist() async {
    final raw = jsonEncode(state.toJson());
    // Локальный кэш — мгновенно, чтобы при оффлайне не терять прогресс.
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(_spKey, raw);
    } catch (_) {}
    // Сервер — основной источник истины.
    try {
      await _ref.read(settingsApiProvider).set(_serverKey, raw);
      _ref.invalidate(allSettingsProvider);
    } catch (_) {
      // Серверная ошибка — кэш уже сохранён, попробуем при следующем save.
    }
  }

  @override
  void dispose() {
    _saveDebounce?.cancel();
    super.dispose();
  }

  /// Принудительно перечитать с сервера (например, после авторизации).
  Future<void> refresh() => _load();
}

final tableSchemeProvider =
    StateNotifierProvider<TableSchemeNotifier, TableScheme>(
  (ref) => TableSchemeNotifier(ref),
);

@immutable
class TableSchemeConsts {
  const TableSchemeConsts._();
  static const double tileSize = 90;
  static const double canvasMinHeight = 420;
}
