import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme.dart';

/// Виртуальная клавиатура для POS-терминала.
///
/// - [NumericKeyboard] — цифровая, для сумм, оплаты, долгов, кассы.
/// - [TextKeyboard] — полная (RU/EN/Цифры), для имён и комментариев.
/// - [showNumericKeyboard] / [showTextKeyboard] — удобные helper-методы,
///   показывают клавиатуру как модальный bottom sheet.
///
/// Компоненты работают с [TextEditingController] — изменяют текст и курсор
/// как обычная клавиатура.

class _Key extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final int flex;
  final Color? color;
  final Color? bg;
  final double fontSize;
  final IconData? icon;

  const _Key({
    required this.label,
    required this.onTap,
    this.flex = 1,
    this.color,
    this.bg,
    this.fontSize = 22,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Material(
          color: bg ?? AppColors.surface2,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border2),
              ),
              child: icon != null
                  ? Icon(icon, color: color ?? AppColors.text, size: fontSize)
                  : Text(
                      label,
                      style: TextStyle(
                        color: color ?? AppColors.text,
                        fontSize: fontSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Цифровая клавиатура. Опционально [showDecimal] и [showDoneButton].
class NumericKeyboard extends StatelessWidget {
  final TextEditingController controller;
  final bool showDecimal;
  final bool showDoneButton;
  final VoidCallback? onDone;
  final String? title;

  const NumericKeyboard({
    super.key,
    required this.controller,
    this.showDecimal = true,
    this.showDoneButton = true,
    this.onDone,
    this.title,
  });

  void _append(String ch) {
    final text = controller.text;
    if (ch == '.' && text.contains('.')) return;
    controller.text = text + ch;
    controller.selection =
        TextSelection.collapsed(offset: controller.text.length);
  }

  void _backspace() {
    final text = controller.text;
    if (text.isEmpty) return;
    controller.text = text.substring(0, text.length - 1);
    controller.selection =
        TextSelection.collapsed(offset: controller.text.length);
  }

  void _clear() {
    controller.text = '';
  }

  @override
  Widget build(BuildContext context) {
    final labelStyle =
        TextStyle(color: AppColors.textDim, fontSize: 13, letterSpacing: 0.4);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border2)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(title!, style: labelStyle),
              ),
            ),
          Container(
            height: 58,
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: AppColors.surface2,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.gold),
            ),
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (_, value, __) => Align(
                alignment: Alignment.centerRight,
                child: Text(
                  value.text.isEmpty ? '0' : value.text,
                  style: const TextStyle(
                    color: AppColors.gold,
                    fontSize: 34,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
          _row(['7', '8', '9']),
          _row(['4', '5', '6']),
          _row(['1', '2', '3']),
          Row(
            children: [
              _Key(
                label: showDecimal ? '.' : '00',
                onTap: () => _append(showDecimal ? '.' : '00'),
                fontSize: 24,
              ),
              _Key(label: '0', onTap: () => _append('0'), fontSize: 24),
              _Key(
                label: '',
                icon: Icons.backspace_outlined,
                onTap: _backspace,
                bg: AppColors.surface3,
              ),
            ],
          ),
          Row(
            children: [
              _Key(
                label: 'C',
                onTap: _clear,
                color: AppColors.red,
                bg: AppColors.surface2,
              ),
              if (showDoneButton)
                _Key(
                  label: 'ГОТОВО',
                  onTap: onDone ?? () => Navigator.of(context).maybePop(),
                  color: Colors.black,
                  bg: AppColors.gold,
                  fontSize: 18,
                  flex: 2,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _row(List<String> keys) {
    return Row(
      children: keys
          .map((k) => _Key(label: k, onTap: () => _append(k), fontSize: 24))
          .toList(),
    );
  }
}

/// Показать цифровую клавиатуру в bottom-sheet и вернуть итоговую строку.
Future<String?> showNumericKeyboard(
  BuildContext context, {
  String initial = '',
  bool decimal = true,
  String? title,
}) async {
  final useVirtual = context.read<AppState>().virtualKeyboardEnabled;
  final controller = TextEditingController(text: initial);

  if (!useVirtual) {
    // Физическая клавиатура — показываем обычный диалог.
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: title == null
            ? null
            : Text(title, style: const TextStyle(color: AppColors.gold)),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: decimal
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.allow(
              decimal ? RegExp(r'[0-9.]') : RegExp(r'[0-9]'),
            ),
          ],
          style: TextStyle(color: AppColors.text, fontSize: 22),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('ГОТОВО'),
          ),
        ],
      ),
    );
  }

  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (ctx) => SafeArea(
      child: NumericKeyboard(
        controller: controller,
        showDecimal: decimal,
        title: title,
        onDone: () => Navigator.pop(ctx, controller.text),
      ),
    ),
  );
}

/// Раскладки: 0 = русская, 1 = английская, 2 = цифры/символы.
class TextKeyboard extends StatefulWidget {
  final TextEditingController controller;
  final String? title;
  final bool obscureText;
  final bool autofocusDone;
  final VoidCallback? onDone;

  const TextKeyboard({
    super.key,
    required this.controller,
    this.title,
    this.obscureText = false,
    this.autofocusDone = true,
    this.onDone,
  });

  @override
  State<TextKeyboard> createState() => _TextKeyboardState();
}

class _TextKeyboardState extends State<TextKeyboard> {
  int layout = 0;
  bool shift = false;

  static const ruRows = [
    ['й','ц','у','к','е','н','г','ш','щ','з','х','ъ'],
    ['ф','ы','в','а','п','р','о','л','д','ж','э'],
    ['я','ч','с','м','и','т','ь','б','ю'],
  ];

  static const enRows = [
    ['q','w','e','r','t','y','u','i','o','p'],
    ['a','s','d','f','g','h','j','k','l'],
    ['z','x','c','v','b','n','m'],
  ];

  static const numRows = [
    ['1','2','3','4','5','6','7','8','9','0'],
    ['-','/',':',';','(',')','\$','&','@','"'],
    ['.',',','?','!','\'','+','=','*','%'],
  ];

  List<List<String>> get rows {
    switch (layout) {
      case 1:
        return enRows;
      case 2:
        return numRows;
      default:
        return ruRows;
    }
  }

  void _tap(String ch) {
    final v = shift ? ch.toUpperCase() : ch;
    final text = widget.controller.text + v;
    widget.controller.text = text;
    widget.controller.selection =
        TextSelection.collapsed(offset: text.length);
    if (shift) setState(() => shift = false);
  }

  void _backspace() {
    final t = widget.controller.text;
    if (t.isEmpty) return;
    widget.controller.text = t.substring(0, t.length - 1);
    widget.controller.selection =
        TextSelection.collapsed(offset: widget.controller.text.length);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border2)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 52,
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: AppColors.surface2,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.gold),
            ),
            child: Row(
              children: [
                Expanded(
                  child: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: widget.controller,
                    builder: (_, value, __) {
                      final display = widget.obscureText
                          ? '•' * value.text.length
                          : value.text;
                      return Text(
                        widget.title != null && value.text.isEmpty
                            ? widget.title!
                            : display,
                        style: TextStyle(
                          color: value.text.isEmpty
                              ? AppColors.textMuted
                              : AppColors.text,
                          fontSize: 18,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          ..._buildRows(),
          Row(
            children: [
              _Key(
                label: layout == 0 ? 'РУС' : layout == 1 ? 'EN' : '123',
                onTap: () => setState(() => layout = (layout + 1) % 3),
                bg: AppColors.surface3,
                fontSize: 14,
              ),
              _Key(
                label: shift ? '⇧' : '⇪',
                onTap: () => setState(() => shift = !shift),
                bg: shift ? AppColors.gold : AppColors.surface2,
                color: shift ? Colors.black : AppColors.text,
                fontSize: 22,
              ),
              _Key(
                label: '',
                icon: Icons.space_bar,
                onTap: () => _tap(' '),
                flex: 4,
                bg: AppColors.surface2,
              ),
              _Key(
                label: '',
                icon: Icons.backspace_outlined,
                onTap: _backspace,
                bg: AppColors.surface3,
              ),
              _Key(
                label: 'ГОТОВО',
                onTap: widget.onDone ??
                    () {
                      Navigator.of(context).maybePop(widget.controller.text);
                    },
                bg: AppColors.gold,
                color: Colors.black,
                fontSize: 16,
                flex: 2,
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _buildRows() {
    return rows
        .map(
          (row) => Row(
            children: row
                .map((ch) => _Key(
                      label: shift ? ch.toUpperCase() : ch,
                      onTap: () => _tap(ch),
                      fontSize: 20,
                    ))
                .toList(),
          ),
        )
        .toList();
  }
}

/// Показать полноэкранную текстовую клавиатуру.
Future<String?> showTextKeyboard(
  BuildContext context, {
  String initial = '',
  String? title,
  bool obscure = false,
}) async {
  final useVirtual = context.read<AppState>().virtualKeyboardEnabled;
  final controller = TextEditingController(text: initial);

  if (!useVirtual) {
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: title == null
            ? null
            : Text(title, style: const TextStyle(color: AppColors.gold)),
        content: TextField(
          controller: controller,
          autofocus: true,
          obscureText: obscure,
          style: TextStyle(color: AppColors.text, fontSize: 18),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('ГОТОВО'),
          ),
        ],
      ),
    );
  }

  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (ctx) => SafeArea(
      child: TextKeyboard(
        controller: controller,
        title: title,
        obscureText: obscure,
        onDone: () => Navigator.pop(ctx, controller.text),
      ),
    ),
  );
}

/// TextField, который при нажатии открывает виртуальную клавиатуру.
///
/// Поддерживает [numeric] для числового ввода. Реальная системная
/// клавиатура блокируется ([readOnly] + скрытая [focusNode]).
class VirtualKeyboardField extends StatefulWidget {
  final TextEditingController controller;
  final String? hint;
  final String? label;
  final bool numeric;
  final bool obscure;
  final IconData? icon;
  final bool decimal;
  final ValueChanged<String>? onChanged;

  const VirtualKeyboardField({
    super.key,
    required this.controller,
    this.hint,
    this.label,
    this.numeric = false,
    this.obscure = false,
    this.icon,
    this.decimal = true,
    this.onChanged,
  });

  @override
  State<VirtualKeyboardField> createState() => _VirtualKeyboardFieldState();
}

class _VirtualKeyboardFieldState extends State<VirtualKeyboardField> {
  Future<void> _open() async {
    SystemChannels.textInput.invokeMethod('TextInput.hide');
    final result = widget.numeric
        ? await showNumericKeyboard(
            context,
            initial: widget.controller.text,
            title: widget.hint ?? widget.label,
            decimal: widget.decimal,
          )
        : await showTextKeyboard(
            context,
            initial: widget.controller.text,
            title: widget.hint ?? widget.label,
            obscure: widget.obscure,
          );
    if (result != null) {
      widget.controller.text = result;
      widget.onChanged?.call(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Если виртуальная клавиатура выключена в настройках — работаем как
    // обычный TextField: физическая клавиатура вводит текст напрямую.
    final useVirtual =
        context.select<AppState, bool>((a) => a.virtualKeyboardEnabled);

    if (!useVirtual) {
      return TextField(
        controller: widget.controller,
        obscureText: widget.obscure,
        keyboardType: widget.numeric
            ? (widget.decimal
                ? const TextInputType.numberWithOptions(decimal: true)
                : TextInputType.number)
            : TextInputType.text,
        inputFormatters: widget.numeric
            ? <TextInputFormatter>[
                FilteringTextInputFormatter.allow(
                  widget.decimal
                      ? RegExp(r'[0-9.]')
                      : RegExp(r'[0-9]'),
                ),
              ]
            : null,
        onChanged: widget.onChanged,
        style: TextStyle(color: AppColors.text, fontSize: 16),
        decoration: InputDecoration(
          hintText: widget.hint,
          labelText: widget.label,
          prefixIcon: widget.icon == null
              ? null
              : Icon(widget.icon, color: AppColors.textMuted),
        ),
      );
    }

    return TextField(
      controller: widget.controller,
      readOnly: true,
      onTap: _open,
      obscureText: widget.obscure,
      style: TextStyle(color: AppColors.text, fontSize: 16),
      decoration: InputDecoration(
        hintText: widget.hint,
        labelText: widget.label,
        prefixIcon:
            widget.icon == null ? null : Icon(widget.icon, color: AppColors.textMuted),
      ),
    );
  }
}
