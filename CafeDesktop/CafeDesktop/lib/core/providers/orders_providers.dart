import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/orders_api.dart';
import '../models/models.dart';
import '../ws.dart';
import 'live_refresh.dart';

/// Все активные заказы (new/cooking/ready).
final activeOrdersProvider =
    FutureProvider.autoDispose<List<OrderDTO>>((ref) {
  bindLiveRefresh(
    ref,
    events: {
      WsEvents.orderCreated,
      WsEvents.orderStatusChanged,
      WsEvents.orderPaid,
      WsEvents.orderUpdated,
      WsEvents.orderItemCancelled,
    },
    onEvent: (_) => ref.invalidateSelf(),
  );
  return ref.watch(ordersApiProvider).active();
});

/// Количество активных заказов — для бейджа в меню «Заказы».
final activeOrdersCountProvider = Provider.autoDispose<int>((ref) {
  final active = ref.watch(activeOrdersProvider);
  return active.valueOrNull?.length ?? 0;
});

/// Все заказы за сегодня (любой статус). Используется вкладкой «Закрытые».
final allOrdersProvider = FutureProvider.autoDispose<List<OrderDTO>>((ref) {
  bindLiveRefresh(
    ref,
    events: {
      WsEvents.orderCreated,
      WsEvents.orderStatusChanged,
      WsEvents.orderPaid,
      WsEvents.orderUpdated,
    },
    onEvent: (_) => ref.invalidateSelf(),
  );
  return ref.watch(ordersApiProvider).list();
});
