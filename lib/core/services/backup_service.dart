import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../database/app_database.dart';
import '../utils/receipt_storage.dart';

class BackupService {
  final AppDatabase _db;
  BackupService(this._db);

  Future<File> exportBackup() async {
    List<Map<String, dynamic>> j<T extends Object>(
            List<T> rows, Map<String, dynamic> Function(T) f) =>
        rows.map(f).toList();

    final data = {
      'schema_version': _db.schemaVersion,
      'exported_at': DateTime.now().toIso8601String(),
      'vehicles':
          j(await _db.select(_db.vehicles).get(), (e) => e.toJson()),
      'reminders':
          j(await _db.select(_db.reminders).get(), (e) => e.toJson()),
      'service_logs':
          j(await _db.select(_db.serviceLogs).get(), (e) => e.toJson()),
      'fuel_logs':
          j(await _db.select(_db.fuelLogs).get(), (e) => e.toJson()),
      'odometer_logs':
          j(await _db.select(_db.odometerLogs).get(), (e) => e.toJson()),
    };

    final archive = Archive();
    archive.addFile(ArchiveFile.string('data.json', jsonEncode(data)));

    final receiptDir = await ReceiptStorage.directory();
    await for (final entity in receiptDir.list()) {
      if (entity is File) {
        archive.addFile(ArchiveFile.bytes(
            'receipts/${p.basename(entity.path)}', await entity.readAsBytes()));
      }
    }

    final zipped = ZipEncoder().encode(archive);
    final tmp = await getTemporaryDirectory();
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    final out = File(p.join(tmp.path, 'backup_jejakkm_$stamp.zip'));
    return out.writeAsBytes(zipped);
  }

  /// Mengganti SELURUH data lokal dengan isi backup. Konfirmasi ke pengguna
  /// sebelum memanggil. Setelah selesai, panggil rescheduleAll().
  Future<void> importBackup(File zipFile) async {
    final archive = ZipDecoder().decodeBytes(await zipFile.readAsBytes());

    final dataFile = archive.findFile('data.json');
    if (dataFile == null) {
      throw const FormatException(
          'Berkas backup tidak valid: data.json tidak ada.');
    }
    final data = jsonDecode(utf8.decode(dataFile.content))
        as Map<String, dynamic>;

    if ((data['schema_version'] as int) > _db.schemaVersion) {
      throw const FormatException(
          'Backup berasal dari versi aplikasi yang lebih baru. Perbarui aplikasi dahulu.');
    }

    List<Map<String, dynamic>> rows(String key) =>
        ((data[key] as List?) ?? const []).cast<Map<String, dynamic>>();

    await _db.transaction(() async {
      await _db.delete(_db.serviceLogs).go();
      await _db.delete(_db.fuelLogs).go();
      await _db.delete(_db.odometerLogs).go();
      await _db.delete(_db.reminders).go();
      await _db.delete(_db.vehicles).go();

      await _db.batch((b) {
        b.insertAll(_db.vehicles,
            rows('vehicles').map((j) => Vehicle.fromJson(j).toCompanion(false)));
        b.insertAll(
            _db.reminders,
            rows('reminders')
                .map((j) => Reminder.fromJson(j).toCompanion(false)));
        b.insertAll(
            _db.serviceLogs,
            rows('service_logs')
                .map((j) => ServiceLog.fromJson(j).toCompanion(false)));
        b.insertAll(
            _db.odometerLogs,
            rows('odometer_logs')
                .map((j) => OdometerLog.fromJson(j).toCompanion(false)));
        b.insertAll(_db.fuelLogs,
            rows('fuel_logs').map((j) => FuelLog.fromJson(j).toCompanion(false)));
      });
    });

    final dir = await ReceiptStorage.directory();
    for (final f in archive.files) {
      if (f.isFile && f.name.startsWith('receipts/')) {
        await File(p.join(dir.path, p.basename(f.name)))
            .writeAsBytes(f.content);
      }
    }
  }
}
