import 'package:flutter/foundation.dart';

import '../models/models.dart';

/// Текущий формируемый заказ: позиции, стол, тип, официант.
class CartLine {
  final MenuItem item;
  int qty;
  String? comment;
  CartLine({required this.item, this.qty = 1, this.comment});
  double get subtotal => item.price * qty;
}

class CartState extends ChangeNotifier {
  final Map<int, CartLine> _lines = {};
  int? tableId;
  int? tableNumber;
  int? waiterId;
  String? waiterName;
  String orderType = 'dine';
  String? clientName;
  String? clientPhone;
  String? comment;
  bool isBirthday = false;
  double serviceFeePercent = 10.0;

  List<CartLine> get lines => _lines.values.toList();
  bool get isEmpty => _lines.isEmpty;
  int get uniqueCount => _lines.length;

  double get subtotal =>
      _lines.values.fold(0.0, (sum, l) => sum + l.subtotal);
  double get serviceFee => subtotal * serviceFeePercent / 100.0;
  double get total => subtotal + serviceFee;

  void add(MenuItem item) {
    final existing = _lines[item.id];
    if (existing == null) {
      _lines[item.id] = CartLine(item: item, qty: 1);
    } else {
      existing.qty += 1;
    }
    notifyListeners();
  }

  void inc(int itemId) {
    final line = _lines[itemId];
    if (line == null) return;
    line.qty += 1;
    notifyListeners();
  }

  void dec(int itemId) {
    final line = _lines[itemId];
    if (line == null) return;
    if (line.qty <= 1) {
      _lines.remove(itemId);
    } else {
      line.qty -= 1;
    }
    notifyListeners();
  }

  void remove(int itemId) {
    _lines.remove(itemId);
    notifyListeners();
  }

  void clear() {
    _lines.clear();
    tableId = null;
    tableNumber = null;
    clientName = null;
    clientPhone = null;
    comment = null;
    isBirthday = false;
    orderType = 'dine';
    notifyListeners();
  }

  void setTable(int? id, int? number) {
    tableId = id;
    tableNumber = number;
    notifyListeners();
  }

  void setWaiter(int? id, String? name) {
    waiterId = id;
    waiterName = name;
    notifyListeners();
  }

  void setOrderType(String type) {
    orderType = type;
    notifyListeners();
  }

  void setClient({String? name, String? phone}) {
    clientName = name;
    clientPhone = phone;
    notifyListeners();
  }

  void setComment(String? value) {
    comment = value;
    notifyListeners();
  }

  void setBirthday(bool value) {
    isBirthday = value;
    notifyListeners();
  }

  List<Map<String, dynamic>> toApiItems() => _lines.values
      .map((l) => {
            'menu_item_id': l.item.id,
            'quantity': l.qty,
            'price': l.item.price,
            'comment': l.comment,
          })
      .toList();
}
