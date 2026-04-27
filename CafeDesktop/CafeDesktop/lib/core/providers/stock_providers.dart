import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/stock_api.dart';
import '../models/models.dart';
import '../ws.dart';
import 'live_refresh.dart';

/// Список позиций склада. Инвалидируется на событии stock_low_changed.
final stockItemsProvider = FutureProvider.autoDispose<List<StockItem>>((ref) {
  bindLiveRefresh(
    ref,
    events: {WsEvents.stockLowChanged},
    onEvent: (_) => ref.invalidateSelf(),
  );
  return ref.watch(stockApiProvider).list();
});

final lowStockProvider = FutureProvider.autoDispose<List<StockItem>>((ref) {
  bindLiveRefresh(
    ref,
    events: {WsEvents.stockLowChanged},
    onEvent: (_) => ref.invalidateSelf(),
  );
  return ref.watch(stockApiProvider).listLow();
});
