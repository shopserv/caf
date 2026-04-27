import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/staff_api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../router/router.dart';
import '../../widgets/error_view.dart';

class ManagerStaffScreen extends ConsumerStatefulWidget {
  const ManagerStaffScreen({super.key});

  @override
  ConsumerState<ManagerStaffScreen> createState() => _ManagerStaffScreenState();
}

class _ManagerStaffScreenState extends ConsumerState<ManagerStaffScreen> {
  bool _onlineOnly = false;

  @override
  Widget build(BuildContext context) {
    final summary = ref.watch(employeesSummaryProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Сотрудники'),
        actions: [
          IconButton(
            tooltip: _onlineOnly ? 'Показать всех' : 'Только онлайн',
            onPressed: () => setState(() => _onlineOnly = !_onlineOnly),
            icon: Icon(_onlineOnly
                ? Icons.people_alt
                : Icons.online_prediction),
          ),
          IconButton(
              tooltip: 'Обновить',
              onPressed: () => ref.invalidate(employeesSummaryProvider),
              icon: const Icon(Icons.refresh)),
        ],
      ),
      body: summary.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(
            error: e,
            onRetry: () => ref.invalidate(employeesSummaryProvider)),
        data: (all) {
          final rows = _onlineOnly
              ? all.where((r) => r.isOnline).toList()
              : all;
          final onlineCount = all.where((r) => r.isOnline).length;
          if (rows.isEmpty) {
            return Center(
                child: Text(
                    _onlineOnly
                        ? 'Сейчас онлайн никого нет'
                        : 'Сотрудники не найдены',
                    style: AppText.muted(context)));
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(employeesSummaryProvider),
            child: Column(
              children: [
                _OnlineBanner(total: all.length, online: onlineCount),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    itemCount: rows.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (ctx, i) => _EmployeeCard(
                      row: rows[i],
                      onTap: () => context.push(
                        AppRoutes.managerStaffDetail
                            .replaceFirst(':id', '${rows[i].id}'),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _OnlineBanner extends StatelessWidget {
  const _OnlineBanner({required this.total, required this.online});
  final int total;
  final int online;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: Row(
        children: [
          Icon(Icons.circle,
              size: 10,
              color: online > 0 ? AppColors.success : Colors.grey),
          const SizedBox(width: 6),
          Text(
            online > 0
                ? 'Онлайн сейчас: $online из $total'
                : 'Онлайн сейчас: нет',
            style: AppText.muted(context),
          ),
        ],
      ),
    );
  }
}

class _EmployeeCard extends StatelessWidget {
  const _EmployeeCard({required this.row, required this.onTap});
  final dynamic row; // EmployeeSummaryRow
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final initials = row.fullName.isNotEmpty ? row.fullName[0] : '?';
    return Card(
      child: ListTile(
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            CircleAvatar(
              backgroundColor: AppColors.primary.withValues(alpha: 0.15),
              child: Text(initials,
                  style: const TextStyle(color: AppColors.primary)),
            ),
            if (row.isOnline)
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: AppColors.success,
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: Theme.of(context).scaffoldBackgroundColor,
                        width: 2),
                  ),
                ),
              ),
          ],
        ),
        title: Row(
          children: [
            Expanded(
                child: Text(row.fullName,
                    maxLines: 1, overflow: TextOverflow.ellipsis)),
            if (row.isOnline)
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text('онлайн',
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: AppColors.success)),
              ),
          ],
        ),
        subtitle: Text([
          row.positionName ?? _roleLabel(row.role),
          if ((row.phone as String?)?.isNotEmpty == true) row.phone,
        ].where((e) => e != null && (e as String).isNotEmpty).join(' · ')),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(formatMoney(row.balance),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: row.balance < 0
                      ? AppColors.danger
                      : AppColors.success,
                )),
            Text('Начислено: ${formatMoney(row.earned)}',
                style: AppText.caption),
          ],
        ),
        onTap: onTap,
      ),
    );
  }

  String _roleLabel(String? role) {
    switch (role) {
      case 'admin':
        return 'Администратор';
      case 'manager':
        return 'Менеджер';
      case 'waiter':
        return 'Официант';
      case 'cook':
        return 'Повар';
      case 'bartender':
        return 'Бармен';
      default:
        return '—';
    }
  }
}
