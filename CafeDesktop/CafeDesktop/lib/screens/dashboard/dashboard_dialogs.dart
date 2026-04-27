import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/orders_api.dart';
import '../../core/api/tables_api.dart';
import '../../core/models/models.dart';
import '../../core/pdf_export.dart';
import '../../core/providers/dashboard_providers.dart';
import '../../core/providers/orders_providers.dart';
import '../../core/providers/shift_providers.dart';
import '../../core/providers/tables_providers.dart';
import '../../core/theme.dart';
import '../../router/routes.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/reservation_dialog.dart';
import '../orders/change_table_dialog.dart';
import '../orders/edit_order_dialog.dart';
import '../orders/receipt_view_dialog.dart';
import 'pay_dialog.dart';

/// Диалог действий по клику на активный заказ с Дашборда — портирует поведение
/// PyQt `OrderDialog` (редактировать / сменить стол / оплатить / отменить).
class OrderActionsSheet extends ConsumerWidget {
  const OrderActionsSheet({super.key, required this.order});

  final OrderDTO order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SimpleDialog(
      title: Text(
        'Заказ #${order.orderNumber}'
        '${order.table != null ? ' · ${order.table!.displayLabel}' : order.type == OrderType.takeaway ? ' · Навынос' : ''}',
      ),
      children: [
        SimpleDialogOption(
          onPressed: () async {
            // Захватываем родительский context/ref ДО pop,
            // иначе после закрытия диалога ref становится невалиден
            // ("Bad state: Cannot use 'ref' after the widget was disposed").
            final rootContext = Navigator.of(context, rootNavigator: true).context;
            final container = ProviderScope.containerOf(rootContext);
            Navigator.of(context).pop();
            await showDialog<bool>(
              context: rootContext,
              builder: (_) => EditOrderDialog(order: order),
            );
            container.invalidate(activeOrdersProvider);
          },
          child: const ListTile(
            leading: Icon(Icons.edit_note_outlined),
            title: Text('Редактировать позиции'),
          ),
        ),
        SimpleDialogOption(
          onPressed: () async {
            final rootContext = Navigator.of(context, rootNavigator: true).context;
            final container = ProviderScope.containerOf(rootContext);
            Navigator.of(context).pop();
            await showDialog<bool>(
              context: rootContext,
              builder: (_) => ChangeTableDialog(order: order),
            );
            container.invalidate(activeOrdersProvider);
          },
          child: const ListTile(
            leading: Icon(Icons.swap_horiz),
            title: Text('Сменить стол'),
          ),
        ),
        SimpleDialogOption(
          onPressed: () async {
            Navigator.of(context).pop();
            try {
              await PdfExport.printKitchenTicket(order: order);
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Ошибка печати: $e')),
                );
              }
            }
          },
          child: const ListTile(
            leading: Icon(Icons.restaurant_menu_outlined),
            title: Text('Печать на кухню'),
          ),
        ),
        if (order.status == OrderStatus.paid ||
            order.status == OrderStatus.debt ||
            order.status == OrderStatus.free)
          SimpleDialogOption(
            onPressed: () {
              Navigator.of(context).pop();
              showDialog(
                context: context,
                builder: (_) => ReceiptViewDialog(orderId: order.id),
              );
            },
            child: const ListTile(
              leading: Icon(Icons.receipt_long_outlined),
              title: Text('Показать чек'),
            ),
          ),
        if (order.status != OrderStatus.paid &&
            order.status != OrderStatus.cancelled &&
            order.status != OrderStatus.debt &&
            order.status != OrderStatus.free) ...[
          const Divider(height: 1),
          SimpleDialogOption(
            onPressed: () async {
              Navigator.of(context).pop();
              await _pay(context, ref);
            },
            child: const ListTile(
              leading: Icon(Icons.payments_outlined, color: AppColors.primary),
              title: Text('Оплатить',
                  style: TextStyle(
                      color: AppColors.primary, fontWeight: FontWeight.w600)),
            ),
          ),
          SimpleDialogOption(
            onPressed: () async {
              Navigator.of(context).pop();
              await _cancel(context, ref);
            },
            child: const ListTile(
              leading: Icon(Icons.close, color: AppColors.danger),
              title: Text('Отменить заказ',
                  style: TextStyle(color: AppColors.danger)),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _pay(BuildContext context, WidgetRef ref) async {
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PayDialog(order: order),
    );
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Отменить заказ №${order.orderNumber}?',
      message: 'Заказ будет помечен как отменённый. Действие необратимо.',
      confirmText: 'Отменить заказ',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(ordersApiProvider).cancel(order.id);
      ref.invalidate(activeOrdersProvider);
      ref.invalidate(allOrdersProvider);
      ref.invalidate(dashboardProvider);
      ref.invalidate(shiftStatusProvider);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
      }
    }
  }

}

/// Диалог действий по клику на плитку стола с Дашборда — портирует поведение
/// PyQt `TableDialog` (забронировать / снять бронь / освободить / новый заказ).
class TableActionsSheet extends ConsumerWidget {
  const TableActionsSheet({super.key, required this.table});

  final TableInfo table;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SimpleDialog(
      title: Text('Стол #${table.number}'),
      children: [
        if (table.activeOrderId != null)
          SimpleDialogOption(
            onPressed: () {
              Navigator.of(context).pop();
              context.go(AppRoutes.orders);
            },
            child: const ListTile(
              leading: Icon(Icons.visibility_outlined),
              title: Text('Открыть заказ'),
            ),
          ),
        if (table.status != TableStatus.reserved &&
            table.status != TableStatus.occupied)
          SimpleDialogOption(
            // ВАЖНО: НЕ закрываем диалог до завершения брони, иначе
            // ConsumerWidget уничтожится и `ref.invalidate(...)` ниже
            // не сработает — старые цвета останутся на дашборде до
            // ручного refresh. Сначала бронь → затем pop.
            onPressed: () async {
              await _reserve(context, ref);
              if (context.mounted) Navigator.of(context).pop();
            },
            child: const ListTile(
              leading: Icon(Icons.bookmark_add_outlined),
              title: Text('Забронировать'),
            ),
          ),
        if (table.status == TableStatus.reserved ||
            (table.status == TableStatus.occupied &&
                table.activeOrderId == null))
          SimpleDialogOption(
            onPressed: () async {
              await _free(context, ref);
              if (context.mounted) Navigator.of(context).pop();
            },
            child: const ListTile(
              leading: Icon(Icons.lock_open_outlined),
              title: Text('Освободить'),
            ),
          ),
        if (table.activeOrderId == null)
          SimpleDialogOption(
            onPressed: () {
              Navigator.of(context).pop();
              context.go(AppRoutes.pos);
            },
            child: const ListTile(
              leading: Icon(Icons.point_of_sale_outlined),
              title: Text('Новый заказ (касса)'),
            ),
          ),
      ],
    );
  }

  Future<void> _reserve(BuildContext context, WidgetRef ref) async {
    final data = await showReservationDialog(
      context,
      tableNumber: table.number,
      initialName: table.reservedFor,
      initialPhone: table.reservedPhone,
      initialAt:
          table.reservedAt != null ? DateTime.tryParse(table.reservedAt!) : null,
    );
    if (data == null) return;
    try {
      await ref.read(tablesApiProvider).reserve(
            table.id,
            name: data.name,
            phone: data.phone,
            at: data.plannedAtIso,
          );
      // Дашборд тянет столы из dashboardProvider, поэтому надо
      // инвалидировать оба провайдера.
      ref.invalidate(tablesProvider);
      ref.invalidate(dashboardProvider);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
      }
    }
  }

  Future<void> _free(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Освободить стол #${table.number}?',
      message: 'Статус стола станет «Свободен».',
    );
    if (!ok) return;
    try {
      await ref.read(tablesApiProvider).free(table.id);
      ref.invalidate(tablesProvider);
      ref.invalidate(dashboardProvider);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
      }
    }
  }
}
