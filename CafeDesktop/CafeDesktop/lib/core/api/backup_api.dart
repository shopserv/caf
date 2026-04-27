import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';

/// Краткая запись о файле бекапа на сервере.
class BackupFile {
  const BackupFile({required this.filename, required this.sizeMb});
  final String filename;
  final double sizeMb;

  factory BackupFile.fromJson(Map<String, dynamic> j) => BackupFile(
        filename: j['filename'] as String,
        sizeMb: (j['size_mb'] as num?)?.toDouble() ?? 0,
      );
}

/// Группа таблиц для выборочного бэкапа/очистки.
///
/// См. сервер: `services/backup_service.BACKUP_GROUPS`.
class BackupGroup {
  const BackupGroup({
    required this.key,
    required this.label,
    required this.description,
    required this.tables,
    required this.safeToClear,
  });

  final String key;
  final String label;
  final String description;
  final List<String> tables;

  /// Можно ли очищать эту группу по умолчанию (без явного выбора).
  /// Для users/menu/settings — `false`, чтобы случайно не потерять
  /// учётные записи и справочники.
  final bool safeToClear;

  factory BackupGroup.fromJson(Map<String, dynamic> j) => BackupGroup(
        key: j['key'] as String,
        label: j['label'] as String,
        description: (j['description'] as String?) ?? '',
        tables: ((j['tables'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        safeToClear: (j['safe_to_clear'] as bool?) ?? true,
      );
}

class BackupGroupsCatalog {
  const BackupGroupsCatalog({required this.groups, required this.defaultClear});
  final List<BackupGroup> groups;
  final Set<String> defaultClear;
}

/// Клиент для раздела `Бекап и безопасность` (`/report/backup/*`).
///
/// Сервер требует пароль администратора для операций создания/восстановления/
/// очистки — его передаём в теле запроса.
class BackupApi {
  BackupApi(this._api);
  final ApiClient _api;

  Future<BackupGroupsCatalog> groups() async {
    final res = await _api.dio.get('/report/backup/groups');
    final data = res.data as Map<String, dynamic>;
    final groups = ((data['groups'] as List?) ?? const [])
        .map((e) => BackupGroup.fromJson(e as Map<String, dynamic>))
        .toList();
    final defaults = ((data['default_clear'] as List?) ?? const [])
        .map((e) => e.toString())
        .toSet();
    return BackupGroupsCatalog(groups: groups, defaultClear: defaults);
  }

  Future<List<BackupFile>> list() async {
    final res = await _api.dio.get('/report/backup/list');
    final data = res.data as Map<String, dynamic>;
    return ((data['backups'] as List?) ?? const [])
        .map((e) => BackupFile.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Создаёт бекап. [groups] — список ключей групп; пусто/`null` — все.
  Future<BackupFile> create({
    required String adminPassword,
    List<String>? groups,
  }) async {
    final res = await _api.dio.post('/report/backup/create', data: {
      'admin_password': adminPassword,
      if (groups != null) 'groups': groups,
    });
    final data = res.data as Map<String, dynamic>;
    return BackupFile(
      filename: data['filename'] as String? ?? '—',
      sizeMb: (data['size_mb'] as num?)?.toDouble() ?? 0,
    );
  }

  Future<void> restore(
      {required String filename, required String adminPassword}) async {
    await _api.dio.post('/report/backup/restore',
        queryParameters: {'filename': filename},
        data: {'admin_password': adminPassword});
  }

  /// Возвращает сырые байты SQL-дампа. Клиент сам сохраняет их в файл.
  Future<List<int>> download(String filename) async {
    final res = await _api.dio.get<List<int>>(
      '/report/backup/download/$filename',
      options: Options(responseType: ResponseType.bytes),
    );
    return res.data ?? const [];
  }

  Future<BackupFile> upload({
    required String filename,
    required List<int> bytes,
  }) async {
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: filename),
    });
    final res = await _api.dio.post('/report/backup/upload', data: form);
    final data = res.data as Map<String, dynamic>;
    return BackupFile(
      filename: data['filename'] as String? ?? filename,
      sizeMb: (data['size_mb'] as num?)?.toDouble() ?? 0,
    );
  }

  /// Очистка выбранных групп таблиц. Если [groups] не задан — сервер
  /// очищает группы по умолчанию (заказы/финансы/склад/кадры/долги).
  Future<String> clearDatabase({
    required String adminPassword,
    List<String>? groups,
  }) async {
    final res = await _api.dio.post('/report/backup/clear-db', data: {
      'admin_password': adminPassword,
      if (groups != null) 'groups': groups,
    });
    final data = res.data as Map<String, dynamic>;
    return data['message']?.toString() ?? 'База данных очищена';
  }
}

final backupApiProvider =
    Provider<BackupApi>((ref) => BackupApi(ref.watch(apiClientProvider)));

final backupListProvider = FutureProvider.autoDispose<List<BackupFile>>(
    (ref) => ref.watch(backupApiProvider).list());

/// Каталог групп для UI чек-боксов. Кэшируется в Riverpod, обновляется
/// после `clear`/`create` (если потребуется).
final backupGroupsProvider =
    FutureProvider.autoDispose<BackupGroupsCatalog>(
        (ref) => ref.watch(backupApiProvider).groups());
