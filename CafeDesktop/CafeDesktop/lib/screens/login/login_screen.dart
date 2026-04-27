import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

import '../../core/api_auth.dart';
import '../../core/api_client.dart';
import '../../core/auth.dart';
import '../../core/theme.dart';
import '../../widgets/password_field.dart';
import '../shell/main_shell.dart' show confirmAndExit;

const _kRememberKey = 'login.remember_me';
const _kLastUsernameKey = 'login.last_username';
const _kLastBaseUrlKey = 'login.last_base_url';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _baseUrl = TextEditingController(text: ApiConfig.defaultBaseUrl);

  /// Поля настройки сервера. Совмещаются в `_baseUrl` через `_recomposeUrl`.
  final _host = TextEditingController(text: '127.0.0.1');
  final _portText = TextEditingController(text: '8000');
  final _prefix = TextEditingController(text: '/api');
  bool _https = false;
  double _portSlider = 8000;

  bool _busy = false;
  bool _remember = true;
  bool _serverExpanded = false;
  String? _error;
  String? _testStatus;

  @override
  void initState() {
    super.initState();
    _loadRemembered();
    _baseUrl.addListener(_decomposeUrl);
  }

  Future<void> _loadRemembered() async {
    final sp = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _remember = sp.getBool(_kRememberKey) ?? true;
      if (_remember) {
        final u = sp.getString(_kLastUsernameKey);
        if (u != null) _username.text = u;
      }
      final b = sp.getString(_kLastBaseUrlKey);
      if (b != null && b.isNotEmpty) _baseUrl.text = b;
      _decomposeUrl();
    });
  }

  /// Парсит [_baseUrl] на компоненты (host/port/prefix/https) для UI.
  void _decomposeUrl() {
    final url = _baseUrl.text.trim();
    if (url.isEmpty) return;
    Uri? parsed;
    try {
      parsed = Uri.parse(url);
    } catch (_) {}
    if (parsed == null || !parsed.hasScheme) return;
    _https = parsed.scheme == 'https';
    if (parsed.host.isNotEmpty && _host.text != parsed.host) {
      _host.text = parsed.host;
    }
    final p = parsed.hasPort
        ? parsed.port
        : (_https ? 443 : 80);
    if (_portText.text != p.toString()) _portText.text = p.toString();
    _portSlider = p.toDouble().clamp(1, 65535);
    final prefix = parsed.path.isEmpty ? '' : parsed.path;
    if (_prefix.text != prefix) _prefix.text = prefix;
  }

  /// Собирает компоненты обратно в полный URL.
  void _recomposeUrl() {
    final scheme = _https ? 'https' : 'http';
    final host = _host.text.trim();
    final port = int.tryParse(_portText.text.trim()) ?? 8000;
    var prefix = _prefix.text.trim();
    if (prefix.isNotEmpty && !prefix.startsWith('/')) prefix = '/$prefix';
    final url = '$scheme://$host:$port$prefix';
    if (_baseUrl.text != url) _baseUrl.text = url;
  }

  @override
  void dispose() {
    _baseUrl.removeListener(_decomposeUrl);
    _username.dispose();
    _password.dispose();
    _baseUrl.dispose();
    _host.dispose();
    _portText.dispose();
    _prefix.dispose();
    super.dispose();
  }

  Future<void> _persistRemembered() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(_kRememberKey, _remember);
    await sp.setString(_kLastBaseUrlKey, _baseUrl.text.trim());
    if (_remember) {
      await sp.setString(_kLastUsernameKey, _username.text.trim());
    } else {
      await sp.remove(_kLastUsernameKey);
    }
  }

  Future<void> _testConnection() async {
    setState(() {
      _testStatus = 'Проверяем…';
    });
    final url = _baseUrl.text.trim();
    final dio = Dio(BaseOptions(
      baseUrl: url,
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 5),
      validateStatus: (_) => true,
    ));
    try {
      final res = await dio.get('/');
      final ok = res.statusCode != null && res.statusCode! < 500;
      setState(() {
        _testStatus = ok
            ? 'Соединение установлено (HTTP ${res.statusCode})'
            : 'Сервер отвечает с ошибкой ${res.statusCode}';
      });
    } on DioException catch (e) {
      setState(() {
        _testStatus = 'Не удалось подключиться: ${e.message}';
      });
    } catch (e) {
      setState(() {
        _testStatus = 'Ошибка: $e';
      });
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      ref.read(apiConfigProvider.notifier).state =
          ApiConfig(baseUrl: _baseUrl.text.trim());

      final api = ref.read(authApiProvider);
      final result = await api.login(
        username: _username.text.trim(),
        password: _password.text,
      );
      await _persistRemembered();
      await ref
          .read(authSessionProvider.notifier)
          .onLoggedIn(token: result.token, user: result.user);
      // go_router подхватит redirect при обновлении сессии
    } on DioException catch (e) {
      setState(() {
        _error = e.response?.data is Map
            ? (e.response!.data['detail']?.toString() ?? 'Ошибка входа')
            : 'Не удалось подключиться: ${e.message}';
      });
    } catch (e) {
      setState(() => _error = 'Ошибка: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Основная форма логина.
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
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
                            const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.coffee,
                                    color: AppColors.primary, size: 32),
                                SizedBox(width: 8),
                                Text('CaféOS', style: AppTextStyles.h1),
                              ],
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Вход в систему',
                              textAlign: TextAlign.center,
                              style: AppTextStyles.bodyMuted,
                            ),
                            const SizedBox(height: 24),
                            TextFormField(
                              controller: _username,
                              decoration: const InputDecoration(
                                labelText: 'Логин',
                                prefixIcon: Icon(Icons.person_outline),
                              ),
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty)
                                      ? 'Обязательно'
                                      : null,
                              textInputAction: TextInputAction.next,
                            ),
                            const SizedBox(height: 12),
                            PasswordField(
                              controller: _password,
                              label: 'Пароль',
                              prefixIcon:
                                  const Icon(Icons.lock_outline),
                              validator: (v) =>
                                  (v == null || v.isEmpty)
                                      ? 'Обязательно'
                                      : null,
                              onSubmitted: (_) => _submit(),
                            ),
                            const SizedBox(height: 4),
                            CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              controlAffinity: ListTileControlAffinity.leading,
                              title: const Text('Запомнить меня'),
                              subtitle: const Text(
                                  'Сохранить логин и адрес сервера на этом устройстве',
                                  style: AppTextStyles.caption),
                              value: _remember,
                              onChanged: (v) =>
                                  setState(() => _remember = v ?? false),
                            ),
                            // ── Настройки сервера ─────────────
                            _buildServerSection(),
                            if (_error != null) ...[
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.danger.withValues(
                                      alpha: 0.1),
                                  borderRadius:
                                      BorderRadius.circular(8),
                                ),
                                child: Text(
                                  _error!,
                                  style: const TextStyle(
                                      color: AppColors.danger),
                                ),
                              ),
                            ],
                            const SizedBox(height: 20),
                            FilledButton(
                              onPressed: _busy ? null : _submit,
                              child: _busy
                                  ? const SizedBox(
                                      height: 18,
                                      width: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white),
                                    )
                                  : const Text('Войти'),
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
          // Кнопки управления окном — в левом нижнем углу. Раньше
          // они висели в правом верхнем углу и перекрывали верхний
          // ряд элементов формы входа на маленьких экранах. Перенесли
          // вниз-влево, чтобы быть подальше от полей ввода.
          Positioned(
            left: 8,
            bottom: 8,
            child: SafeArea(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Свернуть',
                    icon: const Icon(Icons.minimize),
                    onPressed: () async {
                      try {
                        await windowManager.setFullScreen(false);
                      } catch (_) {}
                      try {
                        await windowManager.minimize();
                      } catch (_) {}
                    },
                  ),
                  IconButton(
                    tooltip: 'Закрыть программу',
                    icon: const Icon(Icons.power_settings_new,
                        color: AppColors.danger),
                    onPressed: () => confirmAndExit(context),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildServerSection() {
    return Card(
      margin: const EdgeInsets.only(top: 8),
      elevation: 0,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: ExpansionTile(
        initiallyExpanded: _serverExpanded,
        onExpansionChanged: (v) => setState(() => _serverExpanded = v),
        leading: const Icon(Icons.dns_outlined),
        title: const Text('Настройки сервера'),
        subtitle: Text(_baseUrl.text, style: AppTextStyles.caption),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          // Схема — отдельной строкой, чтобы не наезжала на лейбл хоста.
          Align(
            alignment: Alignment.centerLeft,
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('http')),
                ButtonSegment(value: true, label: Text('https')),
              ],
              selected: {_https},
              showSelectedIcon: false,
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onSelectionChanged: (s) {
                setState(() => _https = s.first);
                _recomposeUrl();
              },
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _host,
            decoration: const InputDecoration(
              labelText: 'Хост (IP или DNS)',
              isDense: true,
            ),
            onChanged: (_) => _recomposeUrl(),
          ),
          const SizedBox(height: 12),
          // Порт: подпись + поле ввода в одну строку, под ними — слайдер.
          Row(
            children: [
              const Icon(Icons.numbers, size: 18),
              const SizedBox(width: 8),
              const Text('Порт'),
              const Spacer(),
              SizedBox(
                width: 96,
                child: TextField(
                  controller: _portText,
                  decoration: const InputDecoration(
                    isDense: true,
                    border: OutlineInputBorder(),
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  ),
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  onChanged: (v) {
                    final p = int.tryParse(v);
                    if (p != null && p >= 1 && p <= 65535) {
                      setState(() => _portSlider = p.toDouble());
                      _recomposeUrl();
                    }
                  },
                ),
              ),
            ],
          ),
          Slider(
            min: 1,
            max: 65535,
            value: _portSlider.clamp(1, 65535),
            label: _portSlider.round().toString(),
            onChanged: (v) {
              setState(() {
                _portSlider = v;
                _portText.text = v.round().toString();
              });
              _recomposeUrl();
            },
          ),
          const SizedBox(height: 4),
          TextField(
            controller: _prefix,
            decoration: const InputDecoration(
              labelText: 'Префикс пути API',
              isDense: true,
              hintText: '/api',
            ),
            onChanged: (_) => _recomposeUrl(),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _baseUrl,
            decoration: const InputDecoration(
              labelText: 'Полный адрес сервера',
              prefixIcon: Icon(Icons.link),
              isDense: true,
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Обязательно' : null,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: _busy ? null : _testConnection,
                icon: const Icon(Icons.network_check, size: 18),
                label: const Text('Проверить соединение'),
              ),
              const SizedBox(width: 12),
              if (_testStatus != null)
                Expanded(
                  child: Text(
                    _testStatus!,
                    style: AppTextStyles.caption,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
