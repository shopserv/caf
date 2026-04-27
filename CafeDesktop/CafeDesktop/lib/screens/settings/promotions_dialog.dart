import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/promotions_api.dart';
import '../../core/models/models.dart';
import '../../core/providers/menu_providers.dart';
import '../../core/theme.dart';
import '../../core/layout.dart';

class PromotionsDialog extends ConsumerStatefulWidget {
  const PromotionsDialog({super.key});

  @override
  ConsumerState<PromotionsDialog> createState() =>
      _PromotionsDialogState();
}

class _PromotionsDialogState extends ConsumerState<PromotionsDialog> {
  Future<List<Promotion>>? _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = ref.read(promotionsApiProvider).list();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: ConstrainedBox(
        constraints: adaptiveDialogConstraints(context, maxWidth: 780, maxHeight: 720),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(children: [
                const Expanded(
                    child:
                        Text('Акции и скидки', style: AppTextStyles.h2)),
                FilledButton.icon(
                  onPressed: _newPromo,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Новая акция'),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ]),
              const SizedBox(height: 12),
              Expanded(
                child: FutureBuilder<List<Promotion>>(
                  future: _future,
                  builder: (_, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Center(
                          child: CircularProgressIndicator());
                    }
                    if (snap.hasError) {
                      return Center(child: Text('Ошибка: ${snap.error}'));
                    }
                    final list = snap.data ?? [];
                    if (list.isEmpty) {
                      return const Center(child: Text('Акций пока нет'));
                    }
                    return ListView.separated(
                      itemCount: list.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: 8),
                      itemBuilder: (_, i) => _PromoCard(
                        promo: list[i],
                        onChanged: _reload,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _newPromo() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => const _PromoEditorDialog(),
    );
    if (ok == true) _reload();
  }
}

class _PromoCard extends ConsumerWidget {
  const _PromoCard({required this.promo, required this.onChanged});

  final Promotion promo;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Text(promo.name, style: AppTextStyles.h3),
                    const SizedBox(width: 8),
                    _chip(promo.typeName ?? promo.promoType,
                        AppColors.primary),
                    if (promo.percent > 0) ...[
                      const SizedBox(width: 6),
                      _chip('-${promo.percent.toStringAsFixed(0)}%',
                          AppColors.success),
                    ],
                    if (!promo.isActive) ...[
                      const SizedBox(width: 6),
                      _chip('Отключена', AppColors.danger),
                    ],
                  ]),
                  const SizedBox(height: 4),
                  Text(_describe(promo),
                      style: AppTextStyles.bodyMuted,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (_) => _PromoEditorDialog(promo: promo),
                );
                if (ok == true) onChanged();
              },
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline,
                  color: AppColors.danger),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('Удалить акцию?'),
                    content: Text('«${promo.name}» будет удалена.'),
                    actions: [
                      TextButton(
                          onPressed: () =>
                              Navigator.of(context).pop(false),
                          child: const Text('Отмена')),
                      FilledButton(
                          onPressed: () =>
                              Navigator.of(context).pop(true),
                          child: const Text('Удалить')),
                    ],
                  ),
                );
                if (ok == true) {
                  await ref.read(promotionsApiProvider).delete(promo.id);
                  onChanged();
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  String _describe(Promotion p) {
    final parts = <String>[];
    if (p.applyTo == 'category' && p.categoryKey != null) {
      parts.add('Категория: ${p.categoryKey}');
    }
    if (p.applyTo == 'item' && p.menuItemName != null) {
      parts.add('Блюдо: ${p.menuItemName}');
    }
    if (p.minAmount > 0) {
      parts.add('от ${p.minAmount.toStringAsFixed(0)}');
    }
    if (p.daysNames.isNotEmpty) parts.add(p.daysNames.join(','));
    if (p.orderFor != 'both') {
      parts.add(p.orderFor == 'dine' ? 'в зале' : 'навынос');
    }
    if (p.birthday) parts.add('в день рождения');
    if (p.buyQty > 0) parts.add('купи ${p.buyQty} → подарок');
    return parts.join(' · ');
  }

  Widget _chip(String text, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(text,
            style: TextStyle(
                color: c,
                fontSize: 11,
                fontWeight: FontWeight.w600)),
      );
}

class _PromoEditorDialog extends ConsumerStatefulWidget {
  const _PromoEditorDialog({this.promo});
  final Promotion? promo;

  @override
  ConsumerState<_PromoEditorDialog> createState() =>
      _PromoEditorDialogState();
}

class _PromoEditorDialogState extends ConsumerState<_PromoEditorDialog> {
  final _name = TextEditingController();
  final _percent = TextEditingController(text: '0');
  final _minAmount = TextEditingController(text: '0');
  final _buyQty = TextEditingController(text: '0');
  final _categoryKey = TextEditingController();
  String _promoType = 'discount';
  String _applyTo = 'all';
  String _orderFor = 'both';
  bool _birthday = false;
  bool _isActive = true;
  final Set<int> _days = {};
  int? _menuItemId;
  int? _giftItemId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.promo;
    if (p != null) {
      _name.text = p.name;
      _percent.text = p.percent.toStringAsFixed(0);
      _minAmount.text = p.minAmount.toStringAsFixed(0);
      _buyQty.text = p.buyQty.toString();
      _categoryKey.text = p.categoryKey ?? '';
      _promoType = p.promoType;
      _applyTo = p.applyTo;
      _orderFor = p.orderFor;
      _birthday = p.birthday;
      _isActive = p.isActive;
      _menuItemId = p.menuItemId;
      _giftItemId = p.giftItemId;
      if (p.days != null) {
        for (final s in p.days!.split(',')) {
          final v = int.tryParse(s.trim());
          if (v != null) _days.add(v);
        }
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _percent.dispose();
    _minAmount.dispose();
    _buyQty.dispose();
    _categoryKey.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final menu = ref.watch(menuItemsProvider);
    return Dialog(
      child: ConstrainedBox(
        constraints: adaptiveDialogConstraints(context, maxWidth: 560, maxHeight: 720),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(children: [
                Expanded(
                    child: Text(
                        widget.promo == null
                            ? 'Новая акция'
                            : 'Редактировать акцию',
                        style: AppTextStyles.h2)),
                IconButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    icon: const Icon(Icons.close)),
              ]),
              const SizedBox(height: 8),
              Expanded(
                child: ListView(
                  children: [
                    TextField(
                      controller: _name,
                      decoration:
                          const InputDecoration(labelText: 'Название'),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: _promoType,
                      decoration:
                          const InputDecoration(labelText: 'Тип акции'),
                      items: const [
                        DropdownMenuItem(
                            value: 'discount',
                            child: Text('Скидка %')),
                        DropdownMenuItem(
                            value: 'amount_discount',
                            child: Text('Скидка от суммы')),
                        DropdownMenuItem(
                            value: 'buy_n_get',
                            child: Text('Купи N — получи подарок')),
                      ],
                      onChanged: (v) =>
                          setState(() => _promoType = v ?? _promoType),
                    ),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                        child: TextField(
                          controller: _percent,
                          decoration: const InputDecoration(
                              labelText: 'Скидка, %'),
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _minAmount,
                          decoration: const InputDecoration(
                              labelText: 'Мин. сумма'),
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ]),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: _applyTo,
                      decoration: const InputDecoration(
                          labelText: 'Применять к'),
                      items: const [
                        DropdownMenuItem(
                            value: 'all', child: Text('Всему чеку')),
                        DropdownMenuItem(
                            value: 'category',
                            child: Text('Категории')),
                        DropdownMenuItem(
                            value: 'item', child: Text('Блюду')),
                      ],
                      onChanged: (v) =>
                          setState(() => _applyTo = v ?? _applyTo),
                    ),
                    if (_applyTo == 'category') ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: _categoryKey,
                        decoration: const InputDecoration(
                            labelText: 'Ключ категории (food, drinks…)'),
                      ),
                    ],
                    if (_applyTo == 'item') ...[
                      const SizedBox(height: 10),
                      menu.when(
                        skipLoadingOnReload: true,
          loading: () => const LinearProgressIndicator(),
                        error: (e, _) => Text('Ошибка меню: $e'),
                        data: (items) =>
                            DropdownButtonFormField<int>(
                          value: _menuItemId,
                          decoration: const InputDecoration(
                              labelText: 'Блюдо'),
                          items: [
                            for (final it in items)
                              DropdownMenuItem(
                                  value: it.id, child: Text(it.nameRu)),
                          ],
                          onChanged: (v) => setState(() => _menuItemId = v),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    const Text('Дни недели'),
                    Wrap(
                      spacing: 4,
                      children: [
                        for (var i = 0; i < 7; i++)
                          FilterChip(
                            label: Text(['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'][i]),
                            selected: _days.contains(i),
                            onSelected: (v) => setState(() {
                              if (v) {
                                _days.add(i);
                              } else {
                                _days.remove(i);
                              }
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: _orderFor,
                      decoration: const InputDecoration(
                          labelText: 'Тип заказа'),
                      items: const [
                        DropdownMenuItem(
                            value: 'both', child: Text('Все')),
                        DropdownMenuItem(
                            value: 'dine', child: Text('Только в зале')),
                        DropdownMenuItem(
                            value: 'takeaway',
                            child: Text('Только навынос')),
                      ],
                      onChanged: (v) =>
                          setState(() => _orderFor = v ?? _orderFor),
                    ),
                    SwitchListTile(
                      value: _birthday,
                      onChanged: (v) => setState(() => _birthday = v),
                      title: const Text('Только в день рождения'),
                      dense: true,
                    ),
                    SwitchListTile(
                      value: _isActive,
                      onChanged: (v) => setState(() => _isActive = v),
                      title: const Text('Активна'),
                      dense: true,
                    ),
                    if (_promoType == 'buy_n_get') ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: _buyQty,
                        decoration: const InputDecoration(
                            labelText: 'Купить количество'),
                        keyboardType: TextInputType.number,
                      ),
                      const SizedBox(height: 10),
                      menu.when(
                        skipLoadingOnReload: true,
          loading: () => const LinearProgressIndicator(),
                        error: (e, _) => Text('Ошибка меню: $e'),
                        data: (items) =>
                            DropdownButtonFormField<int>(
                          value: _giftItemId,
                          decoration: const InputDecoration(
                              labelText: 'Подарочное блюдо'),
                          items: [
                            for (final it in items)
                              DropdownMenuItem(
                                  value: it.id, child: Text(it.nameRu)),
                          ],
                          onChanged: (v) => setState(() => _giftItemId = v),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Отмена')),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child:
                                CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.save, size: 18),
                    label: const Text('Сохранить'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return;
    setState(() => _saving = true);
    try {
      final data = {
        'name': _name.text.trim(),
        'promo_type': _promoType,
        'percent': double.tryParse(_percent.text.replaceAll(',', '.')) ?? 0,
        'min_amount':
            double.tryParse(_minAmount.text.replaceAll(',', '.')) ?? 0,
        'buy_qty': int.tryParse(_buyQty.text) ?? 0,
        'apply_to': _applyTo,
        'category_key': _applyTo == 'category'
            ? _categoryKey.text.trim()
            : null,
        'menu_item_id': _applyTo == 'item' ? _menuItemId : null,
        'gift_item_id':
            _promoType == 'buy_n_get' ? _giftItemId : null,
        'order_for': _orderFor,
        'birthday': _birthday,
        'is_active': _isActive,
        'days': _days.isEmpty
            ? null
            : (_days.toList()..sort()).join(','),
      };
      final api = ref.read(promotionsApiProvider);
      if (widget.promo == null) {
        await api.create(data);
      } else {
        await api.update(widget.promo!.id, data);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
