import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ws.dart';

/// Подписывается на WS и вызывает [onEvent], если type входит в whitelist.
/// Используется экранами, чтобы при получении события инвалидировать
/// свои data-провайдеры.
///
/// События дебаунсятся (по умолчанию 200 мс): когда сервер шлёт серию
/// связанных событий (например, добавление 4 позиций в один заказ →
/// 4 `order_updated` подряд), мы перезапросим данные ровно один раз
/// после паузы. Без этого UI делал N запросов и подвисал на 20+
/// одновременных терминалах.
class LiveRefreshBinding {
  LiveRefreshBinding._(this._sub, this._timer);

  final StreamSubscription<WsEvent> _sub;
  final void Function() _timer;

  void dispose() {
    _sub.cancel();
    _timer();
  }
}

LiveRefreshBinding bindLiveRefresh(
  Ref ref, {
  required Set<String> events,
  required void Function(WsEvent ev) onEvent,
  Duration debounce = const Duration(milliseconds: 200),
}) {
  final ws = ref.watch(wsClientProvider);
  Timer? timer;
  WsEvent? last;

  void schedule(WsEvent ev) {
    last = ev;
    timer?.cancel();
    timer = Timer(debounce, () {
      final ev0 = last;
      if (ev0 != null) onEvent(ev0);
    });
  }

  final sub = ws?.events.listen((ev) {
    if (events.contains(ev.type)) schedule(ev);
  });
  final binding = LiveRefreshBinding._(
    sub ?? const Stream<WsEvent>.empty().listen((_) {}),
    () => timer?.cancel(),
  );
  ref.onDispose(binding.dispose);
  return binding;
}
