import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';

class ShiftStatus {
  const ShiftStatus({
    required this.isOpen,
    this.shiftId,
    this.openedBy,
    this.openedAt,
    this.dayDate,
  });

  final bool isOpen;
  final int? shiftId;
  final String? openedBy;
  final String? openedAt;
  final String? dayDate;

  factory ShiftStatus.fromJson(Map<String, dynamic> j) => ShiftStatus(
        isOpen: j['is_open'] as bool? ?? false,
        shiftId: j['shift_id'] as int?,
        openedBy: j['opened_by'] as String?,
        openedAt: j['opened_at'] as String?,
        dayDate: j['day_date'] as String?,
      );
}

class ShiftApi {
  ShiftApi(this._api);
  final ApiClient _api;

  Future<ShiftStatus> status() async {
    final res = await _api.dio.get('/report/cashbox/status');
    return ShiftStatus.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> open({double openingCash = 0, String? note}) async {
    await _api.dio.post('/report/cashbox/open',
        data: {'opening_cash': openingCash, if (note != null) 'note': note});
  }

  Future<void> close({double closingCash = 0, String? note}) async {
    await _api.dio.post('/report/cashbox/close',
        data: {'closing_cash': closingCash, if (note != null) 'note': note});
  }
}

final shiftApiProvider = Provider<ShiftApi>(
  (ref) => ShiftApi(ref.watch(apiClientProvider)),
);
