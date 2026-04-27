import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import '../l10n/ru.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/exit_app.dart';
import '../widgets/common.dart';
import '../widgets/virtual_keyboard.dart';
import 'main_shell.dart';

/// Экран входа: сервер, логин, пароль, терминал.
///
/// Виртуальные клавиатуры включаются автоматически при тапе на поле.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _host = TextEditingController();
  final _port = TextEditingController();
  final _clientId = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();

  bool _showServer = false;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    _host.text = app.api.host;
    _port.text = app.api.port.toString();
    _clientId.text = app.api.clientId;
  }

  @override
  void dispose() {
    _host.dispose();
    _port.dispose();
    _clientId.dispose();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final app = context.read<AppState>();
      await app.saveServer(
        host: _host.text.trim(),
        port: int.tryParse(_port.text.trim()) ?? 8000,
        clientId: _clientId.text.trim().isEmpty ? 'pos_1' : _clientId.text.trim(),
      );
      await app.login(_username.text.trim(), _password.text);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const MainShell()),
      );
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool get _isDesktop =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  Future<void> _minimize() async {
    try {
      await windowManager.setFullScreen(false);
      await windowManager.minimize();
    } catch (_) {}
  }

  Future<void> _exit() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Выйти из приложения?',
            style: TextStyle(color: AppColors.gold)),
        content: Text('POS-программа будет полностью закрыта.',
            style: TextStyle(color: AppColors.text)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Выйти'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await exitApp();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            // Поверх — кнопки управления окном (свернуть / закрыть).
            // На сенсорном POS системного заголовка нет, кнопки
            // должны быть всегда видны, в том числе на экране входа.
            if (_isDesktop)
              Positioned(
                top: 6,
                right: 6,
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Свернуть',
                      onPressed: _minimize,
                      icon:
                          Icon(Icons.minimize, color: AppColors.text),
                    ),
                    IconButton(
                      tooltip: 'Выйти из приложения',
                      onPressed: _exit,
                      icon: const Icon(Icons.power_settings_new,
                          color: AppColors.danger),
                    ),
                  ],
                ),
              ),
            _buildBody(),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    return SafeArea(
      child: LayoutBuilder(
          builder: (ctx, c) {
            final narrow = c.maxWidth < 520;
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: narrow ? 460 : 520),
                  child: Panel(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _Logo(),
                        const SizedBox(height: 18),
                        VirtualKeyboardField(
                          controller: _username,
                          hint: L.username,
                          icon: Icons.person_outline,
                        ),
                        const SizedBox(height: 12),
                        VirtualKeyboardField(
                          controller: _password,
                          hint: L.password,
                          icon: Icons.lock_outline,
                          obscure: true,
                        ),
                        const SizedBox(height: 12),
                        GestureDetector(
                          onTap: () =>
                              setState(() => _showServer = !_showServer),
                          behavior: HitTestBehavior.opaque,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                Icon(
                                  _showServer
                                      ? Icons.expand_less
                                      : Icons.expand_more,
                                  size: 18,
                                  color: AppColors.textMuted,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Настройки сервера',
                                  style: TextStyle(
                                      color: AppColors.textMuted, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_showServer) ...[
                          Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: VirtualKeyboardField(
                                  controller: _host,
                                  hint: L.serverIp,
                                  icon: Icons.dns_outlined,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 1,
                                child: VirtualKeyboardField(
                                  controller: _port,
                                  hint: L.serverPort,
                                  numeric: true,
                                  decimal: false,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          VirtualKeyboardField(
                            controller: _clientId,
                            hint: L.terminal,
                            icon: Icons.tv,
                          ),
                          const SizedBox(height: 8),
                          Consumer<AppState>(
                            builder: (ctx, app, _) => SwitchListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                'Экранная клавиатура',
                                style: TextStyle(
                                    color: AppColors.text, fontSize: 14),
                              ),
                              subtitle: Text(
                                'Выключите, если подключена физическая клавиатура',
                                style: TextStyle(
                                    color: AppColors.textMuted, fontSize: 11),
                              ),
                              activeColor: AppColors.gold,
                              value: app.virtualKeyboardEnabled,
                              onChanged: (v) => app.setVirtualKeyboard(v),
                            ),
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          Text(_error!,
                              style: const TextStyle(
                                  color: AppColors.red, fontSize: 13)),
                        ],
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 54,
                          child: ElevatedButton(
                            onPressed: _loading ? null : _login,
                            child: _loading
                                ? const SizedBox(
                                    height: 22,
                                    width: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.black,
                                    ),
                                  )
                                : const Text(L.signIn,
                                    style: TextStyle(
                                        fontSize: 17,
                                        letterSpacing: 1.2,
                                        fontWeight: FontWeight.w700)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.gold, width: 2),
            color: AppColors.surface2,
          ),
          child: const Icon(Icons.coffee, color: AppColors.gold, size: 28),
        ),
        const SizedBox(width: 14),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('CaféOS',
                style: TextStyle(
                    color: AppColors.gold,
                    fontSize: 24,
                    fontWeight: FontWeight.w800)),
            Text('POS Terminal',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
          ],
        )
      ],
    );
  }
}
