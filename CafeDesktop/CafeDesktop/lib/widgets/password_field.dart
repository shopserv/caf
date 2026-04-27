import 'package:flutter/material.dart';

/// Поле ввода пароля с кнопкой «показать/скрыть».
///
/// Заменяет `TextField`/`TextFormField` с `obscureText: true` во всех
/// формах (логин, смена пароля, бэкап, сотрудники), чтобы у пользователя
/// была единообразная возможность увидеть введённый пароль.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    this.controller,
    this.label,
    this.hint,
    this.prefixIcon = const Icon(Icons.lock_outline),
    this.autofocus = false,
    this.textInputAction,
    this.onSubmitted,
    this.validator,
    this.enabled = true,
    this.initialObscure = true,
    this.decoration,
  });

  final TextEditingController? controller;
  final String? label;
  final String? hint;
  final Widget? prefixIcon;
  final bool autofocus;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final FormFieldValidator<String>? validator;
  final bool enabled;
  final bool initialObscure;

  /// Если задано, переопределяет автоматически собранный
  /// [InputDecoration]. В таком случае поля [label], [hint],
  /// [prefixIcon] игнорируются — но иконка переключения видимости
  /// добавляется автоматически как `suffixIcon`.
  final InputDecoration? decoration;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  late bool _obscure;

  @override
  void initState() {
    super.initState();
    _obscure = widget.initialObscure;
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.decoration ??
        InputDecoration(
          labelText: widget.label,
          hintText: widget.hint,
          prefixIcon: widget.prefixIcon,
        );
    final dec = base.copyWith(
      suffixIcon: IconButton(
        tooltip: _obscure ? 'Показать пароль' : 'Скрыть пароль',
        onPressed: widget.enabled
            ? () => setState(() => _obscure = !_obscure)
            : null,
        icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
      ),
    );

    if (widget.validator != null) {
      return TextFormField(
        controller: widget.controller,
        obscureText: _obscure,
        autofocus: widget.autofocus,
        enabled: widget.enabled,
        textInputAction: widget.textInputAction,
        onFieldSubmitted: widget.onSubmitted,
        validator: widget.validator,
        decoration: dec,
      );
    }
    return TextField(
      controller: widget.controller,
      obscureText: _obscure,
      autofocus: widget.autofocus,
      enabled: widget.enabled,
      textInputAction: widget.textInputAction,
      onSubmitted: widget.onSubmitted,
      decoration: dec,
    );
  }
}
