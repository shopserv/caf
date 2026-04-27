enum TableStatus { empty, occupied, reserved }

TableStatus _parseStatus(String? raw) {
  switch (raw) {
    case 'occupied':
      return TableStatus.occupied;
    case 'reserved':
      return TableStatus.reserved;
    default:
      return TableStatus.empty;
  }
}

/// Стол (server: `GET /api/tables/`).
class TableInfo {
  const TableInfo({
    required this.id,
    required this.number,
    required this.capacity,
    required this.status,
    this.name,
    this.hallId,
    this.hallName,
    this.zoneType,
    this.reservedFor,
    this.activeOrderId,
    this.activeOrderTotal,
    this.activeOrderNumber,
  });

  final int id;
  final int number;
  final int capacity;
  final TableStatus status;
  final String? name;
  final int? hallId;
  final String? hallName;
  final String? zoneType;
  final String? reservedFor;
  final int? activeOrderId;
  final double? activeOrderTotal;
  final int? activeOrderNumber;

  factory TableInfo.fromJson(Map<String, dynamic> j) => TableInfo(
        id: j['id'] as int,
        number: j['number'] as int? ?? 0,
        capacity: j['capacity'] as int? ?? 4,
        status: _parseStatus(j['status'] as String?),
        name: j['name'] as String?,
        hallId: j['hall_id'] as int?,
        hallName: j['hall_name'] as String?,
        zoneType: j['zone_type'] as String?,
        reservedFor: j['reserved_for'] as String?,
        activeOrderId: j['active_order_id'] as int?,
        activeOrderTotal: (j['active_order_total'] as num?)?.toDouble(),
        activeOrderNumber: j['active_order_number'] as int?,
      );
}

/// Зал (server: `GET /api/halls/`).
class Hall {
  const Hall({
    required this.id,
    required this.name,
    required this.tablesCount,
    this.description,
    this.sortOrder = 0,
    this.tables = const [],
  });

  final int id;
  final String name;
  final int tablesCount;
  final String? description;
  final int sortOrder;
  final List<HallTable> tables;

  factory Hall.fromJson(Map<String, dynamic> j) => Hall(
        id: j['id'] as int,
        name: j['name'] as String? ?? '',
        tablesCount: j['tables_count'] as int? ?? 0,
        description: j['description'] as String?,
        sortOrder: j['sort_order'] as int? ?? 0,
        tables: ((j['tables'] as List?) ?? const [])
            .map((e) => HallTable.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class HallTable {
  const HallTable({
    required this.id,
    required this.number,
    required this.capacity,
    required this.status,
  });

  final int id;
  final int number;
  final int capacity;
  final TableStatus status;

  factory HallTable.fromJson(Map<String, dynamic> j) => HallTable(
        id: j['id'] as int,
        number: j['number'] as int? ?? 0,
        capacity: j['capacity'] as int? ?? 4,
        status: _parseStatus(j['status'] as String?),
      );
}
