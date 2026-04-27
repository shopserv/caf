import 'package:flutter/material.dart';

/// Универсальное поле поиска. Фиксирует высоту, иконку-лупу, crossed-out кнопку очистки.
class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    this.hint = 'Поиск…',
    this.onChanged,
    this.controller,
    this.initialValue,
    this.autofocus = false,
  });

  final String hint;
  final ValueChanged<String>? onChanged;
  final TextEditingController? controller;
  final String? initialValue;
  final bool autofocus;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  late final TextEditingController _c;
  bool _ownsController = false;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _c = TextEditingController(text: widget.initialValue ?? '');
      _ownsController = true;
    } else {
      _c = widget.controller!;
    }
    _c.addListener(_rebuild);
  }

  @override
  void dispose() {
    _c.removeListener(_rebuild);
    if (_ownsController) _c.dispose();
    super.dispose();
  }

  void _rebuild() => setState(() {});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: TextField(
        controller: _c,
        autofocus: widget.autofocus,
        onChanged: widget.onChanged,
        decoration: InputDecoration(
          hintText: widget.hint,
          prefixIcon: const Icon(Icons.search, size: 20),
          suffixIcon: _c.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () {
                    _c.clear();
                    widget.onChanged?.call('');
                  },
                ),
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        ),
      ),
    );
  }
}
