import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/halls_api.dart';
import '../api/tables_api.dart';
import '../models/models.dart';
import '../ws.dart';
import 'live_refresh.dart';

final tablesProvider = FutureProvider.autoDispose<List<TableInfo>>((ref) {
  bindLiveRefresh(
    ref,
    events: {
      WsEvents.tableStatusChanged,
      WsEvents.orderCreated,
      WsEvents.orderPaid,
      WsEvents.orderStatusChanged,
    },
    onEvent: (_) => ref.invalidateSelf(),
  );
  return ref.watch(tablesApiProvider).list();
});

final hallsProvider = FutureProvider.autoDispose<List<HallInfo>>(
  (ref) => ref.watch(hallsApiProvider).list(),
);
