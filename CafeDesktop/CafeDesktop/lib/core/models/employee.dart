import 'money.dart';

class SalaryComponent {
  const SalaryComponent({
    required this.componentType,
    required this.value,
    this.isActive = true,
  });

  /// fixed / sales_percent / service_percent
  final String componentType;
  final Money value;
  final bool isActive;

  Map<String, dynamic> toJson() => {
        'component_type': componentType,
        'value': value,
        'is_active': isActive,
      };

  factory SalaryComponent.fromJson(Map<String, dynamic> j) => SalaryComponent(
        componentType: j['component_type'] as String? ?? 'fixed',
        value: (j['value'] as num?)?.toDouble() ?? 0,
        isActive: j['is_active'] as bool? ?? true,
      );
}

class Position {
  const Position({required this.id, required this.name});
  final int id;
  final String name;

  factory Position.fromJson(Map<String, dynamic> j) =>
      Position(id: j['id'] as int, name: j['name'] as String? ?? '');
}

class Employee {
  const Employee({
    required this.id,
    required this.fullName,
    required this.role,
    this.username,
    this.phone,
    this.isActive = true,
    this.positionId,
    this.positionName,
    this.workDays,
    this.shiftStart,
    this.shiftEnd,
    this.hasAccount = true,
    this.payoutType,
    this.permissions = const [],
    this.salaryComponents = const [],
  });

  final int id;
  final String fullName;
  final String role;
  final String? username;
  final String? phone;
  final bool isActive;
  final int? positionId;
  final String? positionName;
  final List<int>? workDays;
  final String? shiftStart;
  final String? shiftEnd;
  final bool hasAccount;
  final String? payoutType;
  final List<String> permissions;
  final List<SalaryComponent> salaryComponents;

  factory Employee.fromJson(Map<String, dynamic> j) => Employee(
        id: j['id'] as int? ?? 0,
        fullName: j['full_name'] as String? ?? '',
        role: j['role'] as String? ?? 'waiter',
        username: j['username'] as String?,
        phone: j['phone'] as String?,
        isActive: j['is_active'] as bool? ?? true,
        positionId: j['position_id'] as int?,
        positionName: j['position_name'] as String?,
        workDays: (j['work_days'] as List?)
            ?.map((e) => (e as num).toInt())
            .toList(),
        shiftStart: j['shift_start'] as String?,
        shiftEnd: j['shift_end'] as String?,
        hasAccount: j['has_account'] as bool? ?? true,
        payoutType: j['payout_type'] as String?,
        permissions: ((j['permissions'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        salaryComponents:
            ((j['salary_components'] as List?) ?? const [])
                .map((e) =>
                    SalaryComponent.fromJson(e as Map<String, dynamic>))
                .toList(),
      );
}

/// Возвращает `/hr/employees/{id}/dashboard` — информация + финансы.
class EmployeeDashboard {
  const EmployeeDashboard({
    required this.employeeId,
    required this.fullName,
    this.position,
    this.schedule,
    required this.earned,
    required this.advance,
    required this.bonus,
    required this.penalty,
    required this.paid,
    required this.balance,
  });

  final int employeeId;
  final String fullName;
  final String? position;
  final String? schedule;
  final Money earned;
  final Money advance;
  final Money bonus;
  final Money penalty;
  final Money paid;
  final Money balance;

  factory EmployeeDashboard.fromJson(Map<String, dynamic> j) {
    final info = (j['employee'] as Map<String, dynamic>?) ?? const {};
    final fin = (j['finance'] as Map<String, dynamic>?) ?? const {};
    return EmployeeDashboard(
      employeeId: info['id'] as int? ?? 0,
      fullName: info['full_name'] as String? ?? '',
      position: info['position'] as String?,
      schedule: info['schedule'] as String?,
      earned: (fin['earned'] as num?)?.toDouble() ?? 0,
      advance: (fin['advance'] as num?)?.toDouble() ?? 0,
      bonus: (fin['bonus'] as num?)?.toDouble() ?? 0,
      penalty: (fin['penalty'] as num?)?.toDouble() ?? 0,
      paid: (fin['paid'] as num?)?.toDouble() ?? 0,
      balance: (fin['balance'] as num?)?.toDouble() ?? 0,
    );
  }
}
