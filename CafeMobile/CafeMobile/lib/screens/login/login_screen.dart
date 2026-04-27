import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/api/auth_api.dart';
import '../../core/api_client.dart';
import '../../core/auth.dart';
import '../../core/theme.dart';

const _kRememberKey = 'login.remember_me';
const _kLastUsernameKey = 'login.last_username';
const _kLastHostKey = 'login.last_host';

/// Экран входа.
/// Ключевые моменты ТЗ:
///   * Порт всегда 8000 — хардкод.
///   * Поле IP-адреса спрятано за «слайдером» (анимированный раскрывающийся
///     блок) — нажатие на «Сервер» открывает/скрывает редактор IP.
///   * Чекбокс «Запомнить меня» сохраняет логин и хост.
///   * Светлая/тёмная тема переключается прямо отсюда.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with TickerProviderStateMixin {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _hostCtl = TextEditingController(text: ApiConfig.defaultHost);

  bool _busy = false;
  bool _remember = true;
  bool _showHost = false;
  bool _showPassword = false;
  String? _error;

  late final AnimationController _slideCtl;

  @override
  void initState() {
    super.initState();
    _slideCtl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _loadRemembered();
  }

  Future<void> _loadRemembered() async {
    final sp = await SharedPreferences.getInstance();
    if (!mounted) return;
    final cfg = await ApiConfig.load();
    setState(() {
      _remember = sp.getBool(_kRememberKey) ?? true;
      _hostCtl.text = sp.getString(_kLastHostKey) ?? cfg.host;
      if (_remember) {
        final u = sp.getString(_kLastUsernameKey);
        if (u != null) _username.text = u;
      }
    });
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _hostCtl.dispose();
    _slideCtl.dispose();
    super.dispose();
  }

  Future<void> _persist() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(_kRememberKey, _remember);
    await sp.setString(_kLastHostKey, _hostCtl.text.trim());
    if (_remember) {
      await sp.setString(_kLastUsernameKey, _username.text.trim());
    } else {
      await sp.remove(_kLastUsernameKey);
    }
  }

  void _toggleHost() {
    setState(() => _showHost = !_showHost);
    if (_showHost) {
      _slideCtl.forward();
    } else {
      _slideCtl.reverse();
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final host = _hostCtl.text.trim();
      final cfg = ApiConfig(host: host);
      ref.read(apiConfigProvider.notifier).state = cfg;
      await cfg.save();

      final api = ref.read(authApiProvider);
      final result = await api.login(
        username: _username.text.trim(),
        password: _password.text,
      );
      await _persist();
      await ref
          .read(authSessionProvider.notifier)
          .onLoggedIn(token: result.token, user: result.user);
      // редирект сделает GoRouter.
    } on DioException catch (e) {
      setState(() {
        if (e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.connectionError ||
            e.type == DioExceptionType.unknown) {
          _error = 'Не удаётся подключиться к серверу '
              '${_hostCtl.text.trim()}:${ApiConfig.port}.\n'
              'Проверьте IP-адрес и Wi-Fi.';
        } else if (e.response?.statusCode == 401) {
          _error = 'Неверный логин или пароль';
        } else {
          _error = e.response?.data is Map
              ? (e.response!.data['detail']?.toString() ?? 'Ошибка входа')
              : (e.message ?? 'Ошибка входа');
        }
      });
    } catch (e) {
      setState(() => _error = 'Ошибка: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(themeModeProvider);
    final session = ref.watch(authSessionProvider);
    final lastError = session.lastError;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _form,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              alignment: Alignment.center,
                              child: const Icon(Icons.local_cafe,
                                  color: AppColors.primary, size: 28),
                            ),
                            const SizedBox(width: 12),
                            const Text('CaféOS', style: AppText.h1),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Мобильное приложение для\nофициантов и менеджеров',
                          textAlign: TextAlign.center,
                          style: AppText.muted(context),
                        ),
                        const SizedBox(height: 24),
                        TextFormField(
                          controller: _username,
                          decoration: const InputDecoration(
                            labelText: 'Логин',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                          autocorrect: false,
                          textCapitalization: TextCapitalization.none,
                          textInputAction: TextInputAction.next,
                          validator: (v) =>
                              (v == null || v.trim().isEmpty) ? 'Обязательно' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _password,
                          obscureText: !_showPassword,
                          decoration: InputDecoration(
                            labelText: 'Пароль',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _showPassword
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                              ),
                              onPressed: () =>
                                  setState(() => _showPassword = !_showPassword),
                            ),
                          ),
                          onFieldSubmitted: (_) => _submit(),
                          validator: (v) =>
                              (v == null || v.isEmpty) ? 'Обязательно' : null,
                        ),
                        const SizedBox(height: 12),

                        // ──────────── СЛАЙДЕР IP ────────────
                        InkWell(
                          onTap: _toggleHost,
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.borderOf(context)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.dns_outlined),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Сервер',
                                          style: AppText.caption),
                                      Text(
                                        '${_hostCtl.text.trim().isEmpty ? "—" : _hostCtl.text.trim()}'
                                        ':${ApiConfig.port}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                AnimatedRotation(
                                  duration: const Duration(milliseconds: 220),
                                  turns: _showHost ? 0.25 : 0.0,
                                  child: const Icon(Icons.chevron_right),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizeTransition(
                          sizeFactor: CurvedAnimation(
                            parent: _slideCtl,
                            curve: Curves.easeInOut,
                          ),
                          axisAlignment: -1.0,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: TextFormField(
                              controller: _hostCtl,
                              autocorrect: false,
                              keyboardType: TextInputType.url,
                              inputFormatters: [
                                FilteringTextInputFormatter.deny(RegExp(r'\s')),
                              ],
                              decoration: const InputDecoration(
                                labelText: 'IP-адрес или хост',
                                helperText: 'Порт всегда 8000',
                                prefixIcon: Icon(Icons.lan_outlined),
                              ),
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty) ? 'Обязательно' : null,
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ),

                        const SizedBox(height: 4),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: const Text('Запомнить меня'),
                          subtitle: const Text(
                            'Сохранить логин и адрес сервера на этом устройстве',
                            style: AppText.caption,
                          ),
                          value: _remember,
                          onChanged: (v) =>
                              setState(() => _remember = v ?? false),
                        ),
                        if (_error != null || lastError != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.danger.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              _error ?? lastError ?? '',
                              style: const TextStyle(color: AppColors.danger),
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _busy ? null : _submit,
                          icon: _busy
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.login),
                          label: const Text('Войти'),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text('Тема:'),
                            const SizedBox(width: 8),
                            SegmentedButton<ThemeMode>(
                              segments: const [
                                ButtonSegment(
                                  value: ThemeMode.system,
                                  icon: Icon(Icons.brightness_auto, size: 18),
                                ),
                                ButtonSegment(
                                  value: ThemeMode.light,
                                  icon: Icon(Icons.light_mode, size: 18),
                                ),
                                ButtonSegment(
                                  value: ThemeMode.dark,
                                  icon: Icon(Icons.dark_mode, size: 18),
                                ),
                              ],
                              selected: {mode},
                              showSelectedIcon: false,
                              onSelectionChanged: (set) =>
                                  ref.read(themeModeProvider.notifier).set(set.first),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
