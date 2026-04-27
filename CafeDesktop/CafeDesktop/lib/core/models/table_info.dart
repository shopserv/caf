import 'money.dart';

enum TableStatus {
  empty('empty'),
  occupied('occupied'),
  reserved('reserved');

  const TableStatus(this.api);
  final String api;

  static TableStatus parse(String? raw) {
    for (final s in TableStatus.values) {
      if (s.api == raw) return s;
    }
    return TableStatus.empty;
  }
}

class TableInfo {
  const TableInfo({
    required this.id,
    required this.number,
    required this.capacity,
    required this.status,
    required this.hallId,
    this.name,
    this.hallName,
    this.zoneType,
    this.reservedFor,
    this.reservedPhone,
    this.reservedAt,
    this.activeOrderId,
    this.activeOrderNumber,
    this.activeOrderTotal,
  });

  final int id;
  final int number;
  final int capacity;
  final TableStatus status;
  final int hallId;
  final String? name;
  final String? hallName;
  final String? zoneType;
  final String? reservedFor;
  final String? reservedPhone;
  final String? reservedAt;
  final int? activeOrderId;
  final int? activeOrderNumber;
  final Money? activeOrderTotal;

  String get displayName => name?.isNotEmpty == true ? name! : '#$number';

  factory TableInfo.fromJson(Map<String, dynamic> j) => TableInfo(
        id: j['id'] as int,
        number: j['number'] as int? ?? 0,
        capacity: j['capacity'] as int? ?? 4,
        status: TableStatus.parse(j['status'] as String?),
        hallId: j['hall_id'] as int? ?? 0,
        name: j['name'] as String?,
        hallName: j['hall_name'] as String?,
        zoneType: j['zone_type'] as String?,
        reservedFor: j['reserved_for'] as String?,
        reservedPhone: j['reserved_phone'] as String?,
        reservedAt: j['reserved_at']?.toString(),
        activeOrderId: j['active_order_id'] as int?,
        activeOrderNumber: j['active_order_number'] as int?,
        activeOrderTotal: (j['active_order_total'] as num?)?.toDouble(),
      );
}

class HallInfo {
  const HallInfo({
    required this.id,
    required this.name,
    required this.sortOrder,
    this.description,
    this.zoneType = 'hall',
    this.tablesCount = 0,
    this.tables = const [],
  });

  final int id;
  final String name;
  final int sortOrder;
  final String? description;
  /// ``hall`` / ``terrace`` / ``cabin``. Сервер всегда возвращает значение,
  /// для старых залов в миграции проставляется по имени
  /// (`*кабин*` → cabin, `*терас*` → terrace, иначе — hall).
  final String zoneType;
  final int tablesCount;
  final List<TableInfo> tables;

  factory HallInfo.fromJson(Map<String, dynamic> j) => HallInfo(
        id: j['id'] as int,
        name: j['name'] as String? ?? '',
        sortOrder: j['sort_order'] as int? ?? 0,
        description: j['description'] as String?,
        zoneType: (j['zone_type'] as String?) ?? 'hall',
        tablesCount: j['tables_count'] as int? ?? 0,
        tables: ((j['tables'] as List?) ?? const [])
            .map((e) => TableInfo.fromJson(
                Map<String, dynamic>.from({...(e as Map), 'hall_id': j['id']})))
            .toList(),
      );
}
