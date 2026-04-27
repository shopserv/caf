import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/shift_api.dart';
import '../ws.dart';
import 'live_refresh.dart';

final shiftStatusProvider = FutureProvider.autoDispose<ShiftStatus>((ref) {
  bindLiveRefresh(
    ref,
    events: {WsEvents.shiftOpened, WsEvents.shiftClosed},
    onEvent: (_) => ref.invalidateSelf(),
  );
  return ref.watch(shiftApiProvider).status();
});
