import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/dashboard_api.dart';
import '../ws.dart';
import 'live_refresh.dart';

/// Снимок дашборда. Авто-обновляется на WS-события, связанные с заказами,
/// столами, долгами и кассой.
final dashboardProvider = FutureProvider.autoDispose<DashboardSnapshot>((ref) {
  bindLiveRefresh(
    ref,
    events: {
      WsEvents.orderCreated,
      WsEvents.orderStatusChanged,
      WsEvents.orderPaid,
      WsEvents.orderUpdated,
      WsEvents.orderItemCancelled,
      WsEvents.tableStatusChanged,
      WsEvents.debtsChanged,
      WsEvents.shiftOpened,
      WsEvents.shiftClosed,
    },
    onEvent: (_) => ref.invalidateSelf(),
  );
  return ref.watch(dashboardApiProvider).fetch();
});
