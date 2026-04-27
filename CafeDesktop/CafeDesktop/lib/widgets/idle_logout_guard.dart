import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:window_manager/window_manager.dart';

import '../core/api/settings_api.dart';
import '../core/api/shift_api.dart';
import '../core/auth.dart';

/// Оборачивает дочернее дерево:
///   1) Слушает активность (мышь/клавиатура/жесты) и сбрасывает таймер.
///      Когда таймер истекает (значение `idle_logout_minutes` из настроек),
///      выкидывает текущего пользователя на /login.
///   2) Перехватывает попытку закрытия desktop-окна. Если у текущего
///      пользователя есть право на работу с кассой (`cashbox`) и касса
///      открыта — показывает диалог с предупреждением.
class IdleLogoutGuard extends ConsumerStatefulWidget {
  const IdleLogoutGuard({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<IdleLogoutGuard> createState() => _IdleLogoutGuardState();
}

class _IdleLogoutGuardState extends ConsumerState<IdleLogoutGuard>
    with WindowListener {
  Timer? _timer;
  Duration _threshold = Duration.zero;
  bool _confirmingClose = false;

  @override
  void initState() {
    super.initState();
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      windowManager.addListener(this);
      // Включаем preventClose, чтобы перехватывать попытку закрытия.
      windowManager.setPreventClose(true);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      windowManager.removeListener(this);
    }
    super.dispose();
  }

  void _scheduleIdle() {
    _timer?.cancel();
    if (_threshold.inSeconds <= 0) return; // «Никогда»
    final session = ref.read(authSessionProvider);
    if (!session.isAuthenticated) return; // на /login таймер не нужен
    _timer = Timer(_threshold, _onIdleExpired);
  }

  void _onActivity([_]) {
    if (_threshold.inSeconds <= 0) return;
    _scheduleIdle();
  }

  Future<void> _onIdleExpired() async {
    if (!mounted) return;
    final session = ref.read(authSessionProvider);
    if (!session.isAuthenticated) return;
    await ref.read(authSessionProvider.notifier).logout();
    if (!mounted) return;
    final ctx = context;
    // go_router redirect должен сам отправить на /login, но
    // на всякий случай дублируем.
    try {
      ctx.go('/login');
    } catch (_) {}
    ScaffoldMessenger.of(ctx).showSnackBar(
      const SnackBar(
        content: Text('Автоматический выход по бездействию'),
        duration: Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authSessionProvider);

    // Подхватываем idle_logout_minutes из настроек ТОЛЬКО когда
    // пользователь авторизован. Иначе на /login провайдер ловит 403
    // (нет токена) и закешированная ошибка показывается на /settings,
    // пока пользователь не нажмёт «Повторить».
    if (session.isAuthenticated) {
      final asyncKv = ref.watch(allSettingsProvider);
      asyncKv.whenData((kv) {
        final raw = kv['idle_logout_minutes'];
        final mins = int.tryParse(raw ?? '') ?? 0;
        final newThreshold = Duration(minutes: mins);
        if (newThreshold != _threshold) {
          _threshold = newThreshold;
          _scheduleIdle();
        }
      });
    } else if (_threshold != Duration.zero) {
      _threshold = Duration.zero;
      _timer?.cancel();
    }

    // Если пользователь только что вошёл — стартуем таймер
    // и заставляем allSettingsProvider перечитать данные с актуальным
    // токеном (на случай, если он ловил 403 ещё до логина).
    ref.listen<AuthSession>(authSessionProvider, (prev, next) {
      if (next.isAuthenticated && (prev == null || !prev.isAuthenticated)) {
        _scheduleIdle();
        ref.invalidate(allSettingsProvider);
      } else if (!next.isAuthenticated) {
        _timer?.cancel();
      }
    });

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onActivity,
      onPointerMove: _onActivity,
      onPointerSignal: _onActivity,
      child: Focus(
        autofocus: true,
        onKeyEvent: (node, event) {
          _onActivity();
          return KeyEventResult.ignored;
        },
        child: widget.child,
      ),
    );
  }

  @override
  void onWindowClose() async {
    if (_confirmingClose) return;
    _confirmingClose = true;
    try {
      final ok = await _confirmCloseIfNeeded();
      if (ok) {
        // Снимаем перехват и закрываем по-настоящему.
        await windowManager.setPreventClose(false);
        await windowManager.destroy();
      }
    } finally {
      _confirmingClose = false;
    }
  }

  Future<bool> _confirmCloseIfNeeded() async {
    final session = ref.read(authSessionProvider);
    final user = session.user;
    // Если пользователь не вошёл или у него нет прав на кассу — закрываем
    // без вопросов. На сервере права называются `cashbox_open` /
    // `cashbox_close` (см. routers/auth.py: CASHBOX_PERMISSIONS); коарс-
    // право `cashbox` не существует и проверка по нему всегда возвращала
    // false — диалог никогда не показывался.
    if (user == null) return true;
    final canCash = user.role == 'admin' ||
        user.hasPermission('cashbox_open') ||
        user.hasPermission('cashbox_close');
    if (!canCash) return true;

    // Спрашиваем сервер про статус кассы. Если запрос не прошёл —
    // не блокируем закрытие, иначе при отсутствии сервера приложение
    // невозможно будет закрыть.
    bool isOpen = false;
    try {
      final st = await ref
          .read(shiftApiProvider)
          .status()
          .timeout(const Duration(seconds: 3));
      isOpen = st.isOpen;
    } catch (_) {
      return true;
    }
    if (!isOpen) return true;

    if (!mounted) return true;
    final ctx = context;
    final confirmed = await showDialog<bool>(
      context: ctx,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('Касса открыта'),
        content: const Text(
            'Сейчас касса открыта. Если вы закроете программу, смена '
            'останется незакрытой. Перед закрытием рекомендуется '
            'закрыть кассу.\n\nВсё равно выйти?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Выйти всё равно'),
          ),
        ],
      ),
    );
    return confirmed == true;
  }
}
