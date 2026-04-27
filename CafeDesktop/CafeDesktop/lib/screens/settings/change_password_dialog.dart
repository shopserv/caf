import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_auth.dart';
import '../../widgets/password_field.dart';

/// Диалог смены пароля текущего пользователя (портирует PyQt
/// `ChangePasswordDialog` — требует старый пароль, новый и подтверждение).
///
/// Сервер: `POST /api/auth/change-password`.
class ChangePasswordDialog extends ConsumerStatefulWidget {
  const ChangePasswordDialog({super.key});

  @override
  ConsumerState<ChangePasswordDialog> createState() =>
      _ChangePasswordDialogState();
}

class _ChangePasswordDialogState
    extends ConsumerState<ChangePasswordDialog> {
  final _old = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _old.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_old.text.isEmpty || _new.text.isEmpty) {
      setState(() => _error = 'Заполните оба поля');
      return;
    }
    if (_new.text != _confirm.text) {
      setState(() => _error = 'Новые пароли не совпадают');
      return;
    }
    if (_new.text.length < 4) {
      setState(() => _error = 'Пароль должен быть не короче 4 символов');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(authApiProvider).changePassword(
            oldPassword: _old.text,
            newPassword: _new.text,
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Пароль успешно изменён')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = _readError(e);
      });
    }
  }

  static String _readError(Object e) {
    final s = '$e';
    if (s.contains('Неверный текущий пароль')) return 'Неверный текущий пароль';
    if (s.contains('400')) return 'Неверный текущий пароль';
    return 'Ошибка: $s';
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Смена пароля'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PasswordField(
              controller: _old,
              label: 'Текущий пароль',
            ),
            const SizedBox(height: 10),
            PasswordField(
              controller: _new,
              label: 'Новый пароль',
            ),
            const SizedBox(height: 10),
            PasswordField(
              controller: _confirm,
              label: 'Повторите новый пароль',
              onSubmitted: (_) => _submit(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Отмена'),
        ),
        FilledButton.icon(
          onPressed: _saving ? null : _submit,
          icon: _saving
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.lock_outline, size: 18),
          label: const Text('Сохранить'),
        ),
      ],
    );
  }
}
