import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../l10n/ru.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/virtual_keyboard.dart';

/// Экран сотрудников: создание/редактирование, назначение прав.
///
/// Права хранятся на сервере; при выборе зависимых прав сервер
/// сам добавляет их через DEPENDENCY_MAP.
class StaffScreen extends StatefulWidget {
  const StaffScreen({super.key});
  @override
  State<StaffScreen> createState() => _StaffScreenState();
}

class _StaffScreenState extends State<StaffScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance
        .addPostFrameCallback((_) => context.read<AppState>().refreshEmployees());
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text(L.navStaff,
                  style: TextStyle(
                      color: AppColors.gold,
                      fontSize: 22,
                      fontWeight: FontWeight.w700)),
              const Spacer(),
              ElevatedButton.icon(
                icon: const Icon(Icons.person_add, size: 18),
                label: const Text(L.createEmployee),
                onPressed: () => _edit(null),
              ),
              const SizedBox(width: 6),
              IconButton(
                onPressed: () => app.refreshEmployees(),
                icon: Icon(Icons.refresh, color: AppColors.text),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: app.employees.isEmpty
                ? Center(
                    child: Text('Нет сотрудников',
                        style: TextStyle(color: AppColors.textMuted)))
                : ListView.separated(
                    itemCount: app.employees.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (_, i) => _row(app.employees[i]),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _row(Employee e) {
    return Panel(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: AppColors.surface3,
            child: Text(e.fullName.isEmpty ? '?' : e.fullName[0].toUpperCase(),
                style: const TextStyle(color: AppColors.gold)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.fullName,
                    style: TextStyle(
                        color: AppColors.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w700)),
                Text(
                  [
                    if (e.username != null) '@${e.username}',
                    _roleLabel(e.role),
                    if (e.positionName != null) e.positionName!,
                  ].join(' · '),
                  style: TextStyle(color: AppColors.textDim, fontSize: 12),
                ),
              ],
            ),
          ),
          StatusChip(
              label: e.isActive ? 'Активен' : 'Выкл',
              color: e.isActive ? AppColors.green : AppColors.red),
          IconButton(
            onPressed: () => _edit(e),
            icon: Icon(Icons.edit, color: AppColors.textDim, size: 20),
          ),
        ],
      ),
    );
  }

  Future<void> _edit(Employee? e) async {
    final username = TextEditingController(text: e?.username ?? '');
    final password = TextEditingController();
    final fullName = TextEditingController(text: e?.fullName ?? '');
    final phone = TextEditingController(text: e?.phone ?? '');
    String role = e?.role ?? 'waiter';
    final perms = Set<String>.from(e?.permissions ?? []);

    const allPerms = [
      'dashboard','tables','menu','staff','report','debts','stock','calc',
      'expenses','settings','promotions',
      'orders_view','orders_view_all','orders_create','orders_close','orders_edit',
      'cashbox_open','cashbox_close','reports_day','reports_full',
    ];

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text(e == null ? L.createEmployee : 'Изменение',
              style: const TextStyle(color: AppColors.gold)),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  VirtualKeyboardField(
                      controller: fullName, hint: L.fullName),
                  const SizedBox(height: 8),
                  VirtualKeyboardField(
                      controller: username, hint: L.username),
                  const SizedBox(height: 8),
                  VirtualKeyboardField(
                      controller: password,
                      hint: e == null ? L.password : 'Новый пароль (можно пусто)',
                      obscure: true),
                  const SizedBox(height: 8),
                  VirtualKeyboardField(
                      controller: phone,
                      hint: L.phone,
                      numeric: true,
                      decimal: false),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: role,
                    dropdownColor: AppColors.surface,
                    style: TextStyle(color: AppColors.text),
                    decoration: const InputDecoration(labelText: L.role),
                    items: const [
                      DropdownMenuItem(value: 'admin', child: Text(L.roleAdmin)),
                      DropdownMenuItem(
                          value: 'manager', child: Text(L.roleManager)),
                      DropdownMenuItem(
                          value: 'waiter', child: Text(L.roleWaiter)),
                    ],
                    onChanged: (v) => setModal(() => role = v ?? role),
                  ),
                  const SizedBox(height: 12),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(L.permissions,
                        style: TextStyle(
                            color: AppColors.gold, fontSize: 14)),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final p in allPerms)
                        FilterChip(
                          label: Text(p),
                          selected: perms.contains(p),
                          selectedColor: AppColors.gold,
                          backgroundColor: AppColors.surface2,
                          labelStyle: TextStyle(
                              color: perms.contains(p)
                                  ? Colors.black
                                  : AppColors.text,
                              fontSize: 12),
                          onSelected: (v) => setModal(() {
                            v ? perms.add(p) : perms.remove(p);
                          }),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text(L.cancel)),
            ElevatedButton(
              onPressed: () async {
                final data = <String, dynamic>{
                  'full_name': fullName.text.trim(),
                  'username': username.text.trim(),
                  'role': role,
                  'phone': phone.text.trim(),
                  'permissions': perms.toList(),
                };
                if (password.text.isNotEmpty) {
                  data['password'] = password.text;
                }
                try {
                  final app = context.read<AppState>();
                  if (e == null) {
                    await app.api.createEmployee(data);
                  } else {
                    await app.api.updateEmployee(e.id, data);
                  }
                  await app.refreshEmployees();
                  if (ctx.mounted) Navigator.pop(ctx);
                } on ApiException catch (err) {
                  if (ctx.mounted) showToast(ctx, err.message, error: true);
                }
              },
              child: const Text(L.save),
            ),
          ],
        ),
      ),
    );
  }

  String _roleLabel(String r) {
    switch (r) {
      case 'admin':
        return L.roleAdmin;
      case 'manager':
        return L.roleManager;
      case 'waiter':
        return L.roleWaiter;
    }
    return r;
  }
}
