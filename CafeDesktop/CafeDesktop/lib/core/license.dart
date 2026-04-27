/// Заглушка под лицензионную защиту (§6 роадмапа, Этап 8).
/// На Этапе 1 возвращает "всегда активна"; сюда позже приедут:
///  - чтение Windows Machine GUID,
///  - проверка подписи Ed25519/RSA локально,
///  - периодическая онлайн-валидация.
class LicenseStatus {
  const LicenseStatus({
    required this.active,
    required this.expiresAt,
    this.serial,
    this.machineId,
  });

  final bool active;
  final DateTime expiresAt;
  final String? serial;
  final String? machineId;

  static LicenseStatus dev() => LicenseStatus(
        active: true,
        expiresAt: DateTime.now().add(const Duration(days: 365 * 10)),
        serial: 'DEV-LOCAL',
      );
}

class LicenseService {
  Future<LicenseStatus> check() async => LicenseStatus.dev();
}
